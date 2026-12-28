#!/usr/bin/env node
/**
 * Read-only Firestore Backup Script for Naurangia Bazaar (Spark-safe, zero writes).
 *
 * Security & Safety Guarantees:
 * - Strictly READ-ONLY: never writes, updates, or deletes anything in Firestore.
 * - Never embeds, reads, or prints service-account credentials; uses ADC /
 *   GOOGLE_APPLICATION_CREDENTIALS environment variable.
 * - Default output directory is OUTSIDE the git repository ($HOME/backups/...)
 *   and refuses to write inside a git worktree unless --allow-repo-out is passed.
 * - Locks permissions to 0700 (dir) and 0600 (JSON files) because users/orders/KYC
 *   contain PII.
 *
 * Usage:
 *   GOOGLE_APPLICATION_CREDENTIALS=/path/outside/repo/sa.json \
 *     node scripts/backup_firestore.mjs [--dry-run] [--out /path/outside/repo]
 */

import crypto from 'node:crypto';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';

const require = createRequire(import.meta.url);
const DEFAULT_DATABASE_ID = 'naurangia-bazaar-db';

function parseArgs(argv) {
  const args = { dryRun: false, outDir: null, allowRepoOut: false };
  for (let i = 2; i < argv.length; i += 1) {
    const a = argv[i];
    if (a === '--dry-run') {
      args.dryRun = true;
    } else if (a === '--allow-repo-out') {
      args.allowRepoOut = true;
    } else if (a === '--out' && argv[i + 1]) {
      args.outDir = argv[i + 1];
      i += 1;
    } else if (a.startsWith('--out=')) {
      args.outDir = a.slice('--out='.length);
    }
  }
  return args;
}

function isInsideGitRepo(targetPath) {
  let cur = path.resolve(targetPath);
  while (true) {
    if (fs.existsSync(path.join(cur, '.git'))) {
      return cur;
    }
    const parent = path.dirname(cur);
    if (parent === cur) return null;
    cur = parent;
  }
}

/**
 * Converts Firestore special types (Timestamp, GeoPoint, DocumentReference, Buffer/Uint8Array)
 * into lossless JSON-serializable values.
 */
export function serializeFirestoreValue(val) {
  if (val === null || val === undefined) return val;
  if (typeof val !== 'object') return val;
  if (Array.isArray(val)) return val.map(serializeFirestoreValue);
  if (val instanceof Date) {
    return { __type: 'Timestamp', iso: val.toISOString() };
  }
  if (typeof val.toDate === 'function' && typeof val.seconds === 'number') {
    return {
      __type: 'Timestamp',
      seconds: val.seconds,
      nanoseconds: val.nanoseconds ?? 0,
      iso: val.toDate().toISOString(),
    };
  }
  if (typeof val.latitude === 'number' && typeof val.longitude === 'number' && Object.keys(val).length <= 3) {
    return { __type: 'GeoPoint', latitude: val.latitude, longitude: val.longitude };
  }
  if (typeof val.path === 'string' && typeof val.firestore === 'object') {
    return { __type: 'DocumentReference', path: val.path };
  }
  if (Buffer.isBuffer(val) || val instanceof Uint8Array) {
    return { __type: 'Bytes', base64: Buffer.from(val).toString('base64') };
  }
  const out = {};
  for (const [k, v] of Object.entries(val)) {
    out[k] = serializeFirestoreValue(v);
  }
  return out;
}

async function exportCollectionRecursive(colRef) {
  const snap = await colRef.get();
  const docs = [];
  for (const docSnap of snap.docs) {
    const subcols = await docSnap.ref.listCollections();
    const subcollections = {};
    for (const sub of subcols) {
      subcollections[sub.id] = await exportCollectionRecursive(sub);
    }
    docs.push({
      id: docSnap.id,
      path: docSnap.ref.path,
      data: serializeFirestoreValue(docSnap.data() || {}),
      ...(Object.keys(subcollections).length > 0 ? { subcollections } : {}),
    });
  }
  return docs;
}

function countDocsRecursive(docs) {
  let total = docs.length;
  for (const d of docs) {
    if (d.subcollections) {
      for (const subDocs of Object.values(d.subcollections)) {
        total += countDocsRecursive(subDocs);
      }
    }
  }
  return total;
}

async function main() {
  const args = parseArgs(process.argv);
  const databaseId = process.env.FIRESTORE_DATABASE_ID || DEFAULT_DATABASE_ID;
  const stamp = new Date().toISOString().replace(/[:.]/g, '-');
  const outDir = path.resolve(
    args.outDir || process.env.BACKUP_OUT_DIR || path.join(os.homedir(), 'backups', `naurangia-db-${stamp}`),
  );

  const repoRoot = isInsideGitRepo(outDir);
  if (repoRoot && !args.allowRepoOut) {
    console.error(`Refusing to write backup inside git repo (${repoRoot}). Use an external path like $HOME/backups/.`);
    process.exit(1);
  }

  let admin;
  try {
    admin = require('firebase-admin');
  } catch {
    console.error('firebase-admin is required. Run: npm install --no-save firebase-admin (in a scratch/CI dir) or pass NODE_PATH.');
    process.exit(1);
  }

  if (!admin.apps.length) {
    admin.initializeApp();
  }
  const db = admin.firestore();
  db.settings({ databaseId });

  const rootCollections = await db.listCollections();
  console.log(`Database: ${databaseId}`);
  console.log(`Mode: ${args.dryRun ? 'DRY-RUN (no files written)' : `BACKUP -> ${outDir}`}`);
  console.log(`Root collections discovered: ${rootCollections.map((c) => c.id).join(', ') || '(none)'}`);

  if (!args.dryRun) {
    fs.mkdirSync(outDir, { recursive: true, mode: 0o700 });
    fs.chmodSync(outDir, 0o700);
  }

  const manifest = {
    databaseId,
    exportedAt: new Date().toISOString(),
    readOnly: true,
    collections: {},
    totalDocumentsIncludingSubcollections: 0,
  };

  for (const col of rootCollections) {
    const docs = await exportCollectionRecursive(col);
    const totalCount = countDocsRecursive(docs);
    manifest.totalDocumentsIncludingSubcollections += totalCount;

    if (args.dryRun) {
      console.log(`  [dry-run] ${col.id}: rootDocs=${docs.length}, totalWithSubcollections=${totalCount}`);
      manifest.collections[col.id] = { rootDocs: docs.length, totalDocs: totalCount };
      continue;
    }

    const fileName = `${col.id}.json`;
    const filePath = path.join(outDir, fileName);
    const payload = JSON.stringify({ collection: col.id, docs }, null, 2) + '\n';
    fs.writeFileSync(filePath, payload, { encoding: 'utf8', mode: 0o600 });
    fs.chmodSync(filePath, 0o600);
    const sha256 = crypto.createHash('sha256').update(payload).digest('hex');
    manifest.collections[col.id] = {
      file: fileName,
      rootDocs: docs.length,
      totalDocs: totalCount,
      bytes: Buffer.byteLength(payload, 'utf8'),
      sha256,
    };
    console.log(`  [exported] ${col.id}: rootDocs=${docs.length}, totalWithSubcollections=${totalCount} -> ${fileName}`);
  }

  if (!args.dryRun) {
    const manifestPath = path.join(outDir, 'manifest.json');
    fs.writeFileSync(manifestPath, JSON.stringify(manifest, null, 2) + '\n', { encoding: 'utf8', mode: 0o600 });
    fs.chmodSync(manifestPath, 0o600);
    console.log(`Backup complete: ${manifest.totalDocumentsIncludingSubcollections} docs saved to ${outDir}`);
  } else {
    console.log(`Dry-run complete: ${manifest.totalDocumentsIncludingSubcollections} docs across ${rootCollections.length} root collections.`);
  }
}

const isDirectRun = process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url);
if (isDirectRun) {
  main().catch((err) => {
    console.error('[backup_firestore ERROR]', err.message);
    process.exit(1);
  });
}
