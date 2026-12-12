import 'package:flutter/foundation.dart';

import '../network/dio_client.dart';

/// Per-ayah audio URLs resolved through the Quran Foundation (Quran.com) API.
///
/// This is the only recitation source the app uses that publishes developer
/// terms allowing in-app playback of its content
/// (api-docs.quran.foundation/legal/developer-terms).
/// Chapter lists are cached in memory, so each surah is fetched once per
/// session; everyayah mirrors remain the fallback when a lookup fails.
class QuranFoundationAudio {
  static const String baseUrl = 'https://api.quran.com/api/v4';

  /// Recitation 12 is Mahmoud Khalil Al-Husary in the "Muallim" style.
  static const int husaryMuallimRecitationId = 12;

  final NetworkClient _client;
  final Map<String, Map<int, String>> _cache = {};
  final Map<String, Future<Map<int, String>>> _inFlight = {};

  QuranFoundationAudio({NetworkClient? client})
    : _client = client ?? NetworkClient();

  Future<String?> ayahUrl(
    int surah,
    int ayah, {
    int recitationId = husaryMuallimRecitationId,
  }) async {
    final chapter = await _chapter(surah, recitationId);
    return chapter[ayah];
  }

  Future<Map<int, String>> _chapter(int surah, int recitationId) {
    final key = '$recitationId:$surah';
    final cached = _cache[key];
    if (cached != null) return Future<Map<int, String>>.value(cached);
    return _inFlight.putIfAbsent(key, () => _fetch(key, surah, recitationId));
  }

  Future<Map<int, String>> _fetch(
    String key,
    int surah,
    int recitationId,
  ) async {
    try {
      final response = await _client.dio.get<Map<String, dynamic>>(
        '$baseUrl/recitations/$recitationId/by_chapter/$surah',
        queryParameters: {'per_page': 300},
      );
      final files =
          (response.data?['audio_files'] as List<dynamic>?) ?? const <dynamic>[];
      final resolved = <int, String>{};
      for (final entry in files) {
        if (entry is! Map) continue;
        final verseKey = entry['verse_key']?.toString() ?? '';
        final url = entry['url']?.toString() ?? '';
        if (url.isEmpty) continue;
        final parts = verseKey.split(':');
        if (parts.length != 2) continue;
        final ayahNumber = int.tryParse(parts[1]);
        if (ayahNumber == null) continue;
        resolved[ayahNumber] = url.startsWith('//') ? 'https:$url' : url;
      }
      if (resolved.isNotEmpty) _cache[key] = resolved;
      return resolved;
    } catch (error) {
      debugPrint('⚠️ Quran Foundation audio lookup failed for $surah: $error');
      return const <int, String>{};
    } finally {
      _inFlight.remove(key);
    }
  }
}
