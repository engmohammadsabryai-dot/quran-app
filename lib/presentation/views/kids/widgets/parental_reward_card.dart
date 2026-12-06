import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../domain/models/parental_reward.dart';

class ParentalRewardCard extends StatelessWidget {
  final ParentalReward reward;
  final int currentQuartersCount;
  final int currentStreak;
  final VoidCallback onClaim;

  const ParentalRewardCard({
    super.key,
    required this.reward,
    required this.currentQuartersCount,
    this.currentStreak = 0,
    required this.onClaim,
  });

  @override
  Widget build(BuildContext context) {
    final progress = reward.targetQuarterMilestone <= 0
        ? 1.0
        : (currentQuartersCount / reward.targetQuarterMilestone).clamp(
            0.0,
            1.0,
          );
    final isMilestoneReached =
        currentQuartersCount >= reward.targetQuarterMilestone &&
        currentStreak >= reward.targetStreakMilestone;

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: reward.isClaimed
              ? Colors.grey.shade300
              : isMilestoneReached
              ? KidsColors.sunnyOrange
              : const Color(0xFFE2D4F0),
          width: isMilestoneReached ? 2 : 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: (isMilestoneReached ? KidsColors.sunnyOrange : Colors.black)
                .withValues(alpha: 0.06),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: isMilestoneReached
                      ? KidsColors.sunnyOrange.withValues(alpha: 0.15)
                      : Colors.grey.shade100,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    reward.isClaimed
                        ? '🎁'
                        : isMilestoneReached
                        ? '🏆'
                        : '🔒',
                    style: const TextStyle(fontSize: 22),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reward.title,
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontFamilyFallback: ['NotoEmoji'],
                        fontSize: 14.5,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                    Text(
                      reward.description,
                      style: TextStyle(
                        fontFamily: 'Cairo',
                        fontFamilyFallback: const ['NotoEmoji'],
                        fontSize: 12,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              if (reward.isClaimed)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.green.shade300),
                  ),
                  child: Text(
                    'تم استلام الجائزة 🎉',
                    style: TextStyle(
                      fontFamily: 'Cairo',
                      fontFamilyFallback: const ['NotoEmoji'],
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Colors.green.shade800,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),

          // Milestone Progress Bar
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 8,
            runSpacing: 4,
            children: [
              Text(
                reward.targetStreakMilestone > 0
                    ? 'الهدف: حفظ ${reward.targetQuarterMilestone} أرباع · تتابع ${reward.targetStreakMilestone} يوم'
                    : 'الهدف: حفظ ${reward.targetQuarterMilestone} أرباع',
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontFamilyFallback: ['NotoEmoji'],
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: KidsColors.primaryPurple,
                ),
              ),
              Text(
                reward.targetStreakMilestone > 0
                    ? '$currentQuartersCount/${reward.targetQuarterMilestone} ربع · $currentStreak/${reward.targetStreakMilestone} يوم'
                    : '$currentQuartersCount / ${reward.targetQuarterMilestone}',
                style: const TextStyle(
                  fontFamily: 'Cairo',
                  fontFamilyFallback: ['NotoEmoji'],
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E293B),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: Colors.grey.shade100,
              valueColor: AlwaysStoppedAnimation<Color>(
                isMilestoneReached
                    ? KidsColors.grassGreen
                    : KidsColors.sunnyOrange,
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Action button
          if (isMilestoneReached && !reward.isClaimed) ...[
            ElevatedButton(
              onPressed: onClaim,
              style: ElevatedButton.styleFrom(
                backgroundColor: KidsColors.sunnyOrange,
                padding: const EdgeInsets.symmetric(vertical: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              child: const Text(
                'فتح واستلام الجائزة مع الوالدين! 🎉',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontFamilyFallback: ['NotoEmoji'],
                  fontSize: 13.5,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
