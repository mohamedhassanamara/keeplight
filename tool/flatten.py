# Removes the alpha channel of the full iOS icon by way of a JPEG, which has none.
import subprocess, os
d = 'ios/Runner/Assets.xcassets/AppIcon.appiconset/'
for f in ['icon.png', 'icon-tinted.png']:
    subprocess.run(['sips', '-s', 'format', 'jpeg', '-s', 'formatOptions', '100', d + f, '--out', d + 'x.jpg'], check=True, capture_output=True)
    subprocess.run(['sips', '-s', 'format', 'png', d + 'x.jpg', '--out', d + f], check=True, capture_output=True)
os.remove(d + 'x.jpg')
