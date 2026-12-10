import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Coloured tajweed rules for the mushaf text view.
///
/// The markup comes from the Quran Foundation (quran.com) `uthmani_tajweed`
/// endpoint and is bundled as `assets/data/tajweed.json` at build time
/// (see `.github/workflows/build_apk.yml`). When the asset is missing the
/// mushaf view falls back to plain Uthmani text, so a build without the
/// download step still works.
class TajweedTextData {
  static const String _assetPath = 'assets/data/tajweed.json';

  /// Rule name used by the source markup to the colour it is drawn in.
  static const Map<String, Color> ruleColors = <String, Color>{
    'ham_wasl': Color(0xFF9AA0A6),
    'laam_shamsiyah': Color(0xFF9AA0A6),
    'slnt': Color(0xFF9AA0A6),
    'madda_normal': Color(0xFFD9822B),
    'madda_permissible': Color(0xFFD9822B),
    'madda_necessary': Color(0xFFD9822B),
    'madda_obligatory': Color(0xFFD9822B),
    'qalaqah': Color(0xFF2E7D32),
    'ghunnah': Color(0xFF00897B),
    'ikhafa': Color(0xFF1E88E5),
    'ikhafa_shafawi': Color(0xFF1E88E5),
    'idgham': Color(0xFF8E24AA),
    'idgham_ghunnah': Color(0xFF8E24AA),
    'idgham_wo_ghunnah': Color(0xFF8E24AA),
    'idgham_shafawi': Color(0xFF8E24AA),
    'idgham_mutajanisayn': Color(0xFF8E24AA),
    'idgham_mutaqaribayn': Color(0xFF8E24AA),
    'iqlab': Color(0xFFC62828),
    'tafkhim': Color(0xFF6D4C41),
    'tafkheem': Color(0xFF6D4C41),
  };

  static Map<String, String>? _verses;
  static Future<void>? _loading;

  /// Reads the bundled markup once; safe to call from every build.
  static Future<void> ensureLoaded() => _loading ??= _load();

  static Future<void> _load() async {
    try {
      final raw = await rootBundle.loadString(_assetPath, cache: false);
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        _verses = decoded.map<String, String>(
          (key, value) => MapEntry<String, String>(key, value.toString()),
        );
      }
    } catch (_) {
      _verses = const <String, String>{};
    }
  }

  static bool get isAvailable => _verses?.isNotEmpty ?? false;

  /// Raw markup for one ayah, or null when the dataset has no entry.
  static String? markupFor(int surah, int ayah) => _verses?['$surah:$ayah'];

  /// A handful of verses in the source carry a closing tag with no opening
  /// one; strip anything tag-like that survives parsing so it never reaches
  /// the page as literal text.
  static String _plain(String text) =>
      text.replaceAll('</tajweed>', '').replaceAll(RegExp(r'<[^>]*>'), '');

  static final RegExp _tag = RegExp(
    r'<tajweed class=([a-z_]+)>(.*?)</tajweed>|<span class=end>(.*?)</span>',
    dotAll: true,
  );

  /// Coloured spans for one ayah, ending with its Arabic verse number.
  static List<TextSpan> spans(int surah, int ayah) {
    final markup = markupFor(surah, ayah);
    if (markup == null || markup.isEmpty) {
      return const <TextSpan>[];
    }
    final spans = <TextSpan>[];
    var cursor = 0;
    for (final match in _tag.allMatches(markup)) {
      if (match.start > cursor) {
        spans.add(
          TextSpan(text: _plain(markup.substring(cursor, match.start))),
        );
      }
      final ruleName = match.group(1);
      final ruleText = match.group(2);
      if (ruleName != null && ruleText != null) {
        final color = ruleColors[ruleName];
        spans.add(
          color == null
              ? TextSpan(text: ruleText)
              : TextSpan(text: ruleText, style: TextStyle(color: color)),
        );
      } else {
        final number = match.group(3);
        if (number != null && number.isNotEmpty) {
          spans.add(
            TextSpan(
              text: ' ﴿$number﴾ ',
              style: const TextStyle(
                color: Color(0xFFB8860B),
                fontSize: 19,
                fontWeight: FontWeight.bold,
              ),
            ),
          );
        }
      }
      cursor = match.end;
    }
    if (cursor < markup.length) {
      spans.add(TextSpan(text: _plain(markup.substring(cursor))));
    }
    return spans;
  }
}
