from concurrent.futures import ProcessPoolExecutor
from pathlib import Path
from collections import defaultdict
from fontTools.pens.boundsPen import BoundsPen
from fontTools.svgLib.path import parse_path
import argparse
from functools import partial
import hashlib
import json
import re
import shutil
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
DEST = ROOT / 'assets/mushaf'


def process(source_dir, page):
    source = source_dir / 'SVG V1.01' / f'{page:03}.svg'
    data = source.read_bytes()
    root = ET.fromstring(data)
    viewport = [float(v) for v in root.attrib['viewBox'].split()]
    geometry_file = DEST / f'{page:03}.json'
    rects = {}
    words = []
    for node in root.iter():
        attr = node.attrib
        if 'data-surah' not in attr or 'data-aya' not in attr:
            continue
        surah, ayah = int(attr['data-surah']), int(attr['data-aya'])
        if surah < 1 or ayah < 1:
            continue
        line = int(attr['data-line-number'])
        if 'data-hafs' in attr and 'data-word-index-in-ayah' in attr:
            imlaey = attr.get('data-imlaey', '')
            words.append((surah, ayah, int(attr['data-word-index-in-ayah']), attr['data-hafs'], attr.get('data-type') == 'text', imlaey))
        pen = BoundsPen(None)
        for child in node.iter():
            if child.tag.endswith('path') and child.attrib.get('d'):
                parse_path(child.attrib['d'], pen)
        if pen.bounds is None:
            continue
        x1, y1, x2, y2 = pen.bounds
        key = (surah, ayah, line)
        if key in rects:
            a, b, c, d = rects[key]
            rects[key] = (min(a, x1), min(b, y1), max(c, x2), max(d, y2))
        else:
            rects[key] = (x1, y1, x2, y2)
    geometry = {'viewBox': viewport, 'rects': [[*key, *[round(v, 2) for v in bounds]] for key, bounds in rects.items()]}
    geometry_file.write_text(json.dumps(geometry, separators=(',', ':')), encoding='utf-8')
    shutil.copyfile(source, DEST / f'{page:03}.svg')
    return page, words, hashlib.sha256(data).hexdigest(), len(json.loads(geometry_file.read_text())['rects'])


def main():
    parser = argparse.ArgumentParser(description="Import the pinned Mushaf Database SVG dataset")
    parser.add_argument("source", type=Path, help="Local checkout of the upstream repository")
    args = parser.parse_args()
    source = args.source.resolve(strict=True)
    DEST.mkdir(parents=True, exist_ok=True)
    verses = defaultdict(dict)
    hashes = {}
    rect_count = 0
    with ProcessPoolExecutor(max_workers=4) as pool:
        for page, words, digest, count in pool.map(partial(process, source), range(1, 605)):
            for surah, ayah, index, text, is_text, imlaey in words:
                old = verses[(surah, ayah)].get(index)
                assert old is None or old == (text, is_text, imlaey), (page, surah, ayah, index)
                verses[(surah, ayah)][index] = (text, is_text, imlaey)
            hashes[f'{page:03}.svg'] = digest
            rect_count += count
            if page % 60 == 0:
                print(f'Processed {page}/604 pages', flush=True)
    assert len(verses) == 6236, len(verses)
    rows = []
    for (surah, ayah), words in sorted(verses.items()):
        assert sorted(words) == list(range(1, len(words) + 1)), (surah, ayah, sorted(words))
        uthmanic = ' '.join(words[i][0] for i in sorted(words) if words[i][1])
        imlaey = ' '.join(words[i][2] for i in sorted(words) if words[i][1] and words[i][2])
        imlaey_clean = re.sub(r'[\u06D6-\u06ED]', '', imlaey)
        imlaey_clean = re.sub(r'\s+', ' ', imlaey_clean).strip()
        rows.append({
            'chapter': surah,
            'verse': ayah,
            'text': uthmanic,
            'imlaey': imlaey_clean
        })
    existing = json.loads((ROOT / 'assets/data/kfgqpc-hafs.json').read_text(encoding='utf-8'))
    if existing.get('quran') != rows:
        raise SystemExit('Pinned SVG text does not match the reviewed Quran dataset; do not ship.')
    (DEST / 'source-hashes.json').write_text(json.dumps(hashes, indent=2), encoding='utf-8')
    shutil.copyfile(source / 'LICENSE', DEST / 'LICENSE.txt')
    print(f'Imported 604 pages, {len(rows)} verses and {rect_count} exact verse-line rectangles', flush=True)


if __name__ == '__main__':
    main()
