# The premium theme market's catalogue

The catalogue is **one object in the `collider-themes` R2 bucket**. It is not in any build.

```
app  ->  GET /api/themes on this origin
     ->  this build's link (web/functions/api/themes.js, or the /api/themes route in _worker.js)
     ->  https://pub-6263d41408f145baa5b058378744d787.r2.dev/catalog.json
     ->  the catalog.json object in the collider-themes R2 bucket
```

Each build holds the **link**, not the list. The bytes the link returns are the bucket's own.

## Why the link asks the bucket first

A Worker cannot reach a sibling Worker on the same account over `workers.dev` - the request
comes back 404. The bucket's own public address always answers, so it is the first door; the
catalogue worker (`collider-themes.ebridavid.workers.dev/catalog.json`) is the second.

## Publishing a new live wallpaper

1. Upload the video and its still into the bucket, under `tier-N/videos/<slug>.mp4` and
   `tier-N/images/<slug>.jpg`.
2. Rebuild the catalogue and put it back in the bucket:
   ```
   node mavis_build_theme_catalog.mjs
   wrangler r2 object put collider-themes/catalog.json --file mavis-theme-catalog.json --remote --content-type application/json
   ```
3. Nothing in any build changes. Every build's market picks the new entry up on its next read.

## What must never go in a build

- `build/web/api/themes` - a catalogue copy. Removed.
- `build/web/_headers` - the content-type shim that came with it. Removed.
- a catalogue constant inside `_worker.js` or `cf/worker.js` - removed.

## The price rule

Curated themes are written **free** (no `price`, no `productId`). The app shows
`Apply Theme` for a theme with no price and only a locked price badge for one with a price,
and the web build has no store to buy from - so a priced entry is a wallpaper nobody can set.
This is the project's own rule; see `build-catalog.py` in the background pipeline.
