// Stable download endpoint for سكون.
//
// The page never changes and neither does this URL: /dl always redirects to the
// newest published arm64 build, and /meta describes that build. Nothing has to
// be deployed when a release goes out; the redirect follows the release list on
// its own.
//
// The cached copy is held for a minute, not ten. Ten minutes meant a page that
// still offered the previous build after a release went out, and a reader who
// tapped it installed the old version. A minute is short enough that a release
// is live everywhere before anyone can reach the page, and long enough that
// GitHub is asked once a minute per data centre rather than once per tap.
//
// The cache key carries a generation number. Bumping it is how a change to this
// code takes effect at once: entries under the old key are simply never read
// again, which a purge cannot do for the Workers cache API.

const REPO = 'ahmedghonim0007/quran-rooms-app';
const ASSET = /^quran-rooms-[0-9][A-Za-z0-9._-]*-arm64-small\.apk$/;
const CACHE_SECONDS = 60;
const CACHE_GEN = 2;

// Used only when GitHub cannot be reached: the last build verified by hand.
const FALLBACK = {
  version: '1.0.106',
  size: 43163305,
  sha256: 'dcae3f0f0ab3bfe49ac1c77dc652f8a23a70c0e30f1ceb4ff72e8f186ae8c7ee',
  url: 'https://github.com/ahmedghonim0007/quran-rooms-app/releases/download/v1.0.106/quran-rooms-1.0.106-arm64-small.apk',
  published: '2026-12-08T22:46:32Z',
};

async function resolve(fresh) {
  // GitHub's answer is itself cached at the edge. Without a buster on the
  // outbound call a fresh release can sit invisible for minutes even when the
  // caller asked for a fresh answer, so a fresh request carries a timestamp,
  // and the ordinary one is held for a minute rather than five.
  const bust = fresh ? `&t=${Date.now()}` : '';
  const res = await fetch(
    `https://api.github.com/repos/${REPO}/releases?per_page=30${bust}`,
    {
      headers: {
        'user-agent': 'quran-rooms-download',
        accept: 'application/vnd.github+json',
      },
      cf: { cacheTtl: fresh ? 0 : 60, cacheEverything: true },
    },
  );
  if (!res.ok) throw new Error('github ' + res.status);
  const list = await res.json();
  let best = null;
  for (const rel of list) {
    if (rel.draft) continue;
    for (const a of rel.assets || []) {
      if (!ASSET.test(a.name)) continue;
      const at = rel.published_at || rel.created_at;
      if (!best || new Date(at) > new Date(best.published)) {
        best = {
          version: String(rel.tag_name || '').replace(/^v/, ''),
          size: a.size,
          sha256: String(a.digest || '').replace(/^sha256:/, ''),
          url: a.browser_download_url,
          published: at,
        };
      }
    }
  }
  if (!best) throw new Error('no app asset found');
  return best;
}

async function current(fresh) {
  const cache = caches.default;
  const key = new Request(`https://quran-rooms-dl.internal/meta-${CACHE_GEN}`);
  if (!fresh) {
    const hit = await cache.match(key);
    if (hit) return hit.json();
  }
  let meta = null;
  try {
    meta = await resolve(fresh);
  } catch (e) {
    // Not cached: the next tap should try GitHub again.
    return FALLBACK;
  }
  const resp = new Response(JSON.stringify(meta), {
    headers: {
      'content-type': 'application/json; charset=utf-8',
      'cache-control': 'public, max-age=' + CACHE_SECONDS,
    },
  });
  await cache.put(key, resp.clone());
  return meta;
}

export default {
  async fetch(request) {
    const url = new URL(request.url);
    const fresh = url.searchParams.get('fresh') === '1';
    const cors = { 'access-control-allow-origin': '*', 'cache-control': 'no-store' };
    if (url.pathname === '/dl' || url.pathname === '/dl/') {
      const meta = await current(fresh);
      return new Response(null, { status: 302, headers: { ...cors, location: meta.url } });
    }
    if (url.pathname === '/meta') {
      const meta = await current(fresh);
      return new Response(JSON.stringify(meta), {
        headers: { ...cors, 'content-type': 'application/json; charset=utf-8' },
      });
    }
    return new Response('ok', { headers: cors });
  },
};
