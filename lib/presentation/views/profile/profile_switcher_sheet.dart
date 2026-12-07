import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../blocs/profile/profile_bloc.dart';
import '../../blocs/profile/profile_event.dart';
import '../../blocs/profile/profile_state.dart';
import '../onboarding/user_welcome_setup_dialog.dart';
import '../kids/parental_controls.dart';
import '../privacy/privacy_notice.dart';

class ProfileSwitcherSheet extends StatelessWidget {
  const ProfileSwitcherSheet({super.key});
  static Future<void> show(BuildContext context) async {
    if (context.read<ProfileBloc>().state.isKidsMode &&
        !await unlockParentalGate(context)) {
      return;
    }
    if (!context.mounted) return;
    final bloc = context.read<ProfileBloc>();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) =>
          BlocProvider.value(value: bloc, child: const ProfileSwitcherSheet()),
    );
  }

  Future<void> _delete(BuildContext context, String id, String name) async {
    if (!await unlockParentalGate(context) || !context.mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('حذف الملف الشخصي؟'),
        content: Text(
          'سيُحذف ملف «$name» وخطة الحفظ والتقدّم والمكافآت من هذا الجهاز. لا يمكن التراجع.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('حذف نهائي'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await context.read<ProfileBloc>().deleteProfile(id);
      if (context.mounted) Navigator.pop(context);
    } catch (_) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تعذر حذف الملف. حاول مرة أخرى.')),
        );
      }
    }
  }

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
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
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
                    IconButton(
                      tooltip: 'حذف الملف الشخصي',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () =>
                          _delete(context, profile.userId, profile.name),
                    ),
                  ],
                ),
              ),
            ),
          TextButton(
            onPressed: () => showPrivacyNotice(context),
            child: const Text('الخصوصية وحذف البيانات'),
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
