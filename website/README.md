# Keeplight website

Static landing page for the Keeplight app. Plain HTML/CSS/JS: no build step, no dependencies,
and no third-party requests (no CDNs, web fonts or analytics), in keeping with the app's privacy promise.

```
website/
├── index.html        Landing page: nine scroll scenes, then the app, slips, body, privacy, questions
├── privacy.html      Privacy policy
├── 404.html          Not-found page (GitHub Pages serves it for missing paths)
├── styles.css        All styles
├── coast.js          The coast, weather, animals and Gale on a canvas, ported from lib/features/coast
├── main.js           Scroll scenes, breathing guide, journey path, small demos, menu
├── site.webmanifest  Web app manifest
├── robots.txt
└── assets/           Font, icons, app screens (app-*.webp, demo profile day30), share picture
```

`KEYS` in `main.js` holds one line per scene (hour, days, storm, lanterns...); the scroll position mixes them.
Motion can be paused on the page, and people who ask for reduced motion get still scenes.
Without JavaScript all text stays readable.

## Preview locally

From the repository root:

```sh
python3 -m http.server -d website 8000
```

Then open http://localhost:8000.

All URLs are relative, so the site works both at a domain root and under a
GitHub Pages project subpath (`https://<user>.github.io/<repo>/`).

## Deploy

`.github/workflows/deploy-website.yml` publishes to <https://mohamedhassanamara.github.io/keeplight/> on every
push to `main` that changes `website/`. It can also be started by hand from the **Actions** tab.

Before publishing, `tool/build_website.py` checks that every linked file and `#place` exists, and writes the full
address into the share picture, the canonical links and the sitemap. If you use your own domain, set it under
**Settings → Pages**; the next deployment picks it up.

## When the app is live

Search for `STORE LINKS` in `index.html` (two places) and turn the two "Coming soon" entries into links to the App Store and
Google Play.
