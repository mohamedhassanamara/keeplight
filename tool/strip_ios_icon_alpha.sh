#!/bin/sh
# The App Store rejects app icons that carry an alpha channel.
# Round-trip each iOS icon through JPEG (no alpha) and back to PNG using macOS sips.
set -e
dir="$(dirname "$0")/../ios/Runner/Assets.xcassets/AppIcon.appiconset"
tmp="$(mktemp -d)"
for f in "$dir"/*.png; do
  sips -s format jpeg -s formatOptions 100 "$f" --out "$tmp/i.jpg" >/dev/null
  sips -s format png "$tmp/i.jpg" --out "$f" >/dev/null
done
rm -rf "$tmp"
echo "Stripped alpha from $(ls "$dir"/*.png | wc -l | tr -d ' ') iOS icons."
