// The market's catalogue is not in this build. mavis (2026-12-10).
//
// The chain, one hop per line:
//   app  ->  GET /api/themes on this origin
//        ->  this function (a link; it holds no catalogue)
//        ->  the catalog.json object in the collider-themes R2 bucket
//
// The bucket is the catalogue. Publishing new wallpapers is an upload into the bucket,
// not a change to any build. The entries this returns are the bucket's, unchanged.
//
// Two doors to the same object. The bucket's own public address is asked first; the
// catalogue worker is the second door (a Worker cannot reach a sibling Worker on the same
// account over workers.dev - it gets a 404 - so the bucket address is the one that always works).
const CATALOGUE = "https://pub-6263d41408f145baa5b058378744d787.r2.dev/catalog.json";
const CATALOGUE_ALT = "https://collider-themes.ebridavid.workers.dev/catalog.json";

async function readCatalogue() {
  for (const url of [CATALOGUE, CATALOGUE_ALT]) {
    try {
      const r = await fetch(url, {
        headers: { accept: "application/json" },
        signal: AbortSignal.timeout(20000),
      });
      if (r.ok) return await r.text();
    } catch (_) {}
  }
  return null;
}

export async function onRequest() {
  const body = await readCatalogue();
  if (body === null) {
    return new Response(JSON.stringify({ error: "the catalogue in the bucket did not answer" }), {
      status: 502,
      headers: { "content-type": "application/json; charset=utf-8" },
    });
  }
  return new Response(body, {
    status: 200,
    headers: {
      "content-type": "application/json; charset=utf-8",
      "cache-control": "public, max-age=60",
    },
  });
}
