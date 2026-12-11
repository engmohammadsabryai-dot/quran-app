"""Fetch the 604 Madani mushaf pages from the King Fahd Complex official edition.

Source: https://qurancomplex.gov.sa/files/downloads/1441-mushaf-hafs-ai.zip
        604 vector pages (Illustrator/PDF), 424 MB, published by King Fahd
        Glorious Quran Printing Complex for use in computer applications,
        educational programs and websites.

Each page is rendered at 200 dpi with pdftoppm (poppler-utils), cropped to the
printed area, scaled to 900 px wide and re-encoded to WebP. The artwork is
downloaded at build time rather than committed, because the source archive is
about 424 MB.

Usage: python3 tools/fetch_mushaf_pages.py
Env:   MUSHAF_PAGES_OUT   output directory (default assets/mushaf_pages)
"""

import os
import subprocess
import sys
import tempfile
import urllib.request
import zipfile
from concurrent.futures import ThreadPoolExecutor

from PIL import Image, ImageChops

URL = (
    'https://qurancomplex.gov.sa/files/downloads/'
    '1441-mushaf-hafs-ai.zip'
)
ARCHIVE = os.environ.get('MUSHAF_ARCHIVE', '/tmp/1441-mushaf-hafs-ai.zip')
OUT = os.environ.get('MUSHAF_PAGES_OUT', 'assets/mushaf_pages')
PAGES = 604
DPI = 200
MAX_WIDTH = 900
QUALITY = 68
WORKERS = 4
MIN_BYTES = 20000


def download() -> None:
    if os.path.exists(ARCHIVE) and os.path.getsize(ARCHIVE) > 400_000_000:
        print('archive already present:', ARCHIVE)
        return
    print('downloading', URL)
    with urllib.request.urlopen(URL, timeout=600) as response, open(
        ARCHIVE, 'wb'
    ) as handle:
        while True:
            chunk = response.read(1 << 20)
            if not chunk:
                break
            handle.write(chunk)
    print('saved', ARCHIVE, os.path.getsize(ARCHIVE), 'bytes')


def page_names(archive: zipfile.ZipFile) -> dict:
    return {
        name.rsplit('/', 1)[-1][:3]: name
        for name in archive.namelist()
        if name.endswith('.ai')
    }


def render(page: int, archive: zipfile.ZipFile, names: dict) -> int:
    number = '%03d' % page
    dest = os.path.join(OUT, number + '.webp')
    if os.path.exists(dest) and os.path.getsize(dest) > MIN_BYTES:
        return 0
    name = names.get(number)
    if name is None:
        print('missing page in archive:', number, file=sys.stderr)
        return -1
    work = tempfile.mkdtemp()
    try:
        source = os.path.join(work, os.path.basename(name))
        with open(source, 'wb') as handle:
            handle.write(archive.read(name))
        prefix = os.path.join(work, 'page')
        subprocess.run(
            ['pdftoppm', '-png', '-r', str(DPI), '-f', '1', '-l', '1',
             source, prefix],
            check=True,
            capture_output=True,
        )
        image = Image.open(prefix + '-1.png').convert('RGB')
        mask = image.convert('L').point(lambda value: 255 if value > 250 else 0)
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
        width = MAX_WIDTH
        height = round(image.height * width / image.width)
        image.resize((width, height), Image.LANCZOS).save(
            dest, 'WEBP', quality=QUALITY, method=4
        )
        return 1
    finally:
        for root, _dirs, files in os.walk(work, topdown=False):
            for entry in files:
                os.remove(os.path.join(root, entry))
            os.rmdir(root)


def main() -> int:
    os.makedirs(OUT, exist_ok=True)
    download()
    with zipfile.ZipFile(ARCHIVE) as archive:
        names = page_names(archive)
        if len(names) < PAGES:
            print('archive holds %d pages, expected %d' % (len(names), PAGES))
            return 1
        with ThreadPoolExecutor(max_workers=WORKERS) as pool:
            results = list(pool.map(lambda p: render(p, archive, names),
                                    range(1, PAGES + 1)))
    made = sum(1 for value in results if value == 1)
    skipped = sum(1 for value in results if value == 0)
    failed = [index + 1 for index, value in enumerate(results) if value < 0]
    print('rendered %d, already present %d, failed %s' % (made, skipped, failed))
    return 0 if not failed else 1


if __name__ == '__main__':
    raise SystemExit(main())
