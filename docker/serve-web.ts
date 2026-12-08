// Serves the built Vue app under /sensornest/ with SPA fallback to index.html.
const ROOT = '/app/web';
const BASE = '/sensornest/';
const port = Number(process.env.WEB_PORT || 7773);

Bun.serve({
  port,
  hostname: '0.0.0.0',
  async fetch(req) {
    const { pathname } = new URL(req.url);
    if (pathname === '/health') return new Response('ok');
    if (!pathname.startsWith(BASE)) return new Response('Not found', { status: 404 });

    const rel = decodeURIComponent(pathname.slice(BASE.length));
    if (!rel.includes('..') && rel !== '') {
      const file = Bun.file(`${ROOT}/${rel}`);
      if (await file.exists()) {
        const cache = rel.startsWith('assets/') ? 'public, max-age=31536000, immutable' : 'no-cache';
        return new Response(file, { headers: { 'Cache-Control': cache } });
      }
    }
    return new Response(Bun.file(`${ROOT}/index.html`), { headers: { 'Cache-Control': 'no-cache' } });
  },
});

console.log(`[sensornest] web on :${port}${BASE}`);
