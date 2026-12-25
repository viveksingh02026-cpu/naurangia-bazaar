import crypto from 'node:crypto';
import { GoogleGenAI } from '@google/genai';
import sharp from 'sharp';
import { createGeminiClient } from './geminiClient.js';

export interface EnhanceImageOptions {
  sourceBuffer: Buffer;
  sourceMimeType: 'image/jpeg' | 'image/png' | 'image/webp';
  useAiBackgroundRemoval: boolean;
  whiteBackground?: boolean;
  targetSizePx?: number;
  imageModel?: string;
  aiClient?: GoogleGenAI;
}

export interface EnhancedImageResult {
  webpBuffer: Buffer;
  width: number;
  height: number;
  sizeBytes: number;
  usedAiBackgroundRemoval: boolean;
  sha256: string;
  warnings: string[];
}

export async function enhanceProductImage(
  options: EnhanceImageOptions,
): Promise<EnhancedImageResult> {
  const warnings: string[] = [];
  const targetSize = Math.min(Math.max(options.targetSizePx ?? 800, 320), 1200);
  const useWhiteBg = options.whiteBackground !== false;
  let workingBuffer: Buffer = options.sourceBuffer;
  let usedAi = false;

  // Step 1: Normalize orientation & resize source before sending to AI to save tokens & latency
  const normalizedInput = await sharp(options.sourceBuffer)
    .rotate()
    .resize({
      width: 1024,
      height: 1024,
      fit: 'inside',
      withoutEnlargement: true,
    })
    .png()
    .toBuffer();

  workingBuffer = normalizedInput;

  // Step 2: Optional Nano Banana 3 studio cutout (strictly non-misleading prompt)
  if (options.useAiBackgroundRemoval) {
    try {
      const ai =
        options.aiClient ??
        createGeminiClient({ apiVersion: 'v1beta', timeoutMs: 240_000 });
      const model =
        options.imageModel ||
        process.env.GEMINI_IMAGE_MODEL ||
        'gemini-nano-banana-3';

      const interaction = await ai.interactions.create({
        model,
        // eslint-disable-next-line @typescript-eslint/no-explicit-any
        input: [
          {
            type: 'text',
            text:
              'Remove only the surrounding store/table background around the main retail product. ' +
              'Strictly preserve the exact original product packaging, text labels, brand logo, color, shape, and proportions without modifying or inventing any labels. ' +
              'Return a clean isolated cutout.',
          },
          {
            type: 'image',
            mime_type: 'image/png',
            data: normalizedInput.toString('base64'),
          },
        ] as any,
        response_modalities: ['image'],
        generation_config: {
          thinking_level: 'medium',
        },
        response_format: {
          type: 'image',
          background: useWhiteBg ? 'transparent' : 'opaque',
          mime_type: 'image/png',
          image_size: '1K',
        },
        store: false,
      });

      const base64Out = interaction.output_image?.data;
      if (base64Out) {
        const aiCutout = Buffer.from(base64Out, 'base64');
        // Trim transparent outer border when alpha exists
        workingBuffer = await sharp(aiCutout)
          .ensureAlpha()
          .trim({ threshold: 10 })
          .toBuffer();
        usedAi = true;
      } else {
        warnings.push(
          'AI image model returned no image output; applied local studio enhancement.',
        );
      }
    } catch (err) {
      warnings.push(
        `AI background removal skipped (${(err as Error).message}); applied local studio enhancement.`,
      );
    }
  }

  // Step 3: Crop/pad neatly onto a pure white canvas, balance lighting, strip EXIF, encode WebP
  const innerTarget = Math.round(targetSize * (usedAi ? 0.84 : 0.92));
  const resizedForeground = await sharp(workingBuffer)
    .resize({
      width: innerTarget,
      height: innerTarget,
      fit: 'inside',
      withoutEnlargement: false,
    })
    .modulate({
      brightness: 1.03,
      saturation: 1.04,
    })
    .sharpen({ sigma: 0.7 })
    .toBuffer();

  const backgroundColor = useWhiteBg
    ? { r: 255, g: 255, b: 255, alpha: 1 }
    : { r: 247, g: 245, b: 250, alpha: 1 };

  const webpBuffer = await sharp({
    create: {
      width: targetSize,
      height: targetSize,
      channels: 4,
      background: backgroundColor,
    },
  })
    .composite([{ input: resizedForeground, gravity: 'center' }])
    .flatten({ background: backgroundColor })
    .webp({ quality: 84, effort: 4 })
    .toBuffer();

  const finalMeta = await sharp(webpBuffer).metadata();
  const sha256 = crypto.createHash('sha256').update(webpBuffer).digest('hex');

  return {
    webpBuffer,
    width: finalMeta.width ?? targetSize,
    height: finalMeta.height ?? targetSize,
    sizeBytes: webpBuffer.length,
    usedAiBackgroundRemoval: usedAi,
    sha256,
    warnings,
  };
}
