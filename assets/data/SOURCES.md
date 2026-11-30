The structural metadata in `quran-data.xml` is the unmodified Tanzil metadata
v1.0, copyright 2008–2009 Tanzil.info, distributed under its cc-by license.
Source: https://tanzil.net/res/text/metadata/quran-data.xml
Documentation: https://tanzil.net/docs/quran_metadata
Retrieved: 2026-11-29.

`lib/data/datasources/local/quran_metadata.dart` contains division start points
generated from this file. Verse ranges are derived from consecutive starts;
divisions spanning multiple surahs are represented by separate segments.

The running app uses `kfgqpc-hafs.json`, extracted from the user-supplied
MushafDatabase SVG V1.01 metadata (https://github.com/mushafdatabase/MushafDatabase-Ligature-Based-SVG),
which is derived directly from the King Fahd Glorious Quran Printing Complex 1441H printing edition
vector master artwork (`1441-mushaf-hafs-ai`).
`kfgqpc-hafs.json` provides both the authentic Uthmanic script (`text`) and the normalized
Imlaey script (`imlaey`) for all 6,236 verses across all 114 Surahs, powering the instant offline
Quran search engine and live page rendering. Artwork, redistribution terms, hashes, and
pagination differences are documented in `../mushaf/SOURCES.md`.
The earlier `ara-quranuthmanihaf.min.json` is retained as a legacy fixture.

Generated Mustafa Raad Al-Azzawi audio timings and their source/coverage limits
are documented in `azzawi-timings/README.md`.
