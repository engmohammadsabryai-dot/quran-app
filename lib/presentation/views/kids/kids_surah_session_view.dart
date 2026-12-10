import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/datasources/local/kids_garden_data.dart';
import '../../../data/datasources/local/quran_text_data.dart';
import '../../blocs/kids/kids_journey_cubit.dart';
import 'kids_garden_view.dart';

/// One surah: listen, memorise, and finish for a star and a gift.
class KidsSurahSessionView extends StatelessWidget {
  final int surahNumber;
  const KidsSurahSessionView({super.key, required this.surahNumber});

  @override
  Widget build(BuildContext context) {
    final info = AppConstants.getSurah(surahNumber);
    return Scaffold(
      backgroundColor: AdultColors.parchmentBackground,
      appBar: AppBar(
        backgroundColor: AdultColors.parchmentBackground,
        elevation: 0,
        foregroundColor: AdultColors.primaryGreen,
        title: Text(
          'سورة ${info.nameArabic}',
          style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
        ),
      ),
      body: BlocBuilder<KidsJourneyCubit, KidsJourneyState>(
        builder: (context, state) {
          final progress = state.progressFor(surahNumber);
          return Column(
            children: [
              _ProgressStrip(progress: progress, total: info.totalAyahs),
              Expanded(
                child: ListView.builder(
                  padding: const EdgeInsets.fromLTRB(14, 8, 14, 16),
                  itemCount: info.totalAyahs,
                  itemBuilder: (context, index) {
                    final ayah = index + 1;
                    return _AyahTile(
                      surah: surahNumber,
                      ayah: ayah,
                      listened: progress.listened.contains(ayah),
                      memorized: progress.memorized.contains(ayah),
                    );
                  },
                ),
              ),
              _FinishBar(surahNumber: surahNumber, progress: progress),
            ],
          );
        },
      ),
    );
  }
}

class _ProgressStrip extends StatelessWidget {
  final SurahProgress progress;
  final int total;
  const _ProgressStrip({required this.progress, required this.total});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          _Counter(
            label: 'سمعت',
            value: '${progress.listened.length}/$total',
            color: AdultColors.primaryGreen,
          ),
          const SizedBox(width: 8),
          _Counter(
            label: 'حفظت',
            value: '${progress.memorized.length}/$total',
            color: AdultColors.primaryGreen,
          ),
          const SizedBox(width: 8),
          _Counter(
            label: 'نقاط',
            value: '${progress.points}',
            color: AdultColors.goldAccent,
          ),
        ],
      ),
    );
  }
}

class _Counter extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _Counter({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE6DCC2)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: color,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF6B7A71),
            ),
          ),
        ],
      ),
    ),
  );
}

class _AyahTile extends StatelessWidget {
  final int surah;
  final int ayah;
  final bool listened;
  final bool memorized;
  const _AyahTile({
    required this.surah,
    required this.ayah,
    required this.listened,
    required this.memorized,
  });

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<KidsJourneyCubit>();
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: memorized
              ? AdultColors.goldAccent
              : const Color(0xFFE6DCC2),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AdultColors.goldAccent),
                ),
                child: Text(
                  QuranTextData.toArabicDigits(ayah),
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF8A6B12),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  QuranTextData.getAyahText(surah, ayah),
                  textAlign: TextAlign.right,
                  style: const TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 20,
                    height: 1.9,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _Toggle(
                  label: 'سمعت',
                  done: listened,
                  icon: Icons.headphones_rounded,
                  onTap: () => cubit.markListened(surah, ayah),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _Toggle(
                  label: 'حفظت',
                  done: memorized,
                  icon: Icons.psychology_alt_rounded,
                  onTap: () => cubit.markMemorized(surah, ayah),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Toggle extends StatelessWidget {
  final String label;
  final bool done;
  final IconData icon;
  final VoidCallback onTap;
  const _Toggle({
    required this.label,
    required this.done,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: done ? null : onTap,
    borderRadius: BorderRadius.circular(10),
    child: Container(
      padding: const EdgeInsets.symmetric(vertical: 7),
      decoration: BoxDecoration(
        color: done ? const Color(0xFFEDF3EE) : const Color(0xFFFBF7EA),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            done ? Icons.check_circle : icon,
            size: 15,
            color: done ? const Color(0xFF1E7E4E) : const Color(0xFF8A9A90),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: done ? const Color(0xFF1E7E4E) : const Color(0xFF6B7A71),
            ),
          ),
        ],
      ),
    ),
  );
}

class _FinishBar extends StatelessWidget {
  final int surahNumber;
  final SurahProgress progress;
  const _FinishBar({required this.surahNumber, required this.progress});

  @override
  Widget build(BuildContext context) {
    final done = progress.stars > 0;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      decoration: const BoxDecoration(
        color: Color(0xFFFDFBF7),
        border: Border(top: BorderSide(color: Color(0xFFE7D9AE), width: 1.4)),
      ),
      child: FilledButton.icon(
        onPressed: done
            ? null
            : () {
                context.read<KidsJourneyCubit>().finishSurah(surahNumber);
              },
        icon: Icon(done ? Icons.star_rounded : Icons.emoji_events_rounded),
        label: Text(done ? 'السورة خلصت' : 'خلّصت السورة'),
        style: FilledButton.styleFrom(
          backgroundColor: AdultColors.goldAccent,
          foregroundColor: const Color(0xFF3A2C07),
          minimumSize: const Size(0, 48),
        ),
      ),
    );
  }
}

/// The celebration shown when a surah is finished for the first time.
class KidsGiftSheet extends StatelessWidget {
  final int surahNumber;
  const KidsGiftSheet({super.key, required this.surahNumber});

  static Future<void> show(BuildContext context, int surahNumber) {
    return showDialog<void>(
      context: context,
      builder: (_) => KidsGiftSheet(surahNumber: surahNumber),
    );
  }

  @override
  Widget build(BuildContext context) {
    final info = AppConstants.getSurah(surahNumber);
    final gift = KidsGardenCatalog.giftForSurah(surahNumber);
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 22, 20, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.star_rounded,
              size: 46,
              color: AdultColors.goldAccent,
            ),
            const SizedBox(height: 8),
            const Text(
              'مبروك!',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w900,
                color: AdultColors.primaryGreen,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'خلّصت سورة ${info.nameArabic} وخدت نجمة السورة و٥ نقاط.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.8,
                color: Color(0xFF5B6B62),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFFF6F1E4),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                children: [
                  Icon(
                    gardenIcon(gift.id),
                    size: 34,
                    color: AdultColors.primaryGreen,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    gift.name,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w900,
                      color: AdultColors.primaryGreen,
                    ),
                  ),
                  const Text(
                    'هدية السورة — هتفضل في حديقتك',
                    style: TextStyle(fontSize: 11, color: Color(0xFF6B7A71)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              style: FilledButton.styleFrom(
                backgroundColor: AdultColors.goldAccent,
                foregroundColor: const Color(0xFF3A2C07),
                minimumSize: const Size.fromHeight(46),
              ),
              child: const Text('افتح الهدية وروح للحديقة'),
            ),
          ],
        ),
      ),
    );
  }
}
