# Intercept website

Static landing page for the Intercept app. Plain HTML/CSS/JS: no build step, no dependencies,
and no third-party requests (no CDNs, web fonts or analytics), in keeping with the app's privacy promise.

```
website/
├── index.html        Landing page
├── privacy.html      Privacy policy
├── 404.html          Not-found page (GitHub Pages serves it for missing paths)
├── styles.css        All styles
├── main.js           Nav menu, scroll reveal, live demo timer, breathing label
├── site.webmanifest  Web app manifest
├── robots.txt
└── assets/           App icons (favicon, apple-touch-icon, 192/512 PNGs)
```

## Preview locally

From the repository root:

```sh
python3 -m http.server -d website 8000
```

Then open http://localhost:8000.

All URLs are relative, so the site works both at a domain root and under a
GitHub Pages project subpath (`https://<user>.github.io/<repo>/`).

## Deploy

`.github/workflows/deploy-website.yml` publishes the `website/` folder to GitHub Pages on every
push to `main` that touches `website/**` (or the workflow itself). You can also run it manually
from the **Actions** tab ("Deploy website" → **Run workflow**).

One-time setup in the GitHub repository:
**Settings → Pages → Build and deployment → Source: GitHub Actions**.

## When the app is live

Search for `STORE LINKS` in `index.html`. Replace each `href="#download"` on the store buttons with the
real App Store / Google Play URLs, remove `aria-disabled="true"`, and change the "Coming soon" label.
