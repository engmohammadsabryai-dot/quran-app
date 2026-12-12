import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../data/datasources/local/reader_prefs.dart';
import '../../../../data/datasources/local/tafsir_store.dart';

/// The commentary for one ayah in a sheet that covers a little over half the
/// screen and scrolls on its own, with a switch between the two bundled books.
class TafsirSheet extends StatefulWidget {
  const TafsirSheet({
    super.key,
    required this.surahNumber,
    required this.ayahNumber,
  });

  final int surahNumber;
  final int ayahNumber;

  static Future<void> show(
    BuildContext context, {
    required int surahNumber,
    required int ayahNumber,
  }) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => TafsirSheet(
      surahNumber: surahNumber,
      ayahNumber: ayahNumber,
    ),
  );

  @override
  State<TafsirSheet> createState() => _TafsirSheetState();
}

class _TafsirSheetState extends State<TafsirSheet> {
  static const String _prefKey = 'tafsir_book';

  TafsirBook _book = TafsirBook.ibnKathir;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _restore();
  }

  Future<void> _restore() async {
    await ReaderPrefs.instance.init();
    final saved = ReaderPrefs.instance.get(_prefKey);
    final book = TafsirBook.values.firstWhere(
      (value) => value.name == saved,
      orElse: () => TafsirBook.ibnKathir,
    );
    await TafsirStore.instance.load(book);
    if (!mounted) return;
    setState(() {
      _book = book;
      _loading = false;
    });
  }

  Future<void> _switch(TafsirBook book) async {
    setState(() {
      _book = book;
      _loading = true;
    });
    await ReaderPrefs.instance.set(_prefKey, book.name);
    await TafsirStore.instance.load(book);
    if (!mounted) return;
    setState(() => _loading = false);
  }

  /// The line under the title: which ayah this is, and whether the source
  /// splits its commentary per ayah at all.
  String _subtitle(SurahInfo surah) {
    final store = TafsirStore.instance;
    final surahNumber = widget.surahNumber;
    final ayahNumber = widget.ayahNumber;
    if (store.isWholeSurah(_book, surahNumber, ayahNumber)) {
      return '${surah.nameArabic} · تعليق السورة كاملة (المصدر مش مقسّم بالآية)';
    }
    if (store.isSharedAyah(_book, surahNumber, ayahNumber)) {
      return '${surah.nameArabic} · آية $ayahNumber '
          '(تعليق بيغطي آيات متجاورة — المصدر مش مقسّمها)';
    }
    return '${surah.nameArabic} · آية $ayahNumber';
  }

  @override
  Widget build(BuildContext context) {
    final store = TafsirStore.instance;
    final text = store.ayah(_book, widget.surahNumber, widget.ayahNumber);
    final loaded = store.text(_book);
    final surah = AppConstants.getSurah(widget.surahNumber);
    final sourceUrl = Uri.parse(
      _book == TafsirBook.ibnKathir
          ? 'https://ar.wikisource.org/wiki/'
              'تفسير_ابن_كثير/سورة_${surah.nameArabic}'
          : 'https://quran.ksu.edu.sa/tafseer/saadi/'
              'sura${widget.surahNumber}-aya${widget.ayahNumber}.html',
    );
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .6,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'التفسير',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _subtitle(surah),
                        style: const TextStyle(fontSize: 13),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  key: const ValueKey('tafsir-close'),
                  tooltip: 'إغلاق',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: SegmentedButton<TafsirBook>(
              key: const ValueKey('tafsir-book-switch'),
              showSelectedIcon: false,
              segments: <ButtonSegment<TafsirBook>>[
                for (final book in TafsirBook.values)
                  ButtonSegment<TafsirBook>(
                    value: book,
                    label: Text(TafsirStore.labels[book]!),
                  ),
              ],
              selected: <TafsirBook>{_book},
              onSelectionChanged: (selection) {
                _switch(selection.first);
              },
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                    child: Text(
                      text ??
                          'مفيش نص لهذه الآية في النسخة المدمجة من التفسير. '
                              'تقدر تفتحها من المصدر.',
                      style: const TextStyle(fontSize: 17, height: 1.9),
                    ),
                  ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    loaded == null
                        ? 'التفسير مش مدمج في النسخة دي'
                        : '${loaded.source} — ${loaded.license}',
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
                TextButton(
                  key: const ValueKey('tafsir-open-source'),
                  onPressed: () => launchUrl(
                    sourceUrl,
                    mode: LaunchMode.externalApplication,
                  ),
                  child: const Text('المصدر'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
