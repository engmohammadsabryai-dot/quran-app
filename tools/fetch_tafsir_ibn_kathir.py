#!/usr/bin/env python3
"""Build the bundled tafsir asset from Arabic Wikisource.

Wikisource publishes Ibn Kathir's tafsir under CC BY-SA 4.0; the app credits the
source and the licence in its sources screen. Every surah page carries headings
shaped "==<ayah text> (N) ==" and the commentary for that ayah below it, so the
ayah number is read straight off the heading instead of being guessed.

The pages are fetched here, at build time, with a polite delay and a retry when
the API throttles; nothing is committed to the repository.

Usage:
  python3 tools/fetch_tafsir_ibn_kathir.py [--out assets/tafsir/ibn_kathir.json.gz]
                                           [--cache .tafsir-cache]
                                           [--min-coverage 0.97]
                                           [--offline]
"""

from __future__ import annotations

import argparse
import gzip
import json
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

API = "https://ar.wikisource.org/w/api.php"
USER_AGENT = (
    "quran-app-build/1.0 (bundling tafsir for a Quran reader; "
    "contact: engmohammadsabryai-dot@users.noreply.github.com)"
)
ROOT = Path(__file__).resolve().parent.parent
CONSTANTS = ROOT / "lib/core/constants/app_constants.dart"

# Rendered once, in place of the wiki markup the source pages use.
TEMPLATE_TEXT = {
    "ص": "ﷺ",
    "بسملة": "بِسْمِ اللَّهِ الرَّحْمَنِ الرَّحِيمِ",
    "نثر": "",
    "غلق التشكيل": "",
}
DROP_TEMPLATES = ("رأسية", "تفسير ابن كثير", "ع2")


def load_surahs() -> list[tuple[int, str, int]]:
    """Read (number, Arabic name, ayah count) out of the app's own table."""
    text = CONSTANTS.read_text(encoding="utf-8")
    rows = re.findall(
        r"SurahInfo\(\s*number:\s*(\d+),\s*nameArabic:\s*'([^']+)',"
        r".*?totalAyahs:\s*(\d+),",
        text,
        re.S,
    )
    if len(rows) != 114:
        raise SystemExit(f"expected 114 surahs in app_constants.dart, found {len(rows)}")
    return [(int(n), name, int(count)) for n, name, count in rows]


def api(params: dict) -> dict:
    url = API + "?" + urllib.parse.urlencode(params)
    last: Exception | None = None
    for attempt in range(6):
        try:
            request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
            with urllib.request.urlopen(request, timeout=60) as response:
                return json.load(response)
        except urllib.error.HTTPError as error:
            last = error
            if error.code in (429, 503):
                time.sleep(5 * (attempt + 1))
                continue
            raise
        except (urllib.error.URLError, TimeoutError) as error:
            last = error
            time.sleep(3 * (attempt + 1))
    raise SystemExit(f"wikisource request failed: {last}")


def page_wikitext(title: str, cache: Path, offline: bool) -> str:
    slug = re.sub(r"[^\w\u0600-\u06FF]+", "_", title)
    cached = cache / f"{slug}.wikitext"
    if cached.exists():
        return cached.read_text(encoding="utf-8")
    if offline:
        return ""
    data = api(
        {
            "action": "query",
            "prop": "revisions",
            "rvprop": "content",
            "rvslots": "main",
            "format": "json",
            "formatversion": "2",
            "redirects": "1",
            "titles": title,
        }
    )
    pages = data.get("query", {}).get("pages", [])
    content = ""
    if pages and "revisions" in pages[0]:
        content = pages[0]["revisions"][0]["slots"]["main"]["content"]
    cache.mkdir(parents=True, exist_ok=True)
    cached.write_text(content, encoding="utf-8")
    time.sleep(1.5)
    return content


def strip_templates(text: str) -> str:
    """Remove the header boxes and expand the few inline templates used."""
    out: list[str] = []
    i = 0
    while i < len(text):
        if text.startswith("{{", i):
            depth, j = 0, i
            while j < len(text):
                if text.startswith("{{", j):
                    depth += 1
                    j += 2
                    continue
                if text.startswith("}}", j):
                    depth -= 1
                    j += 2
                    if depth == 0:
                        break
                    continue
                j += 1
            body = text[i + 2 : j - 2]
            name = body.split("|", 1)[0].strip()
            if name in TEMPLATE_TEXT:
                out.append(TEMPLATE_TEXT[name])
            elif name not in DROP_TEMPLATES:
                inner = body.split("|", 1)[1] if "|" in body else ""
                out.append(inner)
            i = j
            continue
        out.append(text[i])
        i += 1
    return "".join(out)


def clean(wiki: str) -> str:
    text = strip_templates(wiki)
    text = re.sub(r"<ref[^>]*/>", "", text)
    text = re.sub(r"<ref.*?</ref>", "", text, flags=re.S)
    text = re.sub(r"<[^>]+>", " ", text)
    text = re.sub(r"\[\[[^\]|]*\|([^\]]*)\]\]", r"\1", text)
    text = re.sub(r"\[\[([^\]]*)\]\]", r"\1", text)
    text = re.sub(r"\[https?://\S+\s*([^\]]*)\]", r"\1", text)
    text = text.replace("'''", "").replace("''", "")
    # The printed edition's footnote markers arrive without their footnotes.
    text = re.sub(r"(?<=[\u0600-\u06FF\s])\(\d{1,3}\)", "", text)
    text = re.sub(r"[ \t]+", " ", text)
    text = re.sub(r"\n{3,}", "\n\n", text)
    return text.strip()


HEADING = re.compile(r"^==+\s*(.+?)\s*==+\s*$", re.M)
AYAH_TAIL = re.compile(r"[\(（]\s*([\d٠-٩]{1,3})\s*[\)）]\s*$")
ARABIC_DIGITS = str.maketrans("٠١٢٣٤٥٦٧٨٩", "0123456789")
NEXT_LINK = re.compile(r"\|\s*لاحق\s*=\s*([^\n]*)")
BAB = re.compile(r"\|\s*باب\s*=\s*([^\n]*)")
SHARED_CONTINUATION = "تابع تفسير ابن كثير"


def next_page(wiki: str) -> str | None:
    match = NEXT_LINK.search(wiki)
    if not match:
        return None
    link = re.search(r"\[\[([^\]|]+)", match.group(1))
    return link.group(1).strip() if link else None


def parse_page(wiki: str) -> dict[int, str]:
    """Split one page into {ayah number: commentary}, dropping page furniture."""
    body = wiki
    first = HEADING.search(body)
    if first:
        body = body[first.start() :]
    sections = HEADING.split(body)
    # split() returns [preamble, heading, text, heading, text, ...]
    result: dict[int, str] = {}
    for index in range(1, len(sections) - 1, 2):
        heading = sections[index]
        numbers = [
            int(value.translate(ARABIC_DIGITS))
            for value in re.findall(r"[\(（]\s*([\d٠-٩]{1,3})\s*[\)）]", heading)
        ]
        if not numbers:
            continue
        first, last = numbers[0], numbers[-1]
        # A heading can quote a run of ayahs; the commentary then belongs to
        # every ayah in that run. Anything wider is a parsing artefact, so the
        # section is pinned to its last ayah instead.
        if last < first or last - first > 12:
            first = last
        commentary = clean(sections[index + 1])
        if not commentary:
            continue
        for number in range(first, last + 1):
            result.setdefault(number, commentary)
    return result


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", default="assets/tafsir/ibn_kathir.json.gz")
    parser.add_argument("--cache", default=".tafsir-cache")
    parser.add_argument("--min-coverage", type=float, default=0.97)
    parser.add_argument("--offline", action="store_true")
    args = parser.parse_args()

    cache = ROOT / args.cache
    surahs = load_surahs()
    tafsir: dict[str, str] = {}
    report: list[tuple[int, int, int]] = []

    for number, name, total in surahs:
        collected: dict[int, str] = {}
        page_text: list[str] = []
        title = f"تفسير ابن كثير/سورة {name}"
        seen: set[str] = set()
        for _ in range(10):
            if not title or title in seen:
                break
            seen.add(title)
            wiki = page_wikitext(title, cache, args.offline)
            if not wiki:
                print(f"  page {title!r} came back empty", flush=True)
                break
            # A continuation page belongs to this surah only when its own
            # header names the same surah; a shared page must not leak other
            # surahs' commentary into this one.
            bab = BAB.search(wiki)
            if bab and name not in bab.group(1):
                break
            parsed = parse_page(wiki)
            for ayah, text in parsed.items():
                collected.setdefault(ayah, text)
            page_text.append(clean(wiki))
            print(
                f"  page {title!r}: {len(wiki)} chars, {len(parsed)} ayahs",
                flush=True,
            )
            title = next_page(wiki)
        # A few surahs continue on a shared page that their own page does not
        # link to; pull it in when the chain left gaps.
        if sum(1 for ayah in collected if 1 <= ayah <= total) < total:
            shared = page_wikitext(SHARED_CONTINUATION, cache, args.offline)
            if shared:
                bab = BAB.search(shared)
                if bab and name in bab.group(1):
                    for ayah, text in parse_page(shared).items():
                        collected.setdefault(ayah, text)
                    page_text.append(clean(shared))
        for ayah, text in collected.items():
            if 1 <= ayah <= total:
                tafsir[f"{number}:{ayah}"] = text
        found = sum(1 for ayah in collected if 1 <= ayah <= total)
        # A few pages carry no numbered headings at all (the whole surah runs
        # as continuous commentary). For those the surah's full text is kept
        # once and every ayah of it reads from there, so the reader still gets
        # Ibn Kathir instead of a blank sheet.
        if found < total / 2:
            whole = "\n\n".join(part for part in page_text if part).strip()
            if whole:
                tafsir[f"{number}:*"] = whole
                found = total
        report.append((number, found, total))
        print(f"surah {number:3d} {name}: {found}/{total}", flush=True)

    covered = sum(found for _, found, _ in report)
    expected = sum(total for _, _, total in report)
    coverage = covered / expected
    missing = [(n, total - found) for n, found, total in report if found < total]
    print(f"\ncoverage {covered}/{expected} = {coverage:.3%}")
    if missing:
        print("surahs short of full coverage:", missing)

    payload = {
        "source": "تفسير ابن كثير — ويكي مصدر (ar.wikisource.org)",
        "license": "CC BY-SA 4.0",
        "license_url": "https://creativecommons.org/licenses/by-sa/4.0/",
        "coverage": round(coverage, 5),
        "ayahs": tafsir,
    }
    out = ROOT / args.out
    out.parent.mkdir(parents=True, exist_ok=True)
    with gzip.open(out, "wt", encoding="utf-8", compresslevel=9) as handle:
        json.dump(payload, handle, ensure_ascii=False, separators=(",", ":"))
    print(f"wrote {out} ({out.stat().st_size/1e6:.1f} MB gzipped)")

    if coverage < args.min_coverage:
        print(
            f"coverage {coverage:.3%} is below the {args.min_coverage:.0%} gate; "
            "not shipping a partial tafsir",
            file=sys.stderr,
        )
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
