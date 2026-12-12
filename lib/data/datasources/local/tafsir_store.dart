import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

/// The tafsir books that ship inside the app.
enum TafsirBook { ibnKathir, saadi }

/// One loaded book: its per-ayah text plus the credit it must carry.
class TafsirText {
  const TafsirText({
    required this.source,
    required this.license,
    required this.ayahs,
    this.shared = const <String>{},
  });

  final String source;
  final String license;
  final Map<String, String> ayahs;

  /// Ayah keys whose commentary the source keeps in one passage shared with
  /// neighbouring ayahs (it never split them per ayah).
  final Set<String> shared;
}

/// Reads the bundled tafsir books once, straight from the compressed assets.
///
/// Ibn Kathir's text is built at build time from Arabic Wikisource under
/// CC BY-SA 4.0; al-Sa'di's text is public domain and carries no editorial
/// apparatus. The sources screen and the sheet repeat each credit.
class TafsirStore {
  TafsirStore._();
  static final TafsirStore instance = TafsirStore._();

  static const Map<TafsirBook, String> assets = <TafsirBook, String>{
    TafsirBook.ibnKathir: 'assets/tafsir/ibn_kathir.json.gz',
    TafsirBook.saadi: 'assets/tafsir/saadi.json.gz',
  };

  static const Map<TafsirBook, String> labels = <TafsirBook, String>{
    TafsirBook.ibnKathir: 'ابن كثير',
    TafsirBook.saadi: 'السعدي',
  };

  static const Map<TafsirBook, String> fallbackSource = <TafsirBook, String>{
    TafsirBook.ibnKathir: 'تفسير ابن كثير — ويكي مصدر',
    TafsirBook.saadi: 'تيسير الكريم الرحمن — السعدي',
  };

  final Map<TafsirBook, TafsirText> _loaded = <TafsirBook, TafsirText>{};
  final Set<TafsirBook> _tried = <TafsirBook>{};

  TafsirText? text(TafsirBook book) => _loaded[book];

  bool has(TafsirBook book) => _loaded.containsKey(book);

  Future<TafsirText?> load(TafsirBook book) async {
    final existing = _loaded[book];
    if (existing != null) return existing;
    if (_tried.contains(book)) return null;
    _tried.add(book);
    try {
      final data = await rootBundle.load(assets[book]!);
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      final json =
          jsonDecode(utf8.decode(gzip.decode(bytes))) as Map<String, dynamic>;
      final ayahs = json['ayahs'] as Map<String, dynamic>?;
      if (ayahs == null) return null;
      final loaded = TafsirText(
        source: json['source'] as String? ?? fallbackSource[book]!,
        license: json['license'] as String? ?? '',
        ayahs: <String, String>{
          for (final entry in ayahs.entries) entry.key: '${entry.value}',
        },
        shared: <String>{
          for (final Object? key
              in json['shared'] as List<dynamic>? ?? <dynamic>[])
            '$key',
        },
      );
      _loaded[book] = loaded;
      return loaded;
    } on Exception {
      // No bundled text for this book (a build without the fetch step): the
      // sheet says so instead of failing.
      return null;
    }
  }

  String? ayah(TafsirBook book, int surahNumber, int ayahNumber) {
    final text = _loaded[book];
    if (text == null) return null;
    return text.ayahs['$surahNumber:$ayahNumber'] ??
        text.ayahs['$surahNumber:*'];
  }

  /// True when this ayah's commentary is a passage the source shares with
  /// neighbouring ayahs instead of a split of its own.
  bool isSharedAyah(TafsirBook book, int surahNumber, int ayahNumber) {
    final text = _loaded[book];
    if (text == null) return false;
    return text.shared.contains('$surahNumber:$ayahNumber');
  }

  /// True when the source has no per-ayah split for this surah and the sheet is
  /// showing its commentary as one piece.
  bool isWholeSurah(TafsirBook book, int surahNumber, int ayahNumber) {
    final text = _loaded[book];
    if (text == null) return false;
    return !text.ayahs.containsKey('$surahNumber:$ayahNumber') &&
        text.ayahs.containsKey('$surahNumber:*');
  }
}
