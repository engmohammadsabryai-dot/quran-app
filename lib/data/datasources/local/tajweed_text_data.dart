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
    // Letters that are written but not pronounced.
    'ham_wasl': Color(0xFF9AA0A6),
    'laam_shamsiyah': Color(0xFF9AA0A6),
    'slnt': Color(0xFF9AA0A6),
    // Madd: blue family.
    'madda_normal': Color(0xFF537FFF),
    'madda_permissible': Color(0xFF4050FF),
    'madda_obligatory': Color(0xFF2144C1),
    'madda_necessary': Color(0xFF000EBC),
    // Qalqalah: red.
    'qalaqah': Color(0xFFDD0008),
    // Ghunnah: orange.
    'ghunnah': Color(0xFFFF7E1E),
    // Ikhafa: purple.
    'ikhafa': Color(0xFF9400A8),
    'ikhafa_shafawi': Color(0xFFD500B7),
    // Idgham: green.
    'idgham': Color(0xFF169200),
    'idgham_ghunnah': Color(0xFF58B800),
    'idgham_wo_ghunnah': Color(0xFF169200),
    'idgham_shafawi': Color(0xFF58B800),
    'idgham_mutajanisayn': Color(0xFFA1A1A1),
    'idgham_mutaqaribayn': Color(0xFFA1A1A1),
    // Iqlab: light blue.
    'iqlab': Color(0xFF26BFFD),
    'tafkhim': Color(0xFF6D4C41),
    'tafkheem': Color(0xFF6D4C41),
  };

  /// The colour a legend entry shows for one rule family.
  static Color colourForFamily(String family) => switch (family) {
    'madda' => const Color(0xFF2144C1),
    'qalaqah' => const Color(0xFFDD0008),
    'ghunnah' => const Color(0xFFFF7E1E),
    'ikhafa' => const Color(0xFF9400A8),
    'idgham' => const Color(0xFF169200),
    'iqlab' => const Color(0xFF26BFFD),
    'silent' => const Color(0xFF9AA0A6),
    _ => const Color(0xFF14201A),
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
