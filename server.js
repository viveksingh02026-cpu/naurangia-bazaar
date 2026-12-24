const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');

const port = Number(process.env.PORT || 8080);
const host = process.env.K_SERVICE ? '0.0.0.0' : '127.0.0.1';
const webRoot = path.resolve(__dirname, 'build/web');

const RELEASES_BASE =
  'https://github.com/viveksingh02026-cpu/naurangia-bazaar/releases/latest/download';
const UNIVERSAL_APK_URL = `${RELEASES_BASE}/naurangia-bazaar.apk`;
const ARM64_APK_URL = `${RELEASES_BASE}/naurangia-bazaar-arm64.apk`;
const CANONICAL_DOWNLOAD_URL = 'https://naurangia-bazaar.cloud.run/app.apk';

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

function sendRedirect(res, locationUrl) {
  res.writeHead(302, {
    Location: locationUrl,
    'Cache-Control': 'no-cache, no-store, must-revalidate',
    'X-Content-Type-Options': 'nosniff',
  });
  res.end();
}

function renderDownloadPageHtml() {
  return `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>Download Naurangia Bazaar App (.apk) — नौरंगिया बाज़ार</title>
  <style>
    :root {
      color-scheme: light;
      --primary: #D95D24;
      --primary-dark: #B34312;
      --bg: #FFF9F4;
      --card: #FFFFFF;
      --text: #1E293B;
      --muted: #64748B;
      --border: #E2E8F0;
      --green: #15803D;
    }
    * { box-sizing: border-box; }
    body {
      margin: 0;
      font-family: system-ui, -apple-system, Segoe UI, Roboto, sans-serif;
      background: var(--bg);
      color: var(--text);
      padding: 24px 16px;
      display: flex;
      justify-content: center;
    }
    .card {
      width: 100%;
      max-width: 520px;
      background: var(--card);
      border: 1px solid var(--border);
      border-radius: 20px;
      padding: 28px 24px;
      box-shadow: 0 12px 30px rgba(30, 41, 59, 0.08);
      text-align: center;
    }
    .badge {
      display: inline-block;
      background: #FFEDD5;
      color: var(--primary-dark);
      font-weight: 700;
      font-size: 12px;
      padding: 6px 12px;
      border-radius: 999px;
      letter-spacing: 0.4px;
    }
    h1 {
      margin: 12px 0 4px;
      font-size: 26px;
      font-weight: 800;
      color: var(--primary-dark);
    }
    .sub {
      margin: 0 0 20px;
      color: var(--muted);
      font-size: 14px;
      line-height: 1.45;
    }
    .qr-box {
      display: inline-block;
      background: #FFFFFF;
      border: 2px solid var(--primary);
      border-radius: 16px;
      padding: 14px;
      margin-bottom: 14px;
    }
    .qr-box img {
      display: block;
      width: 220px;
      height: 220px;
    }
    .scan-hint {
      font-size: 14px;
      font-weight: 700;
      margin: 4px 0 18px;
      color: var(--text);
    }
    .btn {
      display: block;
      width: 100%;
      text-decoration: none;
      font-weight: 700;
      padding: 14px 18px;
      border-radius: 12px;
      margin-bottom: 10px;
      font-size: 15px;
      cursor: pointer;
      border: none;
    }
    .btn-primary {
      background: var(--green);
      color: #FFFFFF;
    }
    .btn-secondary {
      background: #FFF7ED;
      color: var(--primary-dark);
      border: 1px solid #FED7AA;
    }
    .btn-outline {
      background: #FFFFFF;
      color: var(--text);
      border: 1px solid var(--border);
    }
    .steps {
      text-align: left;
      background: #F8FAFC;
      border-radius: 12px;
      padding: 14px 16px;
      margin-top: 16px;
      font-size: 13px;
      color: var(--muted);
      line-height: 1.55;
    }
    .steps strong { color: var(--text); }
    .url-pill {
      margin-top: 14px;
      font-family: ui-monospace, SFMono-Regular, monospace;
      font-size: 12px;
      color: var(--muted);
      word-break: break-all;
    }
    @media print {
      body { background: #FFFFFF; padding: 0; }
      .card { box-shadow: none; border: 2px solid var(--text); }
      .no-print { display: none !important; }
    }
  </style>
</head>
<body>
  <main class="card">
    <span class="badge">NAURANGIA CHAURAHA • UTTAR PRADESH</span>
    <h1>NAURANGIA BAZAAR</h1>
    <p class="sub">Your Local Market, Now Digital • आपका स्थानीय बाज़ार, अब डिजिटल</p>

    <div class="qr-box">
      <img src="/qr-download.svg" alt="Scan QR to download Naurangia Bazaar Android App" />
    </div>
    <p class="scan-hint">
      Scan QR to download Android App directly<br />
      ऐप डाउनलोड करने के लिए QR स्कैन करें
    </p>

    <a class="btn btn-primary no-print" href="/app.apk" download="naurangia-bazaar.apk">
      Download Android App (.apk) • ऐप डाउनलोड करें
    </a>
    <a class="btn btn-secondary no-print" href="/app-arm64.apk" download="naurangia-bazaar-arm64.apk">
      Fast Light APK (21 MB — Modern Android)
    </a>
    <a class="btn btn-outline no-print" href="/">
      Open Web Version • वेबसाइट खोलें
    </a>
    <button class="btn btn-outline no-print" type="button" onclick="window.print()">
      Print QR Poster • QR पोस्टर प्रिंट करें
    </button>

    <div class="steps">
      <strong>Android Install Guide (एंड्रॉइड इंस्टॉल विधि):</strong><br />
      1. Scan the QR or tap <strong>Download Android App</strong>.<br />
      2. Open downloaded <strong>naurangia-bazaar.apk</strong>.<br />
      3. If prompted, enable <strong>Allow from this source</strong> (अज्ञात स्रोत की अनुमति दें) and tap <strong>Install</strong>.
    </div>

    <div class="url-pill">${CANONICAL_DOWNLOAD_URL}</div>
  </main>
</body>
</html>`;
}

const server = http.createServer((req, res) => {
  const reqUrl = new URL(req.url || '/', `http://${req.headers.host || 'localhost'}`);
  let relPath = decodeURIComponent(reqUrl.pathname);

  if (relPath === '/app.apk' || relPath === '/apk' || relPath === '/download.apk') {
    sendRedirect(res, UNIVERSAL_APK_URL);
    return;
  }
  if (relPath === '/app-arm64.apk') {
    sendRedirect(res, ARM64_APK_URL);
    return;
  }
  if (relPath === '/download' || relPath === '/qr' || relPath === '/install') {
    res.writeHead(200, {
      'Content-Type': 'text/html; charset=utf-8',
      'Cache-Control': 'no-cache, no-store, must-revalidate',
      'X-Content-Type-Options': 'nosniff',
    });
    res.end(renderDownloadPageHtml());
    return;
  }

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
