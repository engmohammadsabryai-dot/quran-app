import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../data/datasources/local/tafsir_store.dart';

/// Ibn Kathir's commentary for one ayah, in a sheet that covers a little over
/// half the screen and scrolls on its own.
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
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    TafsirStore.instance.ensureLoaded().whenComplete(() {
      if (mounted) setState(() => _loading = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = TafsirStore.instance;
    final text = store.textFor(widget.surahNumber, widget.ayahNumber);
    final surah = AppConstants.getSurah(widget.surahNumber);
    final sourceUrl = Uri.parse(
      'https://ar.wikisource.org/wiki/'
      'تفسير_ابن_كثير/سورة_${surah.nameArabic}',
    );
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .55,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 8, 6),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'تفسير ابن كثير',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${surah.nameArabic} · آية ${widget.ayahNumber}',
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
                    'المصدر: ويكي مصدر — رخصة ${store.license}',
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
