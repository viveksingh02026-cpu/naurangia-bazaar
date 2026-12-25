import crypto from 'node:crypto';
import path from 'node:path';
import yauzl from 'yauzl';

export type VerifiedFileKind = 'document' | 'archive' | 'image';

export type SupportedExtension =
  | 'xlsx'
  | 'csv'
  | 'pdf'
  | 'txt'
  | 'zip'
  | 'jpg'
  | 'jpeg'
  | 'png'
  | 'webp';

export interface ValidatedFileResult {
  valid: boolean;
  reason?: string;
  sanitizedName: string;
  extension: SupportedExtension | 'unknown';
  detectedMimeType: string;
  kind: VerifiedFileKind;
  sha256: string;
}

const MAX_DOC_BYTES = Number(process.env.AI_MAX_FILE_BYTES || 25 * 1024 * 1024);
const MAX_IMAGE_BYTES = 10 * 1024 * 1024;

export function sanitizeFileName(rawName: string): string {
  const base = path.posix.basename(rawName.replace(/\\/g, '/')).trim();
  const safe = base
    .replace(/[^a-zA-Z0-9._-]+/g, '_')
    .replace(/^\.+/, '')
    .replace(/_{2,}/g, '_')
    .slice(0, 120);
  return safe || `file_${Date.now()}`;
}

export function extractLowerExtension(fileName: string): string {
  const clean = fileName.trim().toLowerCase();
  const idx = clean.lastIndexOf('.');
  if (idx <= 0 || idx === clean.length - 1) return '';
  return clean.slice(idx + 1);
}

function hasPrefix(buf: Buffer, bytes: number[]): boolean {
  if (buf.length < bytes.length) return false;
  for (let i = 0; i < bytes.length; i++) {
    if (buf[i] !== bytes[i]) return false;
  }
  return true;
}

function isWebp(buf: Buffer): boolean {
  return (
    buf.length >= 12 &&
    buf.subarray(0, 4).toString('ascii') === 'RIFF' &&
    buf.subarray(8, 12).toString('ascii') === 'WEBP'
  );
}

function isPdf(buf: Buffer): boolean {
  if (buf.length < 5) return false;
  // Allow optional whitespace / UTF-8 BOM before %PDF-
  const head = buf.subarray(0, Math.min(buf.length, 64)).toString('latin1');
  return head.includes('%PDF-');
}

function isDangerousBinary(buf: Buffer): boolean {
  // Reject MZ (PE/EXE/DLL), ELF, Mach-O, shebang scripts, HTML/SVG smuggling
  if (hasPrefix(buf, [0x4d, 0x5a])) return true; // MZ
  if (hasPrefix(buf, [0x7f, 0x45, 0x4c, 0x46])) return true; // ELF
  if (hasPrefix(buf, [0xfe, 0xed, 0xfa, 0xce])) return true; // Mach-O
  if (hasPrefix(buf, [0xcf, 0xfa, 0xed, 0xfe])) return true; // Mach-O 64
  if (hasPrefix(buf, [0x23, 0x21])) return true; // #! script
  if (buf.includes(0x00)) return true; // null byte -> binary
  return false;
}

function isValidUtf8Text(buf: Buffer): { ok: boolean; looksLikeCsv: boolean } {
  if (buf.length === 0 || isDangerousBinary(buf)) {
    return { ok: false, looksLikeCsv: false };
  }
  // Strip optional UTF-8 BOM
  const sample =
    buf.length >= 3 && buf[0] === 0xef && buf[1] === 0xbb && buf[2] === 0xbf
      ? buf.subarray(3)
      : buf;

  let text: string;
  try {
    text = new TextDecoder('utf-8', { fatal: true }).decode(sample);
  } catch {
    return { ok: false, looksLikeCsv: false };
  }

  const trimmed = text.trim();
  if (!trimmed) {
    return { ok: false, looksLikeCsv: false };
  }
  const lowerHead = trimmed.slice(0, 400).toLowerCase();
  if (
    lowerHead.includes('<script') ||
    lowerHead.startsWith('<svg') ||
    lowerHead.startsWith('<!doctype html') ||
    lowerHead.startsWith('<html')
  ) {
    return { ok: false, looksLikeCsv: false };
  }

  // Printable character ratio check
  let controlCount = 0;
  const checkLen = Math.min(trimmed.length, 4096);
  for (let i = 0; i < checkLen; i++) {
    const code = trimmed.charCodeAt(i);
    if (
      code < 32 &&
      code !== 9 && // \t
      code !== 10 && // \n
      code !== 13 // \r
    ) {
      controlCount++;
    }
  }
  if (controlCount / checkLen > 0.05) {
    return { ok: false, looksLikeCsv: false };
  }

  const lines = trimmed
    .split(/\r?\n/)
    .map((l) => l.trim())
    .filter(Boolean)
    .slice(0, 10);
  const commaLines = lines.filter((l) => l.includes(',')).length;
  return {
    ok: true,
    looksLikeCsv: lines.length >= 1 && commaLines >= Math.ceil(lines.length / 2),
  };
}

async function inspectZipForXlsx(buf: Buffer): Promise<'xlsx' | 'zip' | 'invalid'> {
  return new Promise((resolve) => {
    yauzl.fromBuffer(buf, { lazyEntries: true }, (err, zipfile) => {
      if (err || !zipfile) {
        resolve('invalid');
        return;
      }
      let hasContentTypes = false;
      let hasWorkbook = false;
      let entryCount = 0;
      let resolved = false;

      const finish = (res: 'xlsx' | 'zip' | 'invalid') => {
        if (!resolved) {
          resolved = true;
          try {
            zipfile.close();
          } catch {
            // ignore close error
          }
          resolve(res);
        }
      };

      zipfile.on('entry', (entry) => {
        entryCount++;
        const name = entry.fileName.replace(/\\/g, '/').toLowerCase();
        if (name === '[content_types].xml') hasContentTypes = true;
        if (name === 'xl/workbook.xml') hasWorkbook = true;
        if (entryCount > 500) {
          finish(hasContentTypes && hasWorkbook ? 'xlsx' : 'zip');
          return;
        }
        zipfile.readEntry();
      });

      zipfile.on('end', () => {
        if (entryCount === 0) {
          finish('invalid');
        } else {
          finish(hasContentTypes && hasWorkbook ? 'xlsx' : 'zip');
        }
      });

      zipfile.on('error', () => finish('invalid'));
      zipfile.readEntry();
    });
  });
}

export async function validateUploadedBuffer(params: {
  fileName: string;
  buffer: Buffer;
  claimedMimeType?: string;
}): Promise<ValidatedFileResult> {
  const sanitizedName = sanitizeFileName(params.fileName);
  const ext = extractLowerExtension(sanitizedName);
  const buf = params.buffer;
  const sha256 = crypto.createHash('sha256').update(buf).digest('hex');

  if (!buf || buf.length === 0) {
    return {
      valid: false,
      reason: 'File is empty.',
      sanitizedName,
      extension: 'unknown',
      detectedMimeType: 'application/octet-stream',
      kind: 'document',
      sha256,
    };
  }

  // Binary image signatures
  if (hasPrefix(buf, [0xff, 0xd8, 0xff])) {
    if (buf.length > MAX_IMAGE_BYTES) {
      return {
        valid: false,
        reason: `JPEG image exceeds ${MAX_IMAGE_BYTES} byte limit.`,
        sanitizedName,
        extension: 'jpg',
        detectedMimeType: 'image/jpeg',
        kind: 'image',
        sha256,
      };
    }
    return {
      valid: true,
      sanitizedName,
      extension: ext === 'jpeg' ? 'jpeg' : 'jpg',
      detectedMimeType: 'image/jpeg',
      kind: 'image',
      sha256,
    };
  }

  if (hasPrefix(buf, [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a])) {
    if (buf.length > MAX_IMAGE_BYTES) {
      return {
        valid: false,
        reason: `PNG image exceeds ${MAX_IMAGE_BYTES} byte limit.`,
        sanitizedName,
        extension: 'png',
        detectedMimeType: 'image/png',
        kind: 'image',
        sha256,
      };
    }
    return {
      valid: true,
      sanitizedName,
      extension: 'png',
      detectedMimeType: 'image/png',
      kind: 'image',
      sha256,
    };
  }

  if (isWebp(buf)) {
    if (buf.length > MAX_IMAGE_BYTES) {
      return {
        valid: false,
        reason: `WEBP image exceeds ${MAX_IMAGE_BYTES} byte limit.`,
        sanitizedName,
        extension: 'webp',
        detectedMimeType: 'image/webp',
        kind: 'image',
        sha256,
      };
    }
    return {
      valid: true,
      sanitizedName,
      extension: 'webp',
      detectedMimeType: 'image/webp',
      kind: 'image',
      sha256,
    };
  }

  if (buf.length > MAX_DOC_BYTES) {
    return {
      valid: false,
      reason: `File exceeds ${MAX_DOC_BYTES} byte limit.`,
      sanitizedName,
      extension: 'unknown',
      detectedMimeType: 'application/octet-stream',
      kind: 'document',
      sha256,
    };
  }

  // PDF signature
  if (isPdf(buf)) {
    return {
      valid: true,
      sanitizedName,
      extension: 'pdf',
      detectedMimeType: 'application/pdf',
      kind: 'document',
      sha256,
    };
  }

  // ZIP / XLSX OpenXML container (PK\x03\x04)
  if (hasPrefix(buf, [0x50, 0x4b, 0x03, 0x04])) {
    const kind = await inspectZipForXlsx(buf);
    if (kind === 'xlsx') {
      if (ext && ext !== 'xlsx' && ext !== 'zip') {
        return {
          valid: false,
          reason: `File content is XLSX spreadsheet, mismatched extension ".${ext}".`,
          sanitizedName,
          extension: 'unknown',
          detectedMimeType:
            'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
          kind: 'document',
          sha256,
        };
      }
      return {
        valid: true,
        sanitizedName,
        extension: 'xlsx',
        detectedMimeType:
          'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        kind: 'document',
        sha256,
      };
    }
    if (kind === 'zip') {
      if (ext === 'xlsx') {
        return {
          valid: false,
          reason: 'File has .xlsx extension but lacks valid Excel workbook structure.',
          sanitizedName,
          extension: 'unknown',
          detectedMimeType: 'application/zip',
          kind: 'archive',
          sha256,
        };
      }
      return {
        valid: true,
        sanitizedName,
        extension: 'zip',
        detectedMimeType: 'application/zip',
        kind: 'archive',
        sha256,
      };
    }
    return {
      valid: false,
      reason: 'Corrupt or empty ZIP container.',
      sanitizedName,
      extension: 'unknown',
      detectedMimeType: 'application/zip',
      kind: 'archive',
      sha256,
    };
  }

  // UTF-8 CSV or TXT
  const textCheck = isValidUtf8Text(buf);
  if (textCheck.ok) {
    if (ext === 'csv' || (ext !== 'txt' && textCheck.looksLikeCsv)) {
      return {
        valid: true,
        sanitizedName,
        extension: 'csv',
        detectedMimeType: 'text/csv',
        kind: 'document',
        sha256,
      };
    }
    if (ext === 'txt' || !ext || params.claimedMimeType === 'text/plain') {
      return {
        valid: true,
        sanitizedName,
        extension: 'txt',
        detectedMimeType: 'text/plain',
        kind: 'document',
        sha256,
      };
    }
    // Text payload disguised as binary extension like .xlsx/.pdf/.png/.jpg
    return {
      valid: false,
      reason: `Plain text content does not match declared ".${ext}" format.`,
      sanitizedName,
      extension: 'unknown',
      detectedMimeType: 'text/plain',
      kind: 'document',
      sha256,
    };
  }

  return {
    valid: false,
    reason: `Unsupported or potentially unsafe file content (extension ".${ext || 'none'}").`,
    sanitizedName,
    extension: 'unknown',
    detectedMimeType: 'application/octet-stream',
    kind: 'document',
    sha256,
  };
}
