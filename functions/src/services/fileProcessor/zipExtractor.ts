import path from 'node:path';
import yauzl from 'yauzl';
import {
  sanitizeFileName,
  validateUploadedBuffer,
  ValidatedFileResult,
} from './mimeValidator.js';

export interface ExtractedZipEntry {
  entryPath: string;
  sanitizedName: string;
  buffer: Buffer;
  validation: ValidatedFileResult;
}

export interface SafeZipResult {
  documents: ExtractedZipEntry[];
  images: ExtractedZipEntry[];
  skippedWarnings: string[];
  totalUncompressedBytes: number;
}

const DEFAULT_MAX_ENTRIES = Number(process.env.AI_MAX_ZIP_ENTRIES || 250);
const DEFAULT_MAX_ENTRY_BYTES = 15 * 1024 * 1024;
const DEFAULT_MAX_TOTAL_BYTES = Number(
  process.env.AI_MAX_ZIP_UNCOMPRESSED_BYTES || 64 * 1024 * 1024,
);
const MAX_COMPRESSION_RATIO = 120;

export function isUnsafeZipPath(entryName: string): boolean {
  const normalized = entryName.replace(/\\/g, '/').trim();
  if (!normalized) return true;
  if (normalized.startsWith('/')) return true;
  if (/^[a-zA-Z]:/.test(normalized)) return true;
  const parts = normalized.split('/');
  if (parts.some((p) => p === '..')) return true;
  // Skip macOS resource forks / hidden metadata
  if (normalized.startsWith('__MACOSX/') || parts.some((p) => p.startsWith('._'))) {
    return true;
  }
  return false;
}

function isSymlinkEntry(externalFileAttributes: number): boolean {
  const unixMode = (externalFileAttributes >>> 16) & 0o170000;
  return unixMode === 0o120000;
}

export async function extractSafeZipArchive(
  zipBuffer: Buffer,
  options?: {
    maxEntries?: number;
    maxEntryBytes?: number;
    maxTotalBytes?: number;
  },
): Promise<SafeZipResult> {
  const maxEntries = options?.maxEntries ?? DEFAULT_MAX_ENTRIES;
  const maxEntryBytes = options?.maxEntryBytes ?? DEFAULT_MAX_ENTRY_BYTES;
  const maxTotalBytes = options?.maxTotalBytes ?? DEFAULT_MAX_TOTAL_BYTES;

  return new Promise((resolve, reject) => {
    yauzl.fromBuffer(zipBuffer, { lazyEntries: true }, (err, zipfile) => {
      if (err || !zipfile) {
        reject(new Error(`Invalid ZIP archive: ${err?.message ?? 'unreadable'}`));
        return;
      }

      const documents: ExtractedZipEntry[] = [];
      const images: ExtractedZipEntry[] = [];
      const skippedWarnings: string[] = [];
      let entryCount = 0;
      let totalBytes = 0;
      let failed = false;

      const abortZip = (message: string) => {
        if (failed) return;
        failed = true;
        try {
          zipfile.close();
        } catch {
          // ignore
        }
        reject(new Error(message));
      };

      zipfile.on('entry', (entry) => {
        if (failed) return;
        const normalized = entry.fileName.replace(/\\/g, '/');

        // Directory entry
        if (normalized.endsWith('/')) {
          zipfile.readEntry();
          return;
        }

        entryCount++;
        if (entryCount > maxEntries) {
          abortZip(`ZIP archive exceeds maximum entry limit (${maxEntries}).`);
          return;
        }

        if (isUnsafeZipPath(entry.fileName)) {
          skippedWarnings.push(`Skipped unsafe or metadata path: ${entry.fileName}`);
          zipfile.readEntry();
          return;
        }

        if (isSymlinkEntry(entry.externalFileAttributes)) {
          skippedWarnings.push(`Rejected symlink entry: ${entry.fileName}`);
          zipfile.readEntry();
          return;
        }

        if (entry.uncompressedSize > maxEntryBytes) {
          abortZip(
            `ZIP entry "${entry.fileName}" exceeds per-file limit (${maxEntryBytes} bytes).`,
          );
          return;
        }

        if (
          entry.compressedSize > 0 &&
          entry.uncompressedSize > 1024 * 1024 &&
          entry.uncompressedSize / entry.compressedSize > MAX_COMPRESSION_RATIO
        ) {
          abortZip(
            `ZIP entry "${entry.fileName}" rejected due to suspicious compression ratio (zip bomb guard).`,
          );
          return;
        }

        zipfile.openReadStream(entry, (streamErr, readStream) => {
          if (streamErr || !readStream) {
            skippedWarnings.push(`Failed reading ${entry.fileName}`);
            zipfile.readEntry();
            return;
          }

          const chunks: Buffer[] = [];
          let entryBytes = 0;
          let entryAborted = false;

          readStream.on('data', (chunk: Buffer) => {
            entryBytes += chunk.length;
            totalBytes += chunk.length;
            if (entryBytes > maxEntryBytes || totalBytes > maxTotalBytes) {
              entryAborted = true;
              readStream.destroy();
              abortZip(
                `ZIP extraction aborted: exceeded safety uncompressed limit (${maxTotalBytes} bytes).`,
              );
              return;
            }
            chunks.push(chunk);
          });

          readStream.on('error', () => {
            if (!entryAborted && !failed) {
              skippedWarnings.push(`Corrupt stream in ${entry.fileName}`);
              zipfile.readEntry();
            }
          });

          readStream.on('end', async () => {
            if (entryAborted || failed) return;
            try {
              const fileBuf = Buffer.concat(chunks);
              const baseName = path.posix.basename(normalized);
              const validation = await validateUploadedBuffer({
                fileName: baseName,
                buffer: fileBuf,
              });

              if (!validation.valid) {
                skippedWarnings.push(
                  `Rejected "${baseName}": ${validation.reason ?? 'invalid content'}`,
                );
              } else if (validation.kind === 'archive') {
                skippedWarnings.push(
                  `Skipped nested ZIP "${baseName}" (nested archives are blocked).`,
                );
              } else {
                const extracted: ExtractedZipEntry = {
                  entryPath: normalized,
                  sanitizedName: sanitizeFileName(baseName),
                  buffer: fileBuf,
                  validation,
                };
                if (validation.kind === 'image') {
                  images.push(extracted);
                } else {
                  documents.push(extracted);
                }
              }
            } catch (valErr) {
              skippedWarnings.push(
                `Validation error for ${entry.fileName}: ${(valErr as Error).message}`,
              );
            }
            zipfile.readEntry();
          });
        });
      });

      zipfile.on('end', () => {
        if (!failed) {
          resolve({
            documents,
            images,
            skippedWarnings,
            totalUncompressedBytes: totalBytes,
          });
        }
      });

      zipfile.on('error', (zipErr) => {
        abortZip(`ZIP stream failed: ${zipErr.message}`);
      });

      zipfile.readEntry();
    });
  });
}
