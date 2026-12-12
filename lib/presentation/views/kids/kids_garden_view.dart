import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/datasources/local/kids_garden_data.dart';
import '../../blocs/kids/kids_journey_cubit.dart';

IconData gardenIcon(String id) => switch (id) {
  'swing' => Icons.attractions,
  'bench' => Icons.event_seat,
  'pot' => Icons.local_florist,
  'cat' => Icons.pets,
  'bird' => Icons.flutter_dash,
  'butterfly' => Icons.emoji_nature,
  'star' => Icons.star_rounded,
  'dragon' => Icons.local_fire_department,
  'crown' => Icons.workspace_premium,
  'medal' => Icons.military_tech,
  'slide' => Icons.downhill_skiing,
  'light' => Icons.light_mode,
  _ => Icons.eco,
};

/// The garden: what the child has unlocked, and what the stars can buy next.
class KidsGardenView extends StatelessWidget {
  const KidsGardenView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AdultColors.parchmentBackground,
      appBar: AppBar(
        backgroundColor: AdultColors.parchmentBackground,
        elevation: 0,
        foregroundColor: AdultColors.primaryGreen,
        title: const Text(
          'الحديقة',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 17),
        ),
      ),
      body: BlocBuilder<KidsJourneyCubit, KidsJourneyState>(
        builder: (context, state) {
          final unlocked = state.data.unlockedItems.keys.toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
            children: [
              _GardenScene(unlocked: unlocked, child: state.child),
              const SizedBox(height: 14),
              Row(
                children: [
                  const Text(
                    'عناصر الحديقة',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w900,
                      color: AdultColors.primaryGreen,
                    ),
                  ),
                  const Spacer(),
                  const Icon(
                    Icons.star_rounded,
                    size: 16,
                    color: AdultColors.goldAccent,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${state.availableStars} متاحة',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: AdultColors.primaryGreen,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              GridView.count(
                crossAxisCount: 2,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 1.5,
                children: [
                  for (final item in KidsGardenCatalog.items)
                    _ItemCard(
                      item: item,
                      unlocked: state.data.unlockedItems.containsKey(item.id),
                      affordable: state.availableStars >= item.starCost,
                      onUnlock: () {
                        final ok = context
                            .read<KidsJourneyCubit>()
                            .unlockItem(item.id);
                        if (!ok) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('محتاج نجوم أكتر لفتح العنصر ده'),
                            ),
                          );
                        }
                      },
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _GardenScene extends StatelessWidget {
  final List<String> unlocked;
  final ChildProfile? child;
  const _GardenScene({required this.unlocked, this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 190,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFE9F3E5), Color(0xFFBFDCAF)],
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFD8C89A)),
      ),
      child: Stack(
        children: [
          Positioned(
            left: 12,
            top: 10,
            child: Icon(
              Icons.wb_sunny_rounded,
              color: AdultColors.goldAccent.withValues(alpha: 0.8),
              size: 30,
            ),
          ),
          Positioned(
            right: 12,
            top: 12,
            child: Text(
              '${unlocked.length} عنصر في حديقة ${child?.name ?? ''}',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: AdultColors.primaryGreen,
              ),
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Wrap(
                spacing: 14,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  for (final id in unlocked)
                    Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          gardenIcon(id),
                          size: 26,
                          color: AdultColors.primaryGreen,
                        ),
                        Text(
                          KidsGardenCatalog.byId(id)?.name ?? '',
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF3E5A4C),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ItemCard extends StatelessWidget {
  final GardenItem item;
  final bool unlocked;
  final bool affordable;
  final VoidCallback onUnlock;
  const _ItemCard({
    required this.item,
    required this.unlocked,
    required this.affordable,
    required this.onUnlock,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: unlocked
              ? AdultColors.goldAccent
              : const Color(0xFFE6DCC2),
          width: unlocked ? 1.8 : 1,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            gardenIcon(item.id),
            size: 26,
            color: unlocked
                ? AdultColors.primaryGreen
                : const Color(0xFFA9B3AC),
          ),
          const SizedBox(height: 6),
          Text(
            item.name,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: AdultColors.primaryGreen,
            ),
          ),
          const SizedBox(height: 4),
          if (unlocked)
            const Text(
              'مفتوح',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                color: Color(0xFF1E7E4E),
              ),
            )
          else if (item.isGift)
            const Text(
              'هدية سورة',
              style: TextStyle(fontSize: 10, color: Color(0xFF8A6B12)),
            )
          else
            TextButton(
              onPressed: affordable ? onUnlock : null,
              child: Text(
                '${item.starCost} نجمة',
                style: const TextStyle(fontSize: 10.5),
              ),
            ),
        ],
      ),
    );
  }
}
