import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';

/// The sheet a child sees after finishing a surah.
class KidsGiftSheet extends StatelessWidget {
  final int surahNumber;
  const KidsGiftSheet({super.key, required this.surahNumber});

  static Future<void> show(BuildContext context, int surahNumber) =>
      showModalBottomSheet<void>(
        context: context,
        backgroundColor: Colors.transparent,
        builder: (_) => KidsGiftSheet(surahNumber: surahNumber),
      );

  @override
  Widget build(BuildContext context) {
    final name = AppConstants.getSurah(surahNumber).nameArabic;
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 26),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.card_giftcard_rounded,
            size: 40,
            color: AdultColors.goldAccent,
          ),
          const SizedBox(height: 10),
          const Text(
            'مبروك!',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w900,
              color: AdultColors.primaryGreen,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'خلّصت سورة $name وخدت نجمة.',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: Color(0xFF6B7A71)),
          ),
          const SizedBox(height: 14),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            style: FilledButton.styleFrom(
              backgroundColor: AdultColors.goldAccent,
              foregroundColor: const Color(0xFF3A2C07),
              minimumSize: const Size.fromHeight(48),
            ),
            child: const Text('تمام'),
          ),
        ],
      ),
    );
  }
}
