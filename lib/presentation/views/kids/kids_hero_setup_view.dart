import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/theme/app_theme.dart';
import '../../blocs/kids/kids_journey_cubit.dart';

/// First run of the kids section: pick a name and a hero for the journey.
class KidsHeroSetupView extends StatefulWidget {
  final VoidCallback? onSwitchProfile;
  const KidsHeroSetupView({super.key, this.onSwitchProfile});

  @override
  State<KidsHeroSetupView> createState() => _KidsHeroSetupViewState();
}

class _KidsHeroSetupViewState extends State<KidsHeroSetupView> {
  final TextEditingController _name = TextEditingController();
  String _avatar = 'boy';

  static const List<Map<String, String>> _avatars = <Map<String, String>>[
    {'id': 'boy', 'label': 'ولد'},
    {'id': 'girl', 'label': 'بنت'},
    {'id': 'reader', 'label': 'قارئ صغير'},
  ];

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AdultColors.parchmentBackground,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'اختار بطل رحلتك',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  color: AdultColors.primaryGreen,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'الشخصية دي هي اللي هتمشي على خريطة الرحلة وتقعد في حديقتك.',
                style: TextStyle(fontSize: 12.5, color: Color(0xFF6B7A71)),
              ),
              const SizedBox(height: 18),
              TextField(
                controller: _name,
                textAlign: TextAlign.right,
                decoration: InputDecoration(
                  labelText: 'اسم البطل',
                  hintText: 'اكتب اسم الطفل هنا',
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  for (final avatar in _avatars)
                    _AvatarChoice(
                      id: avatar['id']!,
                      label: avatar['label']!,
                      selected: _avatar == avatar['id'],
                      onTap: () => setState(() => _avatar = avatar['id']!),
                    ),
                ],
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F7F2),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.lock_outline,
                      size: 16,
                      color: Color(0xFF6E8C7C),
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'التقدم والتسجيلات بتتحفظ في فولدر التطبيق على الجهاز بس. مفيش سيرفر ومفيش رفع لأي مكان.',
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.7,
                          color: Color(0xFF4C5C53),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              FilledButton(
                onPressed: () {
                  context.read<KidsJourneyCubit>().addChild(
                    _name.text,
                    avatar: _avatar,
                  );
                },
                style: FilledButton.styleFrom(
                  backgroundColor: AdultColors.primaryGreen,
                  minimumSize: const Size(0, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  'يلا نبدأ الرحلة',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AvatarChoice extends StatelessWidget {
  final String id;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _AvatarChoice({
    required this.id,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  IconData get _icon => switch (id) {
    'girl' => Icons.face_3,
    'reader' => Icons.auto_stories,
    _ => Icons.face_6,
  };

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        width: 104,
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: selected ? Colors.white : const Color(0xFFFBF7EA),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? AdultColors.goldAccent
                : const Color(0xFFE7D9AE),
            width: selected ? 2.4 : 1.2,
          ),
        ),
        child: Column(
          children: [
            Icon(_icon, size: 34, color: AdultColors.primaryGreen),
            const SizedBox(height: 6),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AdultColors.primaryGreen,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
