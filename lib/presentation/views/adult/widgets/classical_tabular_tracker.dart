import 'package:flutter/material.dart';
import '../../../../domain/models/daily_task.dart';
import '../../../../domain/models/mutashabiha_item.dart';

class ClassicalTabularTracker extends StatelessWidget {
  final List<DailyTask> tasks;
  final void Function(DailyTask) onPlayTask, onToggleComplete, onSelectTask;
  final List<MutashabihaItem> mutashabihatList;
  const ClassicalTabularTracker({
    super.key,
    required this.tasks,
    required this.onPlayTask,
    required this.onToggleComplete,
    required this.onSelectTask,
    required this.mutashabihatList,
  });
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'جدول متابعة الأوراد',
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const Text('اسحب الجدول أفقيًا لعرض بقية الأعمدة.'),
        const SizedBox(height: 12),
        PaginatedDataTable(
          showCheckboxColumn: false,
          rowsPerPage: 10,
          availableRowsPerPage: const [10, 20, 30],
          columnSpacing: 20,
          horizontalMargin: 16,
          dataRowMinHeight: 64,
          dataRowMaxHeight: 110,
          columns: const [
            DataColumn(label: Text('اليوم')),
            DataColumn(label: Text('التاريخ')),
            DataColumn(label: Text('المقدار')),
            DataColumn(label: Text('الصلوات')),
            DataColumn(label: Text('الإنجاز')),
            DataColumn(label: Text('التلاوة')),
          ],
          source: _TaskRows(tasks, onPlayTask, onToggleComplete, onSelectTask),
        ),
      ],
    ),
  );
}

class _TaskRows extends DataTableSource {
  final List<DailyTask> tasks;
  final void Function(DailyTask) play, toggle, select;
  _TaskRows(this.tasks, this.play, this.toggle, this.select);
  @override
  DataRow? getRow(int index) {
    if (index >= tasks.length) return null;
    final t = tasks[index];
    return DataRow.byIndex(
      index: index,
      onSelectChanged: (_) => select(t),
      cells: [
        DataCell(Text('${t.dayNumber}')),
        DataCell(
          Text(
            '${t.scheduledDate.day}/${t.scheduledDate.month}/${t.scheduledDate.year}',
          ),
        ),
        DataCell(
          SizedBox(
            width: 210,
            child: Text(
              '${t.surahArabicName} ${t.fromAyah}–${t.toAyah}\n${t.isFridayReview ? 'مراجعة' : t.portionTitle}',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        DataCell(Text('${t.prayerCompletionCount}/5')),
        DataCell(Checkbox(value: t.isCompleted, onChanged: (_) => toggle(t))),
        DataCell(
          IconButton(
            tooltip: 'تلاوة المقدار',
            onPressed: () => play(t),
            icon: const Icon(Icons.play_circle_outline),
          ),
        ),
      ],
    );
  }

  @override
  int get rowCount => tasks.length;
  @override
  bool get isRowCountApproximate => false;
  @override
  int get selectedRowCount => 0;
}
