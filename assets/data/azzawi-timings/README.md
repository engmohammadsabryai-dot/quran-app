# Generated Mustafa Raad Al-Azzawi verse timings

Generated on 2026-11-29 from the user's original 001.mp3–114.mp3 recordings.
Each SSS.json pins its exact source SHA-256 and contains millisecond verse
boundaries, model confidence and word coverage. These are acoustic CTC forced
alignments against fixed Hafs Quran text, not durations estimated from text.

Tool: quran-word-align 0.3.0 (MIT)
https://github.com/voltarostudio/quran-word-align
Model: Abdou/quran-asr-tiny, int8 ONNX (MIT)
https://huggingface.co/Abdou/quran-asr-tiny
Model SHA-256: 58de6db034bb4f6516b3bc1c68e7a0ac4e77abffe603a550ee87b39dcd0c7ac6
Overlapping verse groups were acoustically realigned using a monotonic CTC
path. Frame resolution is 40 ms; trailing voice tails are limited to the next
verse's detected start. Original recordings are never modified.

Coverage: 114 files, 6,231 timed verses. The supplied Nuh recording (071.mp3)
ends after verse 23, so verses 24–28 have no fabricated timing entries. The
same truncation was found in the available server copy. The app gives a clear
message and asks the user to select another reciter for those five verses.
17 low-confidence verses remain flagged for human listening review. Automated
word coverage is complete for all timed verses, with no overlapping intervals;
this is not a claim that every boundary has been manually verified.

Audio source: https://surahquran.com/mp3/Mostafa-Raad-Al-Azzawi/
Streaming mirror: https://server8.mp3quran.net/ra3ad/SSS.mp3
source-offsets.json contains waveform comparisons at three points per recording
and measured reencoding offsets. Network timestamps apply that offset. Local
bundled recordings (1,72,108–114) use the original timestamps with zero offset.
The online copy of surah 72 did not pass the complete comparison; this surah
therefore uses the original local recording bundled in the APK.

Exported SRT files and QA-report.json are produced by tools/export_azzawi_timings.py.
SRT timestamps refer to the original user-supplied recording, not its web mirror.
