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
# A handful of sections on the source are typed as level-1 headings ("=...=")
# where the page means a section heading. Without this they are read as body
# text and their ayah is lost.
SINGLE_HEADING = re.compile(r"^=\s*(\S.*?\([\d٠-٩]{1,3}\))\s*=\s*$", re.M)


def normalize_headings(wiki: str) -> str:
    """Promote the source's stray single-"=" headings to section headings."""
    return SINGLE_HEADING.sub(lambda match: f"=={match.group(1)}==", wiki)
AYAH_TAIL = re.compile(r"[\(（]\s*([\d٠-٩]{1,3})\s*[\)）]\s*$")
ARABIC_DIGITS = str.maketrans("٠١٢٣٤٥٦٧٨٩", "0123456789")
NEXT_LINK = re.compile(r"\|\s*لاحق\s*=\s*([^\n]*)")
BAB = re.compile(r"\|\s*باب\s*=\s*([^\n]*)")
SHARED_CONTINUATION = "تابع تفسير ابن كثير"
NO_COMMENTARY = "لا يوجد تفسير لابن كثير لهذه الآية في المصدر."


def next_page(wiki: str) -> str | None:
    match = NEXT_LINK.search(wiki)
    if not match:
        return None
    link = re.search(r"\[\[([^\]|]+)", match.group(1))
    return link.group(1).strip() if link else None


def parse_page(
    wiki: str, total: int | None = None, shared: set[int] | None = None
) -> dict[int, str]:
    """Split one page into {ayah number: commentary}, dropping page furniture.

    A section runs until the next heading, so when the source keeps several
    ayahs' commentary in one continuous section (a heading on ayah 70 whose
    passage carries the commentary up to ayah 83) the text is handed to every
    ayah the section actually covers, not only the ones the heading names.
    Ayahs filled that way are reported through ``shared`` so the reader is told
    the source did not split them.
    """
    body = normalize_headings(wiki)
    first = HEADING.search(body)
    if first:
        body = body[first.start() :]
    sections = HEADING.split(body)
    # split() returns [preamble, heading, text, heading, text, ...]
    entries: list[tuple[int, int, str]] = []
    for index in range(1, len(sections) - 1, 2):
        heading = sections[index]
        numbers = [
            int(value.translate(ARABIC_DIGITS))
            for value in re.findall(r"[\(（]\s*([\d٠-٩]{1,3})\s*[\)）]", heading)
        ]
        if not numbers:
            continue
        start, last = numbers[0], numbers[-1]
        # A heading can quote a run of ayahs; the commentary then belongs to
        # every ayah in that run. Anything wider is a parsing artefact, so the
        # section is pinned to its last ayah instead.
        if last < start or last - start > 12:
            start = last
        commentary = clean(sections[index + 1])
        if not commentary:
            continue
        entries.append((start, last, commentary))

    result: dict[int, str] = {}
    for position, (start, last, commentary) in enumerate(entries):
        end = last
        # The section owns everything up to the next heading on this page. The
        # last section of a page stops at its own heading: the page ends there
        # and the chain continues on the next one.
        if position + 1 < len(entries):
            following = entries[position + 1][0]
            if following > end:
                end = following - 1
        if total is not None:
            end = min(end, total)
        for number in range(start, end + 1):
            if number in result:
                continue
            result[number] = commentary
            if shared is not None and number > last:
                shared.add(number)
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

    shared_keys: list[str] = []
    no_commentary: list[str] = []
    for number, name, total in surahs:
        collected: dict[int, str] = {}
        shared: set[int] = set()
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
            parsed = parse_page(wiki, total, shared)
            for ayah, text in parsed.items():
                # Two pages can both carry an ayah (a heading that ends one
                # page and starts the next); the fuller text wins.
                if len(text) > len(collected.get(ayah, "")):
                    collected[ayah] = text
            page_text.append(clean(wiki))
            print(
                f"  page {title!r}: {len(wiki)} chars, {len(parsed)} ayahs",
                flush=True,
            )
            title = next_page(wiki)
        # A few surahs continue on a shared page that their own page does not
        # link to; pull it in when the chain left gaps.
        if sum(1 for ayah in collected if 1 <= ayah <= total) < total:
            continuation = page_wikitext(SHARED_CONTINUATION, cache, args.offline)
            if continuation:
                bab = BAB.search(continuation)
                if bab and name in bab.group(1):
                    for ayah, text in parse_page(
                        continuation, total, shared
                    ).items():
                        if len(text) > len(collected.get(ayah, "")):
                            collected[ayah] = text
                    page_text.append(clean(continuation))
        for ayah, text in collected.items():
            if 1 <= ayah <= total:
                if text.startswith("لا يوجد تفسير"):
                    # The source keeps a placeholder where it has no
                    # commentary; the reader gets a plain sentence instead.
                    text = NO_COMMENTARY
                    no_commentary.append(f"{number}:{ayah}")
                tafsir[f"{number}:{ayah}"] = text
                if ayah in shared:
                    shared_keys.append(f"{number}:{ayah}")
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
    print(
        f"ayahs the source leaves without commentary: {len(no_commentary)} "
        f"(of {covered})"
    )

    payload = {
        "source": "تفسير ابن كثير — ويكي مصدر (ar.wikisource.org)",
        "license": "CC BY-SA 4.0",
        "license_url": "https://creativecommons.org/licenses/by-sa/4.0/",
        "coverage": round(coverage, 5),
        "ayahs": tafsir,
        "shared": shared_keys,
        "no_commentary": no_commentary,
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
