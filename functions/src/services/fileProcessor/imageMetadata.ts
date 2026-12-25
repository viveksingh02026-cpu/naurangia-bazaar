import crypto from 'node:crypto';
import sharp from 'sharp';

export interface ProcessedImageMetadata {
  width: number;
  height: number;
  format: string;
  hasAlpha: boolean;
  sizeBytes: number;
  sha256: string;
  aspectRatio: number;
}

export async function inspectImageMetadata(
  buffer: Buffer,
): Promise<ProcessedImageMetadata> {
  const sha256 = crypto.createHash('sha256').update(buffer).digest('hex');
  const meta = await sharp(buffer).metadata();
  const width = meta.width ?? 0;
  const height = meta.height ?? 0;
  if (width <= 0 || height <= 0 || !meta.format) {
    throw new Error('Corrupt or undecodable image binary.');
  }
  return {
    width,
    height,
    format: meta.format,
    hasAlpha: Boolean(meta.hasAlpha),
    sizeBytes: buffer.length,
    sha256,
    aspectRatio: Number((width / height).toFixed(3)),
  };
}
