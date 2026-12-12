import 'package:flutter/material.dart';

/// Lists where every recitation in the app comes from, so a parent or a store
/// reviewer can trace each audio source.
class AudioSourcesDialog extends StatelessWidget {
  const AudioSourcesDialog({super.key});

  static Future<void> show(BuildContext context) => showDialog<void>(
    context: context,
    builder: (_) => const AudioSourcesDialog(),
  );

  static const List<({String title, String detail})> _sources = [
    (
      title: 'النص القرآني',
      detail:
          'مصحف حفص العثماني المرفق داخل التطبيق، مع فهرس تنزيل وملفات الصفحات.',
    ),
    (
      title: 'الشيخ محمود خليل الحصري (المصحف المعلم)',
      detail:
          'Quran Foundation API — quran.com، تسجيل رقم 12، بموجب شروط المطوّرين المنشورة.',
    ),
    (
      title: 'الشيخ محمود خليل الحصري (مرتل)',
      detail: 'everyayah.com وmp3quran.net — بثّ مباشر من المصدر.',
    ),
    (
      title: 'الشيخ محمد صديق المنشاوي (مرتل ومع الأطفال)',
      detail: 'everyayah.com وmp3quran.net — بثّ مباشر من المصدر.',
    ),
    (
      title: 'باقي القرّاء والروايات',
      detail: 'everyayah.com وmp3quran.net — بثّ مباشر من المصدر.',
    ),
    (
      title: 'ملفات صوتية داخل التطبيق',
      detail:
          'فاتحة لبعض القرّاء، وتوقيتات العزازي المولّدة — مرفقة جوه التطبيق وتشتغل أوفلاين.',
    ),
  ];

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('مصادر التلاوات'),
    content: SizedBox(
      width: 420,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'التلاوات تُبثّ من مصادرها ولا يُعاد توزيعها. المصادر:',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            for (final source in _sources) ...[
              Text(
                source.title,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 2),
              Text(source.detail, style: const TextStyle(fontSize: 13)),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('تم'),
      ),
    ],
  );
}
