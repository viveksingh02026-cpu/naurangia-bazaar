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

    <div class="url-pill">
      ${CANONICAL_DOWNLOAD_URL} •
      <a href="/privacy-policy" style="color:inherit;">Privacy Policy</a>
    </div>
  </main>
</body>
</html>`;
}

function renderPrivacyPolicyHtml() {
  return `<!DOCTYPE html>
<html lang="en">
<head>
  <meta charset="utf-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1" />
  <title>Privacy Policy — NAURANGIA BAZAAR (नौरंगिया बाज़ार)</title>
  <style>
    :root {
      color-scheme: light;
      --primary: #D95D24;
      --primary-dark: #B34312;
      --bg: #FFF9F4;
      --card: #FFFFFF;
      --text: #1E293B;
      --muted: #475569;
      --border: #E2E8F0;
    }
    * { box-sizing: border-box; }
    body {
      margin: 0;
      font-family: system-ui, -apple-system, Segoe UI, Roboto, sans-serif;
      background: var(--bg);
      color: var(--text);
      padding: 28px 16px 48px;
      line-height: 1.6;
    }
    .container {
      max-width: 780px;
      margin: 0 auto;
      background: var(--card);
      border: 1px solid var(--border);
      border-radius: 18px;
      padding: 28px 24px;
      box-shadow: 0 10px 28px rgba(30, 41, 59, 0.06);
    }
    .badge {
      display: inline-block;
      background: #FFEDD5;
      color: var(--primary-dark);
      font-weight: 700;
      font-size: 12px;
      padding: 5px 11px;
      border-radius: 999px;
    }
    h1 {
      margin: 12px 0 4px;
      font-size: 28px;
      font-weight: 800;
      color: var(--primary-dark);
    }
    .meta {
      margin: 0 0 22px;
      color: var(--muted);
      font-size: 14px;
    }
    h2 {
      margin: 24px 0 8px;
      font-size: 18px;
      font-weight: 700;
      color: var(--text);
      border-bottom: 1px solid var(--border);
      padding-bottom: 6px;
    }
    p, li {
      color: var(--muted);
      font-size: 15px;
    }
    ul {
      padding-left: 20px;
      margin: 8px 0 12px;
    }
    li { margin-bottom: 6px; }
    .hi-box {
      background: #FFF7ED;
      border: 1px solid #FED7AA;
      border-radius: 12px;
      padding: 16px 18px;
      margin-top: 24px;
    }
    .hi-box h2 {
      margin-top: 0;
      border-bottom-color: #FED7AA;
      color: var(--primary-dark);
    }
    .nav-links {
      margin-top: 24px;
      display: flex;
      gap: 12px;
      flex-wrap: wrap;
    }
    .nav-links a {
      display: inline-block;
      padding: 10px 16px;
      border-radius: 10px;
      text-decoration: none;
      font-weight: 600;
      font-size: 14px;
      border: 1px solid var(--border);
      color: var(--text);
      background: #FFFFFF;
    }
    .nav-links a.primary {
      background: var(--primary);
      border-color: var(--primary);
      color: #FFFFFF;
    }
  </style>
</head>
<body>
  <main class="container">
    <span class="badge">NAURANGIA BAZAAR • PRIVACY POLICY</span>
    <h1>Privacy Policy</h1>
    <p class="meta">
      <strong>App Name:</strong> NAURANGIA BAZAAR (<code>com.naurangiabazaar.naurangia_bazaar</code>)<br />
      <strong>Service Area:</strong> Naurangia Chauraha, Uttar Pradesh, India<br />
      <strong>Effective Date:</strong> December 24, 2026<br />
      <strong>Website:</strong> <a href="https://naurangia-bazaar.cloud.run">https://naurangia-bazaar.cloud.run</a>
    </p>

    <p>
      NAURANGIA BAZAAR ("we", "our", or "the Platform") operates a hyperlocal product discovery and price comparison catalog for participating shops in Naurangia Chauraha, Uttar Pradesh. Version 1 is strictly a product catalog and price inquiry platform — we do not process online payments, card/UPI transactions, orders, or deliveries.
    </p>

    <h2>1. Information We Collect</h2>
    <ul>
      <li><strong>Public Browsing (No Login Required):</strong> Customers can browse participating shops, products, listed prices, stock availability, and shop contact details without signing in or creating an account.</li>
      <li><strong>Customer Account &amp; Saved Basket (Optional):</strong> If you choose to register or sign in (via Email/Password or Google Sign-In) to save or mark products in <em>My Basket</em>, we collect and store your display name, email address, optional phone number, and your private saved basket checklist items.</li>
      <li><strong>Shopkeeper (Seller) Profiles &amp; Catalog Listings:</strong> Authorized shopkeepers assigned by the Market Admin provide business details including shop name, shopkeeper name, business phone and WhatsApp number, shop address, landmark, opening hours, and product details.</li>
      <li><strong>Photos Selected by Sellers or Admin:</strong> Authorized sellers and admins may upload a shop logo photo, shop poster banner, or product photo using the device camera or photo gallery. Selected photos are compressed on-device and stored with the public catalog listing. We never access photos or camera streams in the background.</li>
    </ul>

    <h2>2. Device Permissions &amp; External Actions</h2>
    <ul>
      <li><strong>Internet Access:</strong> Used to fetch live shop and product catalog listings from Google Cloud Firestore and authenticate user sessions.</li>
      <li><strong>Phone Dialer &amp; WhatsApp Launch:</strong> When you tap <em>Call</em> or <em>WhatsApp</em> on a shop or product page, the app opens your device's Phone dialer (<code>tel:</code>) or WhatsApp with the shopkeeper's public business contact number. We do not access call logs, contacts, or WhatsApp message history.</li>
      <li><strong>No Background Location, Ads, or Payment Collection:</strong> We do not track device GPS location, display third-party ad networks, or collect financial/payment details.</li>
    </ul>

    <h2>3. How We Use Information</h2>
    <ul>
      <li>To display accurate, up-to-date local shop and product listings to shoppers in Naurangia Chauraha.</li>
      <li>To sync your personal <em>My Basket</em> shopping checklist across sessions when signed in.</li>
      <li>To authenticate shopkeepers and administrators, enforce role-based access controls, and maintain marketplace integrity logs.</li>
      <li>To provide customer or shopkeeper technical support when contacted.</li>
    </ul>

    <h2>4. Data Sharing &amp; Third-Party Services</h2>
    <p>
      We do not sell, rent, or trade personal data to advertisers or third parties. The Platform runs on Google Firebase Authentication, Google Cloud Firestore, and Google Cloud Run solely for authentication, database storage, and hosting. Public shop profiles and active product listings are visible to marketplace visitors; private customer basket checklists (<code>users/{uid}/basket</code>) are readable and writable only by the signed-in account owner.
    </p>

    <h2>5. Data Security, Retention &amp; Account Deletion</h2>
    <p>
      All data in transit is encrypted via HTTPS/TLS. Passwords are handled exclusively by Firebase Authentication and are never stored in plaintext in Firestore. You can remove items or clear your Saved Basket directly inside the app anytime. To request deletion or correction of your account or shop profile data, contact us at <a href="mailto:viveksingh02026@gmail.com">viveksingh02026@gmail.com</a>.
    </p>

    <h2>6. Children's Privacy</h2>
    <p>
      NAURANGIA BAZAAR is a general-audience local marketplace catalog and is not directed to children under the age of 13. We do not knowingly collect personal information from children.
    </p>

    <h2>7. Changes &amp; Contact</h2>
    <p>
      Updates to this Privacy Policy will be posted on this page with a revised effective date. For any privacy questions, account requests, or support inquiries, please contact:
      <br />
      <strong>Operator:</strong> Naurangia Bazaar Marketplace Support<br />
      <strong>Email:</strong> <a href="mailto:viveksingh02026@gmail.com">viveksingh02026@gmail.com</a>
    </p>

    <section class="hi-box" lang="hi">
      <h2>गोपनीयता नीति का संक्षिप्त विवरण (हिन्दी)</h2>
      <p>
        <strong>नौरंगिया बाज़ार</strong> नौरंगिया चौराहा की स्थानीय दुकानों और सामान के दाम देखने का एक डिजिटल कैटलॉग है। इसमें कोई ऑनलाइन पेमेंट, कार्ड/UPI लेनदेन या ऑर्डर डिलीवरी नहीं होती।
      </p>
      <ul>
        <li>ग्राहक बिना लॉगिन किए सभी स्वीकृत दुकानें और ताज़ा दाम देख सकते हैं।</li>
        <li><em>मेरी टोकरी (My Basket)</em> में सामान सेव और मार्क करने के लिए यदि आप खाता बनाते हैं, तो केवल आपका नाम, ईमेल, वैकल्पिक फ़ोन नंबर और आपकी निजी टोकरी सूची सुरक्षित रखी जाती है।</li>
        <li>कॉल या व्हाट्सऐप बटन दबाने पर केवल दुकानदार से संपर्क करने के लिए फ़ोन डायलर या व्हाट्सऐप खुलता है। हम आपका लोकेशन ट्रैक नहीं करते और न ही आपका डेटा किसी तीसरे पक्ष को बेचते हैं।</li>
        <li>खाता हटाने या सहायता के लिए ईमेल करें: <strong>viveksingh02026@gmail.com</strong></li>
      </ul>
    </section>

    <div class="nav-links">
      <a class="primary" href="/">Open Naurangia Bazaar</a>
      <a href="/download">Download Android App (.apk)</a>
    </div>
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
  if (
    relPath === '/privacy-policy' ||
    relPath === '/privacy' ||
    relPath === '/privacy-policy.html'
  ) {
    res.writeHead(200, {
      'Content-Type': 'text/html; charset=utf-8',
      'Cache-Control': 'no-cache, no-store, must-revalidate',
      'X-Content-Type-Options': 'nosniff',
    });
    res.end(renderPrivacyPolicyHtml());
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
