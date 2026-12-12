import 'package:flutter/material.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../data/datasources/local/bookmark_store.dart';

/// The reader's saved pages: tap one to jump back to it, or remove it.
class BookmarksSheet extends StatelessWidget {
  const BookmarksSheet({super.key, required this.onSelect});

  final ValueChanged<QuranBookmark> onSelect;

  static Future<void> show(
    BuildContext context, {
    required ValueChanged<QuranBookmark> onSelect,
  }) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => BookmarksSheet(onSelect: onSelect),
  );

  @override
  Widget build(BuildContext context) => SizedBox(
    height: MediaQuery.sizeOf(context).height * .7,
    child: ValueListenableBuilder<List<QuranBookmark>>(
      valueListenable: BookmarkStore.instance.bookmarks,
      builder: (context, items, _) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 8),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'العلامات',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey('bookmarks-close'),
                  tooltip: 'إغلاق',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: items.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'لسه مفيش علامات.\nعلّم أي صفحة من علامة المصحف فوق '
                        'وهتلاقيها هنا.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 16, height: 1.6),
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final bookmark = items[index];
                      final surah = AppConstants.getSurah(
                        bookmark.surahNumber,
                      );
                      return ListTile(
                        key: ValueKey('bookmark-row-${bookmark.id}'),
                        leading: const Icon(Icons.bookmark_rounded),
                        title: Text(
                          '${surah.nameArabic} · آية ${bookmark.ayahNumber}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: Text('صفحة ${bookmark.page}'),
                        trailing: IconButton(
                          key: ValueKey('bookmark-delete-${bookmark.id}'),
                          tooltip: 'شيل العلامة',
                          icon: const Icon(Icons.delete_outline_rounded),
                          onPressed: () =>
                              BookmarkStore.instance.remove(bookmark),
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          onSelect(bookmark);
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
    ),
  );
}
