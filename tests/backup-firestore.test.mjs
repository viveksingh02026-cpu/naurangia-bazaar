import assert from 'node:assert/strict';
import test from 'node:test';
import { execFileSync } from 'node:child_process';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

import { serializeFirestoreValue } from '../scripts/backup_firestore.mjs';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const repoRoot = path.resolve(__dirname, '..');

test('serializeFirestoreValue preserves Timestamp, GeoPoint, DocumentReference, and Bytes cleanly', () => {
  const fakeTs = {
    seconds: 1700000000,
    nanoseconds: 500,
    toDate: () => new Date('2023-11-14T22:13:20.000Z'),
  };
  const fakeGeo = { latitude: 26.7, longitude: 83.9 };
  const fakeRef = { path: 'shops/shop_1', firestore: {} };
  const buf = Buffer.from('hello');

  const res = serializeFirestoreValue({
    ts: fakeTs,
    geo: fakeGeo,
    ref: fakeRef,
    raw: buf,
    nested: [{ ok: true }],
  });

  assert.deepEqual(res, {
    ts: {
      __type: 'Timestamp',
      seconds: 1700000000,
      nanoseconds: 500,
      iso: '2023-11-14T22:13:20.000Z',
    },
    geo: { __type: 'GeoPoint', latitude: 26.7, longitude: 83.9 },
    ref: { __type: 'DocumentReference', path: 'shops/shop_1' },
    raw: { __type: 'Bytes', base64: Buffer.from('hello').toString('base64') },
    nested: [{ ok: true }],
  });
});

test('backup_firestore refuses to write backup inside git repo by default', () => {
  const insideRepoOut = path.join(repoRoot, 'backups-accidental');
  assert.throws(
    () => {
      execFileSync(
        process.execPath,
        [path.join(repoRoot, 'scripts/backup_firestore.mjs'), '--out', insideRepoOut],
        { encoding: 'utf8', stdio: 'pipe' },
      );
    },
    (err) => err.status === 1 && String(err.stderr).includes('Refusing to write backup inside git repo'),
  );
});
