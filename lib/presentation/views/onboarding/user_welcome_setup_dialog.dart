import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:just_audio/just_audio.dart';
import 'package:uuid/uuid.dart';
import '../../../core/audio/audio_player_port.dart';
import '../../../core/theme/app_theme.dart';
import '../../../domain/models/user_profile.dart';
import '../../blocs/profile/profile_bloc.dart';
import '../../blocs/profile/profile_event.dart';

class UserWelcomeSetupDialog extends StatefulWidget {
  final UserProfile? existingProfile;
  final VoidCallback onComplete;
  final bool playIntro;
  final AudioPlayerPort? introPlayer;
  const UserWelcomeSetupDialog({
    super.key,
    this.existingProfile,
    required this.onComplete,
    this.playIntro = true,
    this.introPlayer,
  });
  static Future<void> show(
    BuildContext context, {
    UserProfile? existingProfile,
    required VoidCallback onComplete,
  }) => showDialog(
    context: context,
    builder: (_) => Dialog(
      child: UserWelcomeSetupDialog(
        existingProfile: existingProfile,
        playIntro: false,
        onComplete: onComplete,
      ),
    ),
  );
  @override
  State<UserWelcomeSetupDialog> createState() => _UserWelcomeSetupDialogState();
}

class _UserWelcomeSetupDialogState extends State<UserWelcomeSetupDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name, _age;
  AudioPlayerPort? _intro;
  StreamSubscription<PlayerState>? _subscription;
  bool _playing = false, _saving = false;
  String _gender = 'male', _avatar = '📖';
  String? _error;
  static int? parseAge(String value) {
    const arabic = '٠١٢٣٤٥٦٧٨٩';
    for (var i = 0; i < 10; i++) {
      value = value.replaceAll(arabic[i], '$i');
    }
    return int.tryParse(value.trim());
  }

  @override
  void initState() {
    super.initState();
    final profile = widget.existingProfile;
    _name = TextEditingController(text: profile?.name ?? '');
    _age = TextEditingController(text: profile == null ? '' : '${profile.age}');
    _gender = profile?.gender ?? 'male';
    _avatar = ['📖', '🌿', '⭐', '🌸', '🕌', '🌙'].contains(profile?.avatarId)
        ? profile!.avatarId
        : '📖';
    if (widget.playIntro) {
      _intro = widget.introPlayer ?? JustAudioPort(AudioPlayer());
    }
    _subscription = _intro?.playerStateStream.listen((state) {
      if (mounted) {
        setState(
          () => _playing =
              state.playing &&
              state.processingState != ProcessingState.completed,
        );
      }
    });
    if (widget.playIntro) unawaited(_startIntro());
  }

  Future<void> _startIntro() async {
    try {
      await _intro!.load(AudioSource.asset('assets/audio/husary_15_9.mp3'));
      if (!mounted) return;
      unawaited(
        _intro!.play().catchError((Object _) {
          if (mounted) {
            setState(
              () => _error = 'تعذر تشغيل التلاوة الافتتاحية. يمكنك المتابعة.',
            );
          }
        }),
      );
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'تعذر تشغيل التلاوة الافتتاحية. يمكنك المتابعة.',
        );
      }
    }
  }

  Future<void> _toggleIntro() async {
    if (_playing) {
      await _intro?.pause();
    } else {
      if (_intro?.processingState == ProcessingState.completed) {
        await _intro?.seek(Duration.zero);
      }
      unawaited(_intro?.play());
    }
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    await _intro?.stop();
    if (!mounted) return;
    final profile = UserProfile(
      userId: widget.existingProfile?.userId ?? const Uuid().v4(),
      name: _name.text.trim(),
      age: parseAge(_age.text)!,
      gender: _gender,
      avatarId: _avatar,
      isActive: true,
      createdAt: widget.existingProfile?.createdAt ?? DateTime.now(),
    );
    final bloc = context.read<ProfileBloc>();
    if (bloc.state.activeProfile == profile) {
      widget.onComplete();
      return;
    }
    final saved = bloc.stream.firstWhere(
      (s) => s.activeProfile == profile || s.errorMessage != null,
    );
    bloc.add(CreateProfileEvent(profile));
    try {
      final state = await saved.timeout(const Duration(seconds: 20));
      if (state.errorMessage != null) throw StateError(state.errorMessage!);
      if (mounted) widget.onComplete();
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = 'تعذر حفظ الحساب. حاول مرة أخرى.';
        });
      }
    }
  }

  @override
  void dispose() {
    _subscription?.cancel();
    unawaited(_intro?.dispose());
    _name.dispose();
    _age.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Form(
              key: _form,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'بسم الله نبدأ رحلتك',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                      color: AdultColors.primaryGreen,
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    '﴿ إِنَّا نَحْنُ نَزَّلْنَا الذِّكْرَ وَإِنَّا لَهُ لَحَافِظُونَ ﴾',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: 'Amiri',
                      fontSize: 23,
                      height: 1.7,
                    ),
                  ),
                  const Text(
                    'الحجر · 9 — محمود خليل الحصري',
                    textAlign: TextAlign.center,
                  ),
                  if (widget.playIntro)
                    Center(
                      child: IconButton(
                        key: const ValueKey('intro-toggle'),
                        tooltip: _playing
                            ? 'إيقاف التلاوة مؤقتًا'
                            : 'تشغيل التلاوة',
                        onPressed: _toggleIntro,
                        icon: Icon(
                          _playing ? Icons.pause_circle : Icons.play_circle,
                        ),
                        iconSize: 42,
                      ),
                    ),
                  const Divider(height: 28),
                  TextFormField(
                    key: const ValueKey('profile-name'),
                    controller: _name,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'الاسم',
                      border: OutlineInputBorder(),
                    ),
                    maxLength: 60,
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'اكتب الاسم' : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    key: const ValueKey('profile-age'),
                    controller: _age,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'العمر بالسنوات',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      final age = parseAge(v ?? '');
                      return age == null || age < 1 || age > 120
                          ? 'أدخل عمرًا من 1 إلى 120'
                          : null;
                    },
                  ),
                  const SizedBox(height: 12),
                  Text(
                    (parseAge(_age.text) ?? 15) < 15
                        ? 'ستفتح واجهة واحة القرآن للأطفال'
                        : 'ستفتح واجهة الحفظ للكبار',
                    style: const TextStyle(color: AdultColors.primaryGreen),
                  ),
                  const SizedBox(height: 16),
                  const Text('الجنس'),
                  Wrap(
                    spacing: 12,
                    children: [
                      ChoiceChip(
                        label: const Text('ذكر'),
                        selected: _gender == 'male',
                        onSelected: (_) => setState(() => _gender = 'male'),
                      ),
                      ChoiceChip(
                        label: const Text('أنثى'),
                        selected: _gender == 'female',
                        onSelected: (_) => setState(() => _gender = 'female'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text('اختر صورة الحساب'),
                  const SizedBox(height: 2),
                  const Text(
                    'الصورة بتظهر جنب اسمك في قائمة الحسابات.',
                    style: TextStyle(fontSize: 11, color: Color(0xFF6B7A71)),
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final avatar in ['📖', '🌿', '⭐', '🌸', '🕌', '🌙'])
                        ChoiceChip(
                          label: Text(
                            avatar,
                            style: const TextStyle(fontSize: 22),
                          ),
                          selected: _avatar == avatar,
                          onSelected: (_) => setState(() => _avatar = avatar),
                        ),
                    ],
                  ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        _error!,
                        style: const TextStyle(color: Colors.red),
                      ),
                    ),
                  const SizedBox(height: 22),
                  FilledButton(
                    key: const ValueKey('save-profile'),
                    onPressed: _saving ? null : _save,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(_saving ? 'جارٍ الحفظ…' : 'حفظ ومتابعة'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
