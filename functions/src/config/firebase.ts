import { getApps, initializeApp, App } from 'firebase-admin/app';
import { getAuth, Auth } from 'firebase-admin/auth';
import { getFirestore, Firestore } from 'firebase-admin/firestore';
import { getStorage, Storage } from 'firebase-admin/storage';

export const NAMED_DATABASE_ID =
  process.env.FIRESTORE_DATABASE_ID || 'naurangia-bazaar-db';
export const DEFAULT_STORAGE_BUCKET =
  process.env.STORAGE_BUCKET || 'gentle-seat-dlcf1.firebasestorage.app';

export const BOOTSTRAP_SUPER_ADMIN_EMAIL = 'viveksingh02026@gmail.com';
export const REGION = 'asia-southeast1';
export const ENFORCE_APP_CHECK = process.env.ENFORCE_APP_CHECK === 'true';

export function getFirebaseApp(): App {
  if (getApps().length > 0) {
    return getApps()[0]!;
  }
  return initializeApp({
    storageBucket: DEFAULT_STORAGE_BUCKET,
  });
}

let cachedDb: Firestore | null = null;
export function getDb(): Firestore {
  if (!cachedDb) {
    cachedDb = getFirestore(getFirebaseApp(), NAMED_DATABASE_ID);
  }
  return cachedDb;
}

export function getFirebaseAuth(): Auth {
  return getAuth(getFirebaseApp());
}

export function getFirebaseStorage(): Storage {
  return getStorage(getFirebaseApp());
}
