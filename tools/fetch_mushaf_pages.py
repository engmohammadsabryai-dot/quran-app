"""Fetch the 604 Madani mushaf pages and store them as compressed WebP.

The artwork is the KFGQPC V4 Madina print, mirrored on a public CDN. It is
downloaded at build time rather than committed, because the PNG source is
about 120 MB. Each page is cropped to its printed area and re-encoded, so the
whole set fits in roughly 70 MB inside the APK.
"""

import io
import os
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor

from PIL import Image, ImageChops

BASE = (
    'https://raw.githubusercontent.com/'
    'SakinaDevGroup/mushaf-madani-cdn/main/light/p%d.png'
)
OUT = os.environ.get('MUSHAF_PAGES_OUT', 'assets/mushaf_pages')
PAGES = 604
MAX_WIDTH = 900
QUALITY = 68
WORKERS = 8


def fetch(page: int) -> int:
    dest = os.path.join(OUT, '%03d.webp' % page)
    if os.path.exists(dest) and os.path.getsize(dest) > 20000:
        return os.path.getsize(dest)
    with urllib.request.urlopen(BASE % page, timeout=120) as response:
        raw = response.read()
    image = Image.open(io.BytesIO(raw)).convert('RGB')

    mask = image.convert('L').point(lambda p: 255 if p > 250 else 0)
    box = ImageChops.invert(mask).getbbox()
    if box:
        pad = 4
        box = (
            max(0, box[0] - pad),
            max(0, box[1] - pad),
            min(image.width, box[2] + pad),
            min(image.height, box[3] + pad),
        )
        image = image.crop(box)

    if image.width > MAX_WIDTH:
        height = round(image.height * MAX_WIDTH / image.width)
        image = image.resize((MAX_WIDTH, height), Image.LANCZOS)

    image.save(dest, 'WEBP', quality=QUALITY, method=6)
    return os.path.getsize(dest)


def main() -> int:
    os.makedirs(OUT, exist_ok=True)
    failures = []
    total = 0
    with ThreadPoolExecutor(max_workers=WORKERS) as pool:
        futures = {pool.submit(fetch, page): page for page in range(1, PAGES + 1)}
        for future, page in futures.items():
            try:
                total += future.result()
            except Exception as error:  # noqa: BLE001 - report and fail the build
                failures.append((page, error))
    print('pages=%d bytes=%d (%.1f MB)' % (PAGES, total, total / 1048576))
    if failures:
        for page, error in failures[:10]:
            print('failed page', page, error)
        return 1
    return 0


if __name__ == '__main__':
    sys.exit(main())
