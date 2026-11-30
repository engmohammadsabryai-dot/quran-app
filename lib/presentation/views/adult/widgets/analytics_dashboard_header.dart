import 'package:flutter/material.dart';
import '../../../../core/utils/compensation_calculator.dart';

class AnalyticsDashboardHeader extends StatelessWidget {
  final AnalyticsSummary analytics;
  final VoidCallback onOpenCompensation;
  const AnalyticsDashboardHeader({
    super.key,
    required this.analytics,
    required this.onOpenCompensation,
  });
  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.all(16),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'إنجازك في الحفظ',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: analytics.totalQuartersMemorized / 240,
            minHeight: 8,
            borderRadius: BorderRadius.circular(8),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 20,
            runSpacing: 16,
            children: [
              _stat(
                'المصحف',
                '${(analytics.totalQuartersMemorized / 240 * 100).toStringAsFixed(1)}%',
              ),
              _stat('الأرباع', '${analytics.totalQuartersMemorized}/240'),
              _stat(
                'الأوراد',
                '${analytics.completedTasks}/${analytics.totalTasks}',
              ),
              _stat('التتابع', '${analytics.activeStreakDays} يوم'),
              _stat('المتأخرات', '${analytics.delayedTasks}'),
            ],
          ),
          if (analytics.delayedTasks > 0)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: OutlinedButton.icon(
                onPressed: onOpenCompensation,
                icon: const Icon(Icons.event_repeat),
                label: const Text('خطة تعويض التأخير'),
              ),
            ),
        ],
      ),
    ),
  );
  Widget _stat(String label, String value) => SizedBox(
    width: 110,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        Text(
          value,
          style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
      ],
    ),
  );
}
