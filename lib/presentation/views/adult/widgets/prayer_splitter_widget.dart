import 'package:flutter/material.dart';
import '../../../../core/utils/prayer_splitter.dart';
import '../../../../domain/models/daily_task.dart';

class PrayerSplitterWidget extends StatelessWidget {
  final DailyTask task;
  final void Function(int, bool) onTogglePrayer;
  const PrayerSplitterWidget({
    super.key,
    required this.task,
    required this.onTogglePrayer,
  });
  @override
  Widget build(BuildContext context) {
    final chunks = PrayerSplitterEngine.splitPortionIntoFivePrayers(
      surahNumber: task.surahNumber,
      surahArabicName: task.surahArabicName,
      fromAyah: task.fromAyah,
      toAyah: task.toAyah,
      completedStatus: [
        task.prayer1FajrDone,
        task.prayer2DhuhrDone,
        task.prayer3AsrDone,
        task.prayer4MaghribDone,
        task.prayer5IshaDone,
      ],
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'تثبيت الورد مع الصلوات الخمس',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        for (var i = 0; i < chunks.length; i++)
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: chunks[i].isCompleted,
            onChanged: (v) => onTogglePrayer(i + 1, v ?? false),
            title: Text(chunks[i].prayerType.arabicName),
            subtitle: Text(
              '${task.surahArabicName} · ${chunks[i].startAyah}–${chunks[i].endAyah}${i == 4 ? ' · مراجعة المقدار كاملًا' : ''}',
            ),
          ),
      ],
    );
  }
}
