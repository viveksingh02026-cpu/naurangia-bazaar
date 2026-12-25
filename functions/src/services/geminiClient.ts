import { GoogleGenAI } from '@google/genai';
import { defineSecret } from 'firebase-functions/params';

export const GEMINI_API_KEY_SECRET = defineSecret('GEMINI_API_KEY');

export function resolveGeminiApiKey(): string {
  let key = '';
  try {
    key = GEMINI_API_KEY_SECRET.value() || '';
  } catch {
    key = '';
  }
  if (!key) {
    key = process.env.GEMINI_API_KEY || '';
  }
  return key.trim();
}

export function createGeminiClient(options?: {
  apiKey?: string;
  apiVersion?: 'v1' | 'v1beta';
  timeoutMs?: number;
}): GoogleGenAI {
  const apiKey = (options?.apiKey ?? resolveGeminiApiKey()).trim();
  if (!apiKey) {
    throw new Error(
      'GEMINI_API_KEY is not configured on the backend. Set it in Firebase Secret Manager or functions/.env.local.',
    );
  }
  return new GoogleGenAI({
    apiKey,
    httpOptions: {
      ...(options?.apiVersion ? { apiVersion: options.apiVersion } : {}),
      timeout: options?.timeoutMs ?? 120_000,
    },
  });
}
