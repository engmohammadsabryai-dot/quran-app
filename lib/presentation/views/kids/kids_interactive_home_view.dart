import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/datasources/local/kids_garden_data.dart';
import '../../blocs/kids/kids_journey_cubit.dart';
import 'kids_garden_view.dart';
import 'kids_hero_setup_view.dart';
import 'kids_surah_session_view.dart';

/// The kids home: the journey map with the three juz gates, the child's hero
/// standing on the surah they are working on, and the way into the garden.
class KidsInteractiveHomeView extends StatelessWidget {
  final VoidCallback? onSwitchProfile;
  const KidsInteractiveHomeView({super.key, this.onSwitchProfile});

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<KidsJourneyCubit, KidsJourneyState>(
      listenWhen: (a, b) => a.celebratedSurah != b.celebratedSurah,
      listener: (context, state) {
        final surah = state.celebratedSurah;
        if (surah == null) return;
        KidsGiftSheet.show(context, surah);
        context.read<KidsJourneyCubit>().clearCelebration();
      },
      builder: (context, state) {
        if (state.loading) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        if (state.needsSetup) {
          return KidsHeroSetupView(onSwitchProfile: onSwitchProfile);
        }
        return Scaffold(
          backgroundColor: AdultColors.parchmentBackground,
          body: SafeArea(
            child: Column(
              children: [
                _Header(state: state, onSwitchProfile: onSwitchProfile),
                _JourneyProgress(state: state),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    children: [
                      for (final gate in KidsJourney.gates)
                        _GateCard(gate: gate, state: state),
                      const SizedBox(height: 8),
                      _SavedWordsCard(state: state),
                    ],
                  ),
                ),
                _BottomBar(state: state),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Header extends StatelessWidget {
  final KidsJourneyState state;
  final VoidCallback? onSwitchProfile;
  const _Header({required this.state, this.onSwitchProfile});

  @override
  Widget build(BuildContext context) {
    final child = state.child;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Row(
        children: [
          InkWell(
            onTap: onSwitchProfile,
            borderRadius: BorderRadius.circular(12),
            child: const CircleAvatar(
              radius: 18,
              backgroundColor: AdultColors.primaryGreen,
              child: Icon(Icons.child_care, color: Colors.white, size: 20),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'رحلة ${child?.name ?? ''}',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: AdultColors.primaryGreen,
              ),
            ),
          ),
          _Pill(icon: Icons.star_rounded, text: '${state.stars}'),
          const SizedBox(width: 6),
          _Pill(icon: Icons.local_fire_department, text: '${state.streak}'),
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  final IconData icon;
  final String text;
  const _Pill({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: const Color(0xFFE6DCC2)),
    ),
    child: Row(
      children: [
        Icon(icon, size: 15, color: AdultColors.goldAccent),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: AdultColors.primaryGreen,
          ),
        ),
      ],
    ),
  );
}

class _JourneyProgress extends StatelessWidget {
  final KidsJourneyState state;
  const _JourneyProgress({required this.state});

  @override
  Widget build(BuildContext context) {
    var done = 0;
    var total = 0;
    for (final gate in KidsJourney.gates) {
      for (var s = gate.fromSurah; s <= gate.toSurah; s++) {
        total += 1;
        if (state.progressFor(s).stars > 0) done += 1;
      }
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(999),
              child: LinearProgressIndicator(
                value: total == 0 ? 0 : done / total,
                minHeight: 8,
                backgroundColor: const Color(0xFFE8E0CB),
                valueColor: const AlwaysStoppedAnimation<Color>(
                  AdultColors.goldAccent,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Text(
            '$done من $total سورة',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: AdultColors.primaryGreen,
            ),
          ),
        ],
      ),
    );
  }
}

class _GateCard extends StatelessWidget {
  final JourneyGate gate;
  final KidsJourneyState state;
  const _GateCard({required this.gate, required this.state});

  @override
  Widget build(BuildContext context) {
    final unlocked = state.isGateUnlocked(gate);
    final surahs = <int>[
      for (var s = gate.fromSurah; s <= gate.toSurah; s++) s,
    ];
    final current = state.currentSurah;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFDFBF7),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: unlocked ? AdultColors.goldAccent : const Color(0xFFE3DCC9),
          width: 1.4,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
            child: Row(
              children: [
                Icon(
                  unlocked ? Icons.park : Icons.lock_outline,
                  size: 22,
                  color: unlocked
                      ? AdultColors.primaryGreen
                      : const Color(0xFF9AA79F),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    gate.name,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      color: unlocked
                          ? AdultColors.primaryGreen
                          : const Color(0xFF8C9A92),
                    ),
                  ),
                ),
                Text(
                  '${state.starsInGate(gate)} نجمة',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF6B7A71),
                  ),
                ),
              ],
            ),
          ),
          if (!unlocked)
            const Padding(
              padding: EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Text(
                'يفتح بعد ما تخلّص ٣ سور من الجزء اللي قبله',
                style: TextStyle(fontSize: 11, color: Color(0xFF9AA79F)),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final surah in surahs)
                    _SurahChip(
                      surah: surah,
                      progress: state.progressFor(surah),
                      isCurrent: surah == current,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _SurahChip extends StatelessWidget {
  final int surah;
  final SurahProgress progress;
  final bool isCurrent;
  const _SurahChip({
    required this.surah,
    required this.progress,
    required this.isCurrent,
  });

  @override
  Widget build(BuildContext context) {
    final info = AppConstants.getSurah(surah);
    final done = progress.stars > 0;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => KidsSurahSessionView(surahNumber: surah),
        ),
      ),
      child: Container(
        width: 104,
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        decoration: BoxDecoration(
          color: done
              ? AdultColors.goldAccent.withValues(alpha: 0.18)
              : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isCurrent
                ? AdultColors.primaryGreen
                : const Color(0xFFE6DCC2),
            width: isCurrent ? 1.8 : 1,
          ),
        ),
        child: Column(
          children: [
            Text(
              info.nameArabic,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AdultColors.primaryGreen,
              ),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  done ? Icons.star_rounded : Icons.star_border_rounded,
                  size: 13,
                  color: done
                      ? AdultColors.goldAccent
                      : const Color(0xFFC9C2AE),
                ),
                const SizedBox(width: 3),
                Text(
                  '${progress.listened.length}/${info.totalAyahs}',
                  style: const TextStyle(
                    fontSize: 10,
                    color: Color(0xFF6B7A71),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SavedWordsCard extends StatelessWidget {
  final KidsJourneyState state;
  const _SavedWordsCard({required this.state});

  @override
  Widget build(BuildContext context) {
    if (state.data.words.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE6DCC2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.menu_book_rounded,
                size: 18,
                color: AdultColors.primaryGreen,
              ),
              const SizedBox(width: 6),
              Text(
                'كلماتي (${state.data.words.length})',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                  color: AdultColors.primaryGreen,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            state.data.words
                .take(4)
                .map((w) => w.word)
                .join(' · '),
            style: const TextStyle(fontSize: 12, color: Color(0xFF6B7A71)),
          ),
        ],
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  final KidsJourneyState state;
  const _BottomBar({required this.state});

  @override
  Widget build(BuildContext context) {
    final surah = state.currentSurah;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
      decoration: const BoxDecoration(
        color: Color(0xFFFDFBF7),
        border: Border(top: BorderSide(color: Color(0xFFE7D9AE), width: 1.4)),
      ),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => const KidsGardenView(),
                ),
              ),
              icon: const Icon(Icons.park, size: 18),
              label: const Flexible(
                child: Text(
                  'الحديقة',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AdultColors.primaryGreen,
                minimumSize: const Size(0, 46),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 2,
            child: FilledButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => KidsSurahSessionView(surahNumber: surah),
                ),
              ),
              icon: const Icon(Icons.play_arrow_rounded, size: 20),
              label: Flexible(
                child: Text(
                  'كمّل ${AppConstants.getSurah(surah).nameArabic}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
              ),
              style: FilledButton.styleFrom(
                backgroundColor: AdultColors.goldAccent,
                foregroundColor: const Color(0xFF3A2C07),
                minimumSize: const Size(0, 46),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
