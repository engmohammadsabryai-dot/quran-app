import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../blocs/profile/profile_bloc.dart';
import '../../blocs/profile/profile_event.dart';
import '../../blocs/profile/profile_state.dart';
import '../onboarding/user_welcome_setup_dialog.dart';

class ProfileSwitcherSheet extends StatelessWidget {
  const ProfileSwitcherSheet({super.key});
  static Future<void> show(BuildContext context) => showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const ProfileSwitcherSheet(),
  );
  @override
  Widget build(BuildContext context) => SizedBox(
    height: MediaQuery.sizeOf(context).height * .8,
    child: BlocBuilder<ProfileBloc, ProfileState>(
      builder: (context, state) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'الحسابات',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                tooltip: 'إغلاق',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const Text(
            'لكل حساب خطته وتقدمه المحفوظ. يتحدد نمط الواجهة حسب العمر.',
          ),
          const SizedBox(height: 16),
          for (final profile in state.profiles)
            Card(
              child: ListTile(
                leading: CircleAvatar(
                  child: Text(
                    [
                          '📖',
                          '🌿',
                          '⭐',
                          '🌸',
                          '🕌',
                          '🌙',
                        ].contains(profile.avatarId)
                        ? profile.avatarId
                        : (profile.isChild ? '⭐' : '📖'),
                  ),
                ),
                title: Text(
                  profile.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${profile.age} سنة · ${profile.isChild ? 'الأطفال' : 'الكبار'}${profile.isActive ? ' · الحالي' : ''}',
                ),
                onTap: () {
                  context.read<ProfileBloc>().add(
                    SwitchProfileEvent(profile.userId),
                  );
                  Navigator.pop(context);
                },
                trailing: IconButton(
                  tooltip: 'تعديل الحساب',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (routeContext) => Scaffold(
                        appBar: AppBar(title: const Text('تعديل الحساب')),
                        body: UserWelcomeSetupDialog(
                          existingProfile: profile,
                          playIntro: false,
                          onComplete: () => Navigator.pop(routeContext),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 12),
          FilledButton.icon(
            icon: const Icon(Icons.person_add_alt),
            label: const Text('إضافة حساب'),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (routeContext) => Scaffold(
                  appBar: AppBar(title: const Text('حساب جديد')),
                  body: UserWelcomeSetupDialog(
                    playIntro: false,
                    onComplete: () {
                      Navigator.pop(routeContext);
                      Navigator.pop(context);
                    },
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
