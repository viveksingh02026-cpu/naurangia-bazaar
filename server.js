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
      --primary: #6415BD;
      --primary-dark: #4D0F96;
      --bg: #F7F5FA;
      --card: #FFFFFF;
      --text: #171717;
      --muted: #777777;
      --border: #E5E0EE;
      --green: #69C943;
      --green-dark: #3C8C1E;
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
      box-shadow: 0 12px 30px rgba(100, 21, 189, 0.08);
      text-align: center;
    }
    .badge {
      display: inline-block;
      background: #F2EBFC;
      color: var(--primary);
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
      color: var(--primary);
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
      background: var(--primary);
      color: #FFFFFF;
    }
    .btn-secondary {
      background: #EEFCE8;
      color: var(--green-dark);
      border: 1px solid #BCE9AB;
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
      --primary: #6415BD;
      --primary-dark: #4D0F96;
      --bg: #F7F5FA;
      --card: #FFFFFF;
      --text: #171717;
      --muted: #777777;
      --border: #E5E0EE;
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
      box-shadow: 0 10px 28px rgba(100, 21, 189, 0.08);
    }
    .badge {
      display: inline-block;
      background: #F2EBFC;
      color: var(--primary);
      font-weight: 700;
      font-size: 12px;
      padding: 5px 11px;
      border-radius: 999px;
    }
    h1 {
      margin: 12px 0 4px;
      font-size: 28px;
      font-weight: 800;
      color: var(--primary);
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
      background: #F2EBFC;
      border: 1px solid #D8B4FE;
      border-radius: 12px;
      padding: 16px 18px;
      margin-top: 24px;
    }
    .hi-box h2 {
      margin-top: 0;
      border-bottom-color: #D8B4FE;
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
      <strong>Service Areas:</strong> Naurangia, Baluar, Panihawa, Goite, Kushinagar &amp; Nearby Areas, Uttar Pradesh, India<br />
      <strong>Effective Date:</strong> December 24, 2026<br />
      <strong>Website:</strong> <a href="https://naurangia-bazaar.cloud.run">https://naurangia-bazaar.cloud.run</a>
    </p>

    <p>
      NAURANGIA BAZAAR ("we", "our", or "the Platform") operates a hyperlocal e-commerce marketplace and price comparison platform connecting shoppers with verified local shops in Naurangia Chauraha and surrounding areas in Uttar Pradesh.
    </p>

    <h2>1. Information We Collect</h2>
    <ul>
      <li><strong>Public Catalog Browsing:</strong> Visitors can browse participating verified shops, approved products, prices, discounts, stock availability, local delivery areas, and shop contact details without signing in.</li>
      <li><strong>Customer Account, Cart &amp; Orders:</strong> When you sign in (using Mobile Number + Password, optional Mobile OTP, Email/Password, or Google Sign-In), we store your name, phone number or email, selected local delivery area, saved Cart checklist (<code>users/{uid}/basket</code>), orders, delivery address entered at checkout, reviews, and support tickets you submit.</li>
      <li><strong>Cash on Delivery &amp; Direct Seller UPI References:</strong> NAURANGIA BAZAAR does not collect credit/debit card numbers, bank passwords, or automated payment-gateway credentials. If you choose Cash on Delivery or pay a shop directly using their Seller UPI QR code, we store only the selected payment method, optional UPI transaction reference, and optional payment proof image you upload so the seller can verify your order.</li>
      <li><strong>Shopkeeper (Seller) Profiles &amp; Verification:</strong> Shopkeepers registering or assigned by the Market Admin provide owner name, shop name, phone/WhatsApp number, shop address, local area, shop category, optional UPI ID/QR, product listings, and verification document photos reviewed by Admin before shop approval.</li>
      <li><strong>User-Selected Photos:</strong> Sellers and customers only upload photos when actively choosing a shop photo, poster banner, product photo, verification document, or UPI proof image from the camera or gallery. We never access camera streams or photos in the background.</li>
    </ul>

    <h2>2. Device Permissions &amp; External Actions</h2>
    <ul>
      <li><strong>Internet Access:</strong> Used to load live catalog listings, sync cart and order updates via Google Cloud Firestore, and authenticate sessions.</li>
      <li><strong>Camera &amp; Photo Library (On Action Only):</strong> Used strictly when you tap to capture or pick an image for product listings, shop profiles, verification docs, or payment proof.</li>
      <li><strong>Phone Dialer &amp; WhatsApp Launch:</strong> Tapping <em>Call</em> or <em>WhatsApp</em> opens your phone dialer or WhatsApp to message the selected shopkeeper or support desk directly.</li>
      <li><strong>No Background GPS or Ad Trackers:</strong> We let you pick your village/local delivery area manually and do not track continuous background GPS location or embed third-party ad SDKs.</li>
    </ul>

    <h2>3. How We Use Information</h2>
    <ul>
      <li>To display approved local shops, fresh prices, discounts, and area-based availability.</li>
      <li>To process your Cart, create and track local shop orders, and notify sellers and customers of order status updates.</li>
      <li>To verify seller applications, review submitted products before public listing, maintain marketplace audit logs, and resolve Support Tickets.</li>
    </ul>

    <h2>4. Data Sharing &amp; Access Controls</h2>
    <p>
      We never sell, rent, or trade your personal information. Infrastructure is powered by Google Firebase Authentication, Google Cloud Firestore, and Google Cloud Run under strict role-based security rules: customers access only their own Cart, Orders, Reviews, Notifications, and Support Tickets; sellers access only their own Shop, Products, and Orders for their shop; and administrators moderate marketplace records.
    </p>

    <h2>5. Data Security, Retention &amp; Account Deletion</h2>
    <p>
      All network communication is encrypted via HTTPS/TLS. Passwords and OTP sessions are managed by Firebase Authentication and are never stored in plaintext in Firestore. You can delete your account anytime inside the app (<strong>Account → Delete Account</strong>) or request deletion at <a href="https://naurangia-bazaar.pages.dev/account-deletion">https://naurangia-bazaar.pages.dev/account-deletion</a> or via email at <a href="mailto:Naurangiabazaar@gmail.com">Naurangiabazaar@gmail.com</a>.
    </p>

    <h2>6. Children's Privacy</h2>
    <p>
      NAURANGIA BAZAAR is a general-audience local marketplace platform and is not directed to children under 13. We do not knowingly collect personal information from children.
    </p>

    <h2>7. Changes &amp; Contact</h2>
    <p>
      Updates to this Privacy Policy will appear on this page with an updated effective date. For privacy questions or marketplace support:
      <br />
      <strong>Operator:</strong> Naurangia Bazaar Marketplace Support<br />
      <strong>Email:</strong> <a href="mailto:Naurangiabazaar@gmail.com">Naurangiabazaar@gmail.com</a><br />
      <strong>WhatsApp:</strong> <a href="https://wa.me/917237042303">+91 7237042303</a>
    </p>

    <section class="hi-box" lang="hi">
      <h2>गोपनीयता नीति का संक्षिप्त विवरण (हिन्दी)</h2>
      <p>
        <strong>नौरंगिया बाज़ार</strong> नौरंगिया चौराहा, बलुअर, पनियहवा, गोइती, कुशीनगर और आसपास के क्षेत्रों की स्थानीय दुकानों से खरीदारी और दाम तुलना का एक सुरक्षित डिजिटल बाज़ार है।
      </p>
      <ul>
        <li>ग्राहक बिना लॉगिन किए स्वीकृत दुकानें और ताज़ा दाम देख सकते हैं।</li>
        <li>ऑर्डर करने और <em>Cart</em> उपयोग करने के लिए लॉगिन करने पर आपका नाम, मोबाइल/ईमेल, चुना हुआ क्षेत्र, डिलीवरी पता और ऑर्डर विवरण सुरक्षित रखा जाता है।</li>
        <li>ऑनलाइन कार्ड पासवर्ड नहीं लिए जाते — भुगतान केवल <strong>Cash on Delivery</strong> या दुकानदार के <strong>UPI QR</strong> (वैकल्पिक UTR/स्क्रीनशॉट के साथ) द्वारा होता है।</li>
        <li>दुकानदार पंजीकरण के समय दुकान की फोटो और सत्यापन दस्तावेज़ एडमिन जांच के लिए सुरक्षित रखे जाते हैं।</li>
        <li>हम आपका बैकग्राउंड GPS लोकेशन ट्रैक नहीं करते और न ही किसी को डेटा बेचते हैं। सहायता या खाता हटाने हेतु ईमेल करें: <strong>Naurangiabazaar@gmail.com</strong> (WhatsApp: <strong>+91 7237042303</strong>)</li>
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
