const SUPABASE_URL =
  process.env.SUPABASE_URL || "https://embicteneumubwlqqfik.supabase.co";
const SUPABASE_KEY =
  process.env.SUPABASE_PUBLISHABLE_KEY ||
  process.env.SUPABASE_ANON_KEY ||
  "sb_publishable_Vt7KtNGznwvPrDRr5VEn0Q_r-Z6sas1";

function escHtml(raw) {
  return String(raw ?? "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
    .replace(/'/g, "&#39;");
}

async function headExists(url) {
  const ctrl = new AbortController();
  const timer = setTimeout(() => ctrl.abort(), 2200);
  try {
    const res = await fetch(url, { method: "HEAD", signal: ctrl.signal });
    if (!res.ok) return null;
    const etag = (res.headers.get("etag") || "").replace(/"/g, "");
    const lastMod = res.headers.get("last-modified") || "";
    const ver = etag || (lastMod ? String(Date.parse(lastMod) || 1) : "1");
    return `${url}?v=${encodeURIComponent(ver)}`;
  } catch (_) {
    return null;
  } finally {
    clearTimeout(timer);
  }
}

exports.handler = async function (event) {
  const qs = event.queryStringParameters || {};
  const pathTail = (event.path || "")
    .replace(/^\/\.netlify\/functions\/quiz-share\/?/i, "")
    .replace(/^\/q\/?/i, "")
    .split("/")
    .filter(Boolean)
    .pop();

  const rawSlug = (qs.event || pathTail || "").trim().toLowerCase();
  const slug = rawSlug.replace(/[^a-z0-9-_]/g, "");

  let eventTitle = "Vészhelyzeti kvíz";
  let fullTitle = "Vészhelyzeti kvíz – Tedd próbára a tudásod!";
  let questionCount = 10;
  let ogImageUrl = "https://hun01usar.hu/quiz-social-card.jpg";
  let ogWidth = "1200";
  let ogHeight = "630";
  let ogType = "image/jpeg";
  let canonicalShareUrl = slug
    ? `https://hun01usar.hu/q/${encodeURIComponent(slug)}`
    : "https://hun01usar.hu/quiz";
  let targetAppUrl = slug
    ? `https://hun01usar.hu/planning/?mode=quiz&event=${encodeURIComponent(slug)}`
    : "https://hun01usar.hu/planning/?mode=quiz";

  if (slug) {
    try {
      const apiUrl = `${SUPABASE_URL}/rest/v1/quiz_events?slug=eq.${encodeURIComponent(
        slug
      )}&select=slug,title,question_count&limit=1`;
      const resp = await fetch(apiUrl, {
        headers: {
          apikey: SUPABASE_KEY,
          Authorization: `Bearer ${SUPABASE_KEY}`,
          Accept: "application/json",
        },
      });
      if (resp.ok) {
        const rows = await resp.json();
        if (Array.isArray(rows) && rows.length > 0) {
          const ev = rows[0];
          eventTitle = String(ev.title || eventTitle).trim();
          fullTitle = `${eventTitle} – Vészhelyzeti kvíz`;
          questionCount = Number(ev.question_count) || 10;
        }
      }
    } catch (_) {}

    // 1) Prefer custom 1200x630 zero-crop Facebook card in Supabase Storage (`<slug>-fb.png`)
    const fbStorageUrl = `${SUPABASE_URL}/storage/v1/object/public/quiz-posters/${encodeURIComponent(
      slug
    )}-fb.png`;
    const fbFound = await headExists(fbStorageUrl);
    if (fbFound) {
      ogImageUrl = fbFound;
      ogWidth = "1200";
      ogHeight = "630";
      ogType = "image/png";
    } else if (slug === "barcsi-adventi-vasar-2026") {
      ogImageUrl =
        "https://hun01usar.hu/posters-barcsi-adventi-vasar-2026-fb.png";
      ogWidth = "1200";
      ogHeight = "630";
      ogType = "image/png";
    } else {
      // 2) Fallback to uploaded portrait poster (`<slug>.png`) if present
      const portraitUrl = `${SUPABASE_URL}/storage/v1/object/public/quiz-posters/${encodeURIComponent(
        slug
      )}.png`;
      const portraitFound = await headExists(portraitUrl);
      if (portraitFound) {
        ogImageUrl = portraitFound;
        ogWidth = "1120";
        ogHeight = "1500";
        ogType = "image/png";
      }
    }
  }

  const description = `${questionCount} gyors kérdés • Azonnali magyarázat • Regisztráció nélkül! Kattints a poszterre a kvíz indításához!`;

  const html = `<!doctype html>
<html lang="hu">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width,initial-scale=1">
  <meta name="theme-color" content="#0B132B">
  <title>${escHtml(fullTitle)}</title>
  <meta name="description" content="${escHtml(description)}">
  <link rel="canonical" href="${escHtml(canonicalShareUrl)}">

  <!-- Facebook / Messenger / Viber / WhatsApp Clickable Poster Card -->
  <meta property="og:type" content="website">
  <meta property="og:site_name" content="HUNOR Vészhelyzeti Kvíz">
  <meta property="og:url" content="${escHtml(canonicalShareUrl)}">
  <meta property="og:title" content="🔥 ${escHtml(eventTitle)} – Kattints és töltsd ki a kvízt!">
  <meta property="og:description" content="👉 ${escHtml(description)}">
  <meta property="og:image" content="${escHtml(ogImageUrl)}">
  <meta property="og:image:secure_url" content="${escHtml(ogImageUrl)}">
  <meta property="og:image:type" content="${ogType}">
  <meta property="og:image:width" content="${ogWidth}">
  <meta property="og:image:height" content="${ogHeight}">
  <meta property="og:image:alt" content="${escHtml(fullTitle)}">
  <meta property="og:locale" content="hu_HU">

  <!-- Twitter / X Large Card -->
  <meta name="twitter:card" content="summary_large_image">
  <meta name="twitter:title" content="🔥 ${escHtml(eventTitle)} – Vészhelyzeti kvíz">
  <meta name="twitter:description" content="👉 ${escHtml(description)}">
  <meta name="twitter:image" content="${escHtml(ogImageUrl)}">

  <script>
    window.location.replace(${JSON.stringify(targetAppUrl)});
  </script>
  <noscript>
    <meta http-equiv="refresh" content="0;url=${escHtml(targetAppUrl)}">
  </noscript>
  <style>
    body {
      margin: 0;
      min-height: 100vh;
      display: grid;
      place-items: center;
      background: #0B132B;
      color: #ffffff;
      font-family: system-ui, -apple-system, sans-serif;
      text-align: center;
      padding: 24px;
    }
    a {
      display: inline-block;
      margin-top: 14px;
      padding: 13px 26px;
      border-radius: 999px;
      background: #EA580C;
      color: #ffffff;
      font-weight: 800;
      text-decoration: none;
    }
  </style>
</head>
<body>
  <div>
    <h1>${escHtml(fullTitle)}</h1>
    <p>A kvíz betöltése folyamatban…</p>
    <a href="${escHtml(targetAppUrl)}">KVÍZ INDÍTÁSA →</a>
  </div>
</body>
</html>`;

  return {
    statusCode: 200,
    headers: {
      "Content-Type": "text/html; charset=utf-8",
      "Cache-Control": "public, max-age=30, must-revalidate",
    },
    body: html,
  };
};
