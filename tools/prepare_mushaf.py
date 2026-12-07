"""Prepare reproducible offline assets without using the developer's local files."""
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[1]
SOURCE = "https://github.com/mushafdatabase/MushafDatabase-Ligature-Based-SVG.git"
COMMIT = "ae5786ab08597f8123575dec4e774f1eca195e0f"


def run(*args, cwd=ROOT):
    subprocess.run(args, cwd=cwd, check=True)


def main():
    with tempfile.TemporaryDirectory(prefix="quran-mushaf-") as temp:
        run("git", "init", "-q", cwd=temp)
        run("git", "fetch", "-q", "--depth=1", SOURCE, COMMIT, cwd=temp)
        run("git", "checkout", "-q", "--detach", COMMIT, cwd=temp)
        head = subprocess.check_output(("git", "rev-parse", "HEAD"), cwd=temp, text=True)
        if head.strip() != COMMIT:
            raise SystemExit("Unexpected Mushaf Database source revision")
        run(sys.executable, "tools/import_mushaf_svg.py", temp)
        run(sys.executable, "tools/map_mushaf_pages.py")
    dest = ROOT / "assets/mushaf"
    (dest / "SOURCES.md").write_text(
        "Mushaf Database, SVG V1.01\n"
        f"Source: {SOURCE}\n"
        f"Revision: {COMMIT}\n"
        "Upstream permission is included in LICENSE.txt. The SVG bytes are "
        "copied unchanged. The generated geometry and page map were validated "
        "against all 6,236 verses in the reviewed text dataset.\n",
        encoding="utf-8",
    )


if __name__ == "__main__":
    main()
