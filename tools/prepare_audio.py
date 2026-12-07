"""Keep offline clips, but avoid copying raw WAV data into the app bundle."""

import concurrent.futures
import pathlib
import shutil
import subprocess
import wave

ROOT = pathlib.Path(__file__).resolve().parents[1]
SOURCE = ROOT / "assets/audio"
DEST = ROOT / "assets/bundled_audio"


def encode(path):
    out = DEST / f"{path.stem}.mp3"
    if out.exists():
        raise SystemExit(f"An existing MP3 conflicts with the WAV clip: {path.name}")
    # Read complete PCM frames only. Two legacy WAV containers have an
    # incomplete trailing stereo sample; that partial frame is not audio.
    with wave.open(str(path), "rb") as source:
        channels = source.getnchannels()
        rate = source.getframerate()
        frames = source.getnframes()
        if source.getsampwidth() != 2 or channels not in (1, 2):
            raise SystemExit(f"Unexpected WAV format: {path.name}")
        pcm = source.readframes(frames)
        if len(pcm) != frames * channels * 2 or not pcm:
            raise SystemExit(f"Incomplete PCM data: {path.name}")
    subprocess.run(
        ("ffmpeg", "-nostdin", "-hide_banner", "-loglevel", "error",
         "-f", "s16le", "-ar", str(rate), "-ac", str(channels), "-i", "pipe:0",
         "-map", "0:a:0", "-map_metadata", "-1",
         "-c:a", "libmp3lame", "-b:a", "128k", "-threads", "1", str(out)),
        input=pcm,
        check=True,
    )
    return out


def main():
    if DEST.exists():
        shutil.rmtree(DEST)
    DEST.mkdir()
    for path in sorted(SOURCE.glob("*.mp3")):
        shutil.copyfile(path, DEST / path.name)
    clips = sorted(SOURCE.glob("*.wav"))
    if not clips:
        raise SystemExit("Missing original offline WAV assets")
    with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
        encoded = list(pool.map(encode, clips))
    before = sum(p.stat().st_size for p in SOURCE.iterdir() if p.is_file())
    after = sum(p.stat().st_size for p in DEST.iterdir())
    print(f"Encoded {len(encoded)} offline clips; audio {before:,} -> {after:,} bytes")


if __name__ == "__main__":
    main()
