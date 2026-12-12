import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// A place the reader saved to come back to: a mushaf page and the first
/// ayah on it.
@immutable
class QuranBookmark {
  const QuranBookmark({
    required this.page,
    required this.surahNumber,
    required this.ayahNumber,
    required this.createdAt,
  });

  final int page;
  final int surahNumber;
  final int ayahNumber;
  final DateTime createdAt;

  String get id => '$page:$surahNumber:$ayahNumber';

  Map<String, dynamic> toJson() => <String, dynamic>{
    'page': page,
    'surah': surahNumber,
    'ayah': ayahNumber,
    'createdAt': createdAt.toIso8601String(),
  };

  static QuranBookmark? fromJson(Map<String, dynamic> json) {
    final page = json['page'];
    final surah = json['surah'];
    final ayah = json['ayah'];
    if (page is! int || surah is! int || ayah is! int) return null;
    final created = DateTime.tryParse('${json['createdAt']}') ?? DateTime.now();
    return QuranBookmark(
      page: page,
      surahNumber: surah,
      ayahNumber: ayah,
      createdAt: created,
    );
  }
}

/// Keeps the reader's bookmarks in a small JSON file inside the app's own
/// documents folder: they survive restarts, work offline and stay off any
/// account.
class BookmarkStore {
  BookmarkStore._();
  static final BookmarkStore instance = BookmarkStore._();

  final ValueNotifier<List<QuranBookmark>> bookmarks =
      ValueNotifier<List<QuranBookmark>>(const <QuranBookmark>[]);

  File? _file;
  bool _loaded = false;

  bool get isLoaded => _loaded;

  Future<void> init() async {
    if (_loaded) return;
    try {
      final base = await getApplicationDocumentsDirectory();
      await loadFrom(File(p.join(base.path, 'bookmarks.json')));
    } on Exception {
      // No writable folder (or no plugin at all): keep the bookmarks in
      // memory so the reader still works for this session.
      _loaded = true;
    }
  }

  @visibleForTesting
  Future<void> loadFrom(File file) async {
    _file = file;
    _loaded = true;
    if (!await file.exists()) {
      bookmarks.value = const <QuranBookmark>[];
      return;
    }
    try {
      final raw = jsonDecode(await file.readAsString());
      final list = <QuranBookmark>[];
      if (raw is List) {
        for (final item in raw) {
          if (item is Map) {
            final parsed = QuranBookmark.fromJson(
              Map<String, dynamic>.from(item),
            );
            if (parsed != null) list.add(parsed);
          }
        }
      }
      list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      bookmarks.value = List<QuranBookmark>.unmodifiable(list);
    } on FormatException {
      bookmarks.value = const <QuranBookmark>[];
    } on FileSystemException {
      bookmarks.value = const <QuranBookmark>[];
    }
  }

  bool hasPage(int page) => bookmarks.value.any((b) => b.page == page);

  /// Saves the page when it is new, removes it when it is already saved.
  /// Returns true when the page ended up saved.
  Future<bool> toggle({
    required int page,
    required int surahNumber,
    required int ayahNumber,
  }) async {
    final existing = bookmarks.value.where((b) => b.page == page).toList();
    if (existing.isNotEmpty) {
      await removeAll(existing);
      return false;
    }
    await _replace(<QuranBookmark>[
      QuranBookmark(
        page: page,
        surahNumber: surahNumber,
        ayahNumber: ayahNumber,
        createdAt: DateTime.now(),
      ),
      ...bookmarks.value,
    ]);
    return true;
  }

  Future<void> remove(QuranBookmark bookmark) =>
      removeAll(<QuranBookmark>[bookmark]);

  Future<void> removeAll(List<QuranBookmark> items) async {
    final ids = items.map((b) => b.id).toSet();
    await _replace(
      bookmarks.value.where((b) => !ids.contains(b.id)).toList(),
    );
  }

  Future<void> _replace(List<QuranBookmark> next) async {
    bookmarks.value = List<QuranBookmark>.unmodifiable(next);
    final file = _file;
    if (file == null) return;
    try {
      await file.parent.create(recursive: true);
      await file.writeAsString(
        jsonEncode(next.map((b) => b.toJson()).toList()),
      );
    } on FileSystemException {
      // The list stays in memory; the next change retries the write.
    }
  }
}
