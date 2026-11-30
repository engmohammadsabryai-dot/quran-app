import '../../data/datasources/local/quran_text_data.dart';
import '../../domain/models/daily_task.dart';

/// Count a quarter only after all its verses, including every surah segment,
/// have been completed. Reviews and overlapping tasks cannot inflate totals.
int countMemorizedQuarters(List<DailyTask> tasks) {
  final verses = <String>{};
  for (final task in tasks.where((t) => t.isCompleted && !t.isFridayReview)) {
    for (var ayah = task.fromAyah; ayah <= task.toAyah; ayah++) {
      verses.add('${task.surahNumber}:$ayah');
    }
  }
  var count = 0;
  for (var q = 1; q <= 240; q++) {
    final complete = QuranTextData.getQuarterSegments(q).every((part) {
      for (var a = part.startAyah; a <= part.endAyah; a++) {
        if (!verses.contains('${part.surahNumber}:$a')) return false;
      }
      return true;
    });
    if (complete) count++;
  }
  return count;
}
