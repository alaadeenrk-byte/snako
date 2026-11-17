export interface PublicSharePageData {
  title: string;
  description: string;
  imageUrl: string;
  canonicalUrl: string;
  appUrl: string;
  content: string;
}

export function escapeHtml(value: string): string {
  return value.replace(/[&<>"']/g, (character) => {
    switch (character) {
      case '&':
        return '&amp;';
      case '<':
        return '&lt;';
      case '>':
        return '&gt;';
      case '"':
        return '&quot;';
      case '\'':
        return '&#39;';
      default:
        return character;
    }
  });
}

export function renderPublicSharePage(data: PublicSharePageData): string {
  const title = escapeHtml(data.title);
  const description = escapeHtml(data.description);
  const imageUrl = escapeHtml(data.imageUrl);
  const canonicalUrl = escapeHtml(data.canonicalUrl);
  const appUrl = escapeHtml(data.appUrl);

  return `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>${title} | Snako</title>
<meta name="description" content="${description}">
<link rel="canonical" href="${canonicalUrl}">
<meta property="og:type" content="website">
<meta property="og:site_name" content="Snako">
<meta property="og:title" content="${title} | Snako">
<meta property="og:description" content="${description}">
<meta property="og:url" content="${canonicalUrl}">
<meta property="og:image" content="${imageUrl}">
<meta name="twitter:card" content="summary_large_image">
<meta name="twitter:title" content="${title} | Snako">
<meta name="twitter:description" content="${description}">
<meta name="twitter:image" content="${imageUrl}">
<meta name="theme-color" content="#D9341C">
<style>
*{box-sizing:border-box}body{margin:0;background:#f8f6f1;color:#291c18;font:16px/1.5 system-ui,sans-serif}
header,main{max-width:760px;margin:auto;padding:20px}header{font-weight:800;color:#d9341c}
main{padding-top:8px}.hero{width:100%;height:min(58vw,360px);object-fit:cover;border-radius:20px;background:#eee}
h1{font-size:clamp(1.7rem,5vw,2.4rem);line-height:1.15;margin:20px 0 8px}p{color:#5d514c}
.button{display:inline-block;margin:12px 0 24px;padding:13px 20px;border-radius:12px;background:#d9341c;color:white;text-decoration:none;font-weight:700}
.card{display:flex;align-items:center;gap:14px;padding:12px;margin:10px 0;background:white;border-radius:14px;color:inherit;text-decoration:none}
.card img{width:74px;height:74px;object-fit:cover;border-radius:10px;background:#eee}.muted{color:#736762;font-size:.92rem}
</style>
</head>
<body>
<header>snako</header>
<main>
${data.content}
<a class="button" href="${appUrl}">Open in Snako</a>
</main>
</body>
</html>`;
}
