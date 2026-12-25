import { parse as parseCsv } from 'csv-parse/sync';
import ExcelJS from 'exceljs';
import { PDFParse } from 'pdf-parse';
import { SUPPORTED_UNITS, SupportedUnit } from '../../types/aiListing.js';

export interface ParsedDocumentOutput {
  sourceFileName: string;
  extension: 'xlsx' | 'csv' | 'pdf' | 'txt';
  extractedText: string;
  structuredRows: Array<Record<string, string>>;
  isLikelyScannedPdf: boolean;
  warnings: string[];
  rawPdfBuffer?: Buffer;
}

const MAX_SPREADSHEET_ROWS = 500;
const MAX_BATCH_CHARS = 14_000;

function stringifyExcelCell(val: ExcelJS.CellValue): string {
  if (val === null || val === undefined) return '';
  if (typeof val === 'string' || typeof val === 'number' || typeof val === 'boolean') {
    return String(val).trim();
  }
  if (val instanceof Date) {
    return val.toISOString();
  }
  if (typeof val === 'object') {
    if ('result' in val && val.result !== undefined) {
      return String(val.result).trim();
    }
    if ('text' in val && typeof val.text === 'string') {
      return val.text.trim();
    }
    if ('richText' in val && Array.isArray(val.richText)) {
      return val.richText.map((r) => r.text ?? '').join('').trim();
    }
    if ('hyperlink' in val && typeof val.hyperlink === 'string') {
      return val.text ? String(val.text).trim() : val.hyperlink.trim();
    }
  }
  return '';
}

function detectDelimiter(text: string): string {
  const firstLine = text.split(/\r?\n/, 1)[0] ?? '';
  const commas = (firstLine.match(/,/g) ?? []).length;
  const semis = (firstLine.match(/;/g) ?? []).length;
  const tabs = (firstLine.match(/\t/g) ?? []).length;
  if (tabs > commas && tabs >= semis) return '\t';
  if (semis > commas && semis > 0) return ';';
  return ',';
}

export async function parseXlsxBuffer(
  fileName: string,
  buffer: Buffer,
): Promise<ParsedDocumentOutput> {
  const workbook = new ExcelJS.Workbook();
  // eslint-disable-next-line @typescript-eslint/no-explicit-any
  await workbook.xlsx.load(buffer as any);

  const warnings: string[] = [];
  const structuredRows: Array<Record<string, string>> = [];
  const textBlocks: string[] = [];

  for (const sheet of workbook.worksheets) {
    if (structuredRows.length >= MAX_SPREADSHEET_ROWS) {
      warnings.push(
        `Truncated extra spreadsheet rows after ${MAX_SPREADSHEET_ROWS} items.`,
      );
      break;
    }

    let headers: string[] = [];
    sheet.eachRow({ includeEmpty: false }, (row) => {
      if (structuredRows.length >= MAX_SPREADSHEET_ROWS) return;
      const values = (row.values as ExcelJS.CellValue[])
        .slice(1)
        .map(stringifyExcelCell);
      if (values.every((v) => !v)) return;

      if (headers.length === 0) {
        headers = values.map((h, i) => h || `col_${i + 1}`);
        textBlocks.push(`[Sheet: ${sheet.name}] Columns: ${headers.join(' | ')}`);
        return;
      }

      const record: Record<string, string> = {};
      for (let i = 0; i < Math.max(headers.length, values.length); i++) {
        const key = headers[i] || `col_${i + 1}`;
        const cell = values[i] ?? '';
        if (cell) record[key] = cell;
      }
      if (Object.keys(record).length > 0) {
        structuredRows.push(record);
        textBlocks.push(JSON.stringify(record));
      }
    });
  }

  return {
    sourceFileName: fileName,
    extension: 'xlsx',
    extractedText: textBlocks.join('\n'),
    structuredRows,
    isLikelyScannedPdf: false,
    warnings,
  };
}

export function parseCsvBuffer(
  fileName: string,
  buffer: Buffer,
): ParsedDocumentOutput {
  const raw = buffer.toString('utf8').replace(/^\uFEFF/, '');
  const delimiter = detectDelimiter(raw);
  const warnings: string[] = [];

  const rows = parseCsv(raw, {
    columns: true,
    skip_empty_lines: true,
    trim: true,
    relax_column_count: true,
    delimiter,
  }) as Array<Record<string, unknown>>;

  const capped = rows.slice(0, MAX_SPREADSHEET_ROWS);
  if (rows.length > MAX_SPREADSHEET_ROWS) {
    warnings.push(
      `CSV had ${rows.length} rows; capped at ${MAX_SPREADSHEET_ROWS} per import job.`,
    );
  }

  const structuredRows = capped.map((row) => {
    const clean: Record<string, string> = {};
    for (const [k, v] of Object.entries(row)) {
      const val = String(v ?? '').trim();
      if (val) clean[k.trim()] = val;
    }
    return clean;
  });

  const extractedText = structuredRows
    .map((r) => JSON.stringify(r))
    .join('\n');

  return {
    sourceFileName: fileName,
    extension: 'csv',
    extractedText,
    structuredRows,
    isLikelyScannedPdf: false,
    warnings,
  };
}

export async function parsePdfBuffer(
  fileName: string,
  buffer: Buffer,
): Promise<ParsedDocumentOutput> {
  const warnings: string[] = [];
  const parser = new PDFParse({ data: buffer });
  let extractedText = '';
  try {
    const result = await parser.getText();
    extractedText = (result.text ?? '').trim();
  } catch (err) {
    warnings.push(`PDF text parser fallback triggered: ${(err as Error).message}`);
  } finally {
    await parser.destroy();
  }

  const isLikelyScannedPdf = extractedText.replace(/\s+/g, '').length < 40;
  return {
    sourceFileName: fileName,
    extension: 'pdf',
    extractedText,
    structuredRows: [],
    isLikelyScannedPdf,
    warnings,
    rawPdfBuffer: isLikelyScannedPdf ? buffer : undefined,
  };
}

export function parseTxtBuffer(
  fileName: string,
  buffer: Buffer,
): ParsedDocumentOutput {
  const cleaned = buffer
    .toString('utf8')
    .replace(/^\uFEFF/, '')
    .replace(/\r\n/g, '\n')
    .split('\n')
    .map((l) => l.trim())
    .filter(Boolean)
    .join('\n');

  return {
    sourceFileName: fileName,
    extension: 'txt',
    extractedText: cleaned,
    structuredRows: [],
    isLikelyScannedPdf: false,
    warnings: [],
  };
}

export function normalizeUnit(raw: string | undefined | null): SupportedUnit {
  const lower = (raw ?? '').trim().toLowerCase();
  if ((SUPPORTED_UNITS as readonly string[]).includes(lower)) {
    return lower as SupportedUnit;
  }
  switch (lower) {
    case 'kilogram':
    case 'kilograms':
    case 'kgs':
    case 'kilo':
      return 'kg';
    case 'gm':
    case 'gms':
    case 'gram':
    case 'grams':
      return 'g';
    case 'l':
    case 'ltr':
    case 'liter':
    case 'litres':
    case 'liters':
      return 'litre';
    case 'milliliter':
    case 'millilitre':
      return 'ml';
    case 'pc':
    case 'piece':
    case 'pieces':
    case 'unit':
    case 'nos':
      return 'pcs';
    case 'pkt':
    case 'packet':
    case 'pouch':
      return 'pack';
    case 'doz':
      return 'dozen';
    case 'carton':
      return 'box';
    case 'btl':
      return 'bottle';
    case 'sack':
    case 'bori':
      return 'bag';
    default:
      return 'pcs';
  }
}

export function chunkTextIntoBatches(
  text: string,
  maxChars: number = MAX_BATCH_CHARS,
): string[] {
  const trimmed = text.trim();
  if (!trimmed) return [];
  if (trimmed.length <= maxChars) return [trimmed];

  const lines = trimmed.split('\n');
  const batches: string[] = [];
  let current = '';

  for (const line of lines) {
    if (current.length + line.length + 1 > maxChars && current.length > 0) {
      batches.push(current);
      current = '';
    }
    if (line.length > maxChars) {
      if (current) {
        batches.push(current);
        current = '';
      }
      for (let i = 0; i < line.length; i += maxChars) {
        batches.push(line.slice(i, i + maxChars));
      }
    } else {
      current = current ? `${current}\n${line}` : line;
    }
  }
  if (current) batches.push(current);
  return batches;
}
