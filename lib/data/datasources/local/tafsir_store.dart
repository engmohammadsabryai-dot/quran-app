import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

/// The tafsir that ships inside the app, read once from a compressed asset.
///
/// The text comes from Arabic Wikisource under CC BY-SA 4.0; the sources screen
/// carries the credit and the licence, and the sheet repeats the source line.
class TafsirStore {
  TafsirStore._();
  static final TafsirStore instance = TafsirStore._();

  static const String assetPath = 'assets/tafsir/ibn_kathir.json.gz';
  static const String fallbackSource = 'تفسير ابن كثير — ويكي مصدر';
  static const String fallbackLicense = 'CC BY-SA 4.0';

  Map<String, String>? _ayahs;
  String? _source;
  String? _license;
  bool _tried = false;

  bool get isAvailable => _ayahs != null;
  String get source => _source ?? fallbackSource;
  String get license => _license ?? fallbackLicense;

  Future<void> ensureLoaded() async {
    if (_tried) return;
    _tried = true;
    try {
      final data = await rootBundle.load(assetPath);
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      final decoded = utf8.decode(gzip.decode(bytes));
      final json = jsonDecode(decoded) as Map<String, dynamic>;
      _source = json['source'] as String?;
      _license = json['license'] as String?;
      final ayahs = json['ayahs'] as Map<String, dynamic>?;
      if (ayahs == null) return;
      _ayahs = <String, String>{
        for (final entry in ayahs.entries) entry.key: '${entry.value}',
      };
    } on Exception {
      // No bundled text (a build without the fetch step): the sheet says so
      // instead of failing.
      _ayahs = null;
    }
  }

  String? textFor(int surahNumber, int ayahNumber) =>
      _ayahs?['$surahNumber:$ayahNumber'];
}
