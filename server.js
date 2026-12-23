const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');

const port = Number(process.env.PORT || 8080);
const host = process.env.K_SERVICE ? '0.0.0.0' : '127.0.0.1';
const webRoot = path.resolve(__dirname, 'build/web');

const MIME_TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'application/javascript; charset=utf-8',
  '.mjs': 'application/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.svg': 'image/svg+xml',
  '.ico': 'image/x-icon',
  '.wasm': 'application/wasm',
  '.ttf': 'font/ttf',
  '.otf': 'font/otf',
  '.woff': 'font/woff',
  '.woff2': 'font/woff2',
};

function sendFile(res, filePath) {
  const ext = path.extname(filePath).toLowerCase();
  const contentType = MIME_TYPES[ext] || 'application/octet-stream';
  const baseName = path.basename(filePath);
  const isEntry =
    baseName === 'index.html' ||
    baseName === 'flutter_bootstrap.js' ||
    baseName === 'flutter_service_worker.js' ||
    baseName === 'version.json';

  res.writeHead(200, {
    'Content-Type': contentType,
    'Cache-Control': isEntry
      ? 'no-cache, no-store, must-revalidate'
      : 'public, max-age=86400',
    'X-Content-Type-Options': 'nosniff',
  });
  fs.createReadStream(filePath).pipe(res);
}

const server = http.createServer((req, res) => {
  const reqUrl = new URL(req.url || '/', `http://${req.headers.host || 'localhost'}`);
  let relPath = decodeURIComponent(reqUrl.pathname);
  if (relPath === '/') relPath = '/index.html';

  const safePath = path.normalize(path.join(webRoot, relPath));
  if (!safePath.startsWith(webRoot)) {
    res.writeHead(403);
    res.end('Forbidden');
    return;
  }

  fs.stat(safePath, (err, stats) => {
    if (!err && stats.isFile()) {
      sendFile(res, safePath);
      return;
    }

    // Fallback to Flutter SPA index.html for client-side GoRouter paths.
    const indexPath = path.join(webRoot, 'index.html');
    fs.stat(indexPath, (idxErr, idxStats) => {
      if (idxErr || !idxStats.isFile()) {
        res.writeHead(500);
        res.end('Web bundle not built.');
        return;
      }
      sendFile(res, indexPath);
    });
  });
});

server.listen(port, host, () => {
  console.log(`Naurangia Bazaar web server listening on http://localhost:${port}`);
});
