import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:quran_memorization_engine/data/datasources/local/bookmark_store.dart';

void main() {
  late Directory dir;
  late File file;
  late BookmarkStore store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('bookmarks_test');
    file = File('${dir.path}/bookmarks.json');
    store = BookmarkStore.instance;
    await store.loadFrom(file);
    await store.removeAll(store.bookmarks.value.toList());
  });

  tearDown(() async {
    await dir.delete(recursive: true);
  });

  test('saving a page then toggling it again removes it', () async {
    final added = await store.toggle(
      page: 42,
      surahNumber: 2,
      ayahNumber: 255,
    );
    expect(added, isTrue);
    expect(store.hasPage(42), isTrue);
    expect(store.bookmarks.value.single.surahNumber, 2);

    final addedAgain = await store.toggle(
      page: 42,
      surahNumber: 2,
      ayahNumber: 255,
    );
    expect(addedAgain, isFalse);
    expect(store.hasPage(42), isFalse);
  });

  test('bookmarks survive a restart', () async {
    await store.toggle(page: 7, surahNumber: 2, ayahNumber: 6);
    await store.toggle(page: 9, surahNumber: 3, ayahNumber: 1);
    expect(file.existsSync(), isTrue);

    final reopened = BookmarkStore.instance;
    await reopened.loadFrom(file);
    expect(reopened.bookmarks.value.length, 2);
    expect(reopened.bookmarks.value.map((b) => b.page), containsAll(<int>[7, 9]));
  });

  test('a broken file does not crash the reader', () async {
    await file.writeAsString('{not json');
    await store.loadFrom(file);
    expect(store.bookmarks.value, isEmpty);
  });
}
