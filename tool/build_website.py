#!/usr/bin/env python3
"""Prepares website/ for publishing: checks it, then writes a copy with full addresses.

    python3 tool/build_website.py OUT_FOLDER https://example.com/keeplight
"""
import re
import shutil
import sys
from pathlib import Path

source = Path(__file__).resolve().parent.parent / "website"
out, base = Path(sys.argv[1]), sys.argv[2].rstrip("/")

if out.exists():
    sys.exit(f"{out} already exists")
shutil.copytree(source, out, ignore=shutil.ignore_patterns("README.md", ".*"))

# Every local file and every #place that a page points to must exist.
pages = {p.name: p.read_text() for p in out.glob("*.html")}
ids = {name: set(re.findall(r'\sid="([^"]+)"', html)) for name, html in pages.items()}
problems = []
for name, html in pages.items():
    plain = re.sub(r"<script>.*?</script>", "", html, flags=re.S)
    links = re.findall(r'\s(?:src|href)="([^"]+)"', plain)
    links += re.findall(r'property="og:image" content="([^"]+)"', plain)
    for link in links:
        if re.match(r"(https?:|mailto:)", link):
            continue
        path, _, place = link.partition("#")
        page = name if not path else "index.html" if path == "./" else path
        if not (out / page).is_file():
            problems.append(f"{name}: {link} does not exist")
        elif place and place not in ids.get(page, ()):
            problems.append(f"{name}: nothing is called #{place} in {page}")
for link in re.findall(r"url\(([^)]+)\)", (out / "styles.css").read_text()):
    if not (out / link).is_file():
        problems.append(f"styles.css: {link} does not exist")
if problems:
    sys.exit("\n".join(problems))

# Social networks and search engines need full addresses.
for name, html in pages.items():
    html = html.replace('content="assets/og.jpg"', f'content="{base}/assets/og.jpg"')
    if name != "404.html":
        url = f"{base}/" if name == "index.html" else f"{base}/{name}"
        html = html.replace("</head>", f'  <link rel="canonical" href="{url}">\n  <meta property="og:url" content="{url}">\n</head>', 1)
    (out / name).write_text(html)
(out / "sitemap.xml").write_text(
    '<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">'
    + "".join(f"<url><loc>{base}/{p}</loc></url>" for p in ("", "privacy.html"))
    + "</urlset>\n"
)
print(f"{len(pages)} pages ready for {base}/")
