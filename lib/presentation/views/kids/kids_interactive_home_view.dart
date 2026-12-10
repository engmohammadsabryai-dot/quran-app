import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/audio/hybrid_audio_player_service.dart';
import '../../../core/constants/app_constants.dart';
import '../../../data/datasources/local/database.dart';
import '../../../domain/models/daily_task.dart';
import '../../../domain/models/parental_reward.dart';
import '../../blocs/audio/audio_cubit.dart';
import '../../blocs/kids/kids_garden_cubit.dart';
import '../../blocs/plan/plan_bloc.dart';
import '../../blocs/plan/plan_event.dart';
import '../../blocs/plan/plan_state.dart';
import '../../blocs/profile/profile_bloc.dart';
import '../audio/bottom_mini_player.dart';
import '../audio/riwayah_listening_card.dart';
import '../profile/profile_switcher_sheet.dart';
import '../adult/widgets/madani_mushaf_view_widget.dart';
import 'parental_controls.dart';
import 'widgets/bubble_pop_game.dart';
import 'widgets/parental_reward_card.dart';
import 'widgets/quran_garden_tree.dart';
import 'widgets/virtual_mascot_widget.dart';
import '../audio/voice_recording_sheet.dart';

class KidsInteractiveHomeView extends StatefulWidget {
  final VoidCallback? onSwitchProfile;
  const KidsInteractiveHomeView({super.key, this.onSwitchProfile});
  @override
  State<KidsInteractiveHomeView> createState() =>
      _KidsInteractiveHomeViewState();
}

class _KidsInteractiveHomeViewState extends State<KidsInteractiveHomeView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<KidsGardenCubit>().syncTasks(
          context.read<PlanBloc>().state.tasks,
        );
        _useKidsReciter();
      }
    });
  }

  /// The garden flow is built around Al-Minshawi's teacher recording with
  /// children repeating, so kids mode starts on it unless a teacher-style
  /// reciter is already selected.
  void _useKidsReciter() {
    final audio = context.read<AudioCubit>();
    if (audio.state.reciter.isTeacherStyle) return;
    final teacher = AppConstants.availableReciters.firstWhere(
      (r) => r.id == 'minshawi_teacher_kids',
      orElse: () => audio.state.reciter,
    );
    if (teacher.id != audio.state.reciter.id) {
      audio.setRepetitionSettings(reciter: teacher);
    }
  }

  void _playWithReciter(String reciterId, DailyTask task) {
    final audio = context.read<AudioCubit>();
    final reciter = AppConstants.availableReciters.firstWhere(
      (r) => r.id == reciterId,
      orElse: () => audio.state.reciter,
    );
    if (reciter.id != audio.state.reciter.id) {
      audio.setRepetitionSettings(reciter: reciter);
    }
    audio.playTask(task);
  }

  Future<void> _claim(ParentalReward reward) async {
    if (!await unlockParentalGate(context) || !mounted) return;
    try {
      await context.read<AppDatabase>().claimReward(reward.rewardId);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('تم تسجيل استلام المكافأة 🎁')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تأكد من اكتمال هدف المكافأة قبل استلامها.'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<ProfileBloc>().state.activeProfile;
    return Scaffold(
      backgroundColor: KidsColors.softBackground,
      appBar: AppBar(
        title: const Text(
          'واحة القرآن',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          IconButton(
            tooltip: 'مكافآت ولي الأمر',
            icon: const Icon(Icons.lock_outline),
            onPressed: profile == null
                ? null
                : () => showRewardEditor(
                    context,
                    profile.userId,
                    database: context.read<AppDatabase>(),
                  ),
          ),
          IconButton(
            key: const ValueKey('switch-profile'),
            tooltip: 'الحسابات',
            icon: const Icon(Icons.account_circle_outlined),
            onPressed:
                widget.onSwitchProfile ??
                () => ProfileSwitcherSheet.show(context),
          ),
        ],
      ),
      bottomNavigationBar: const SafeArea(
        top: false,
        child: BottomMiniPlayer(isKidsTheme: true),
      ),
      body: BlocConsumer<PlanBloc, PlanState>(
        listener: (context, state) {
          context.read<KidsGardenCubit>().syncTasks(state.tasks);
        },
        builder: (context, plan) => BlocBuilder<KidsGardenCubit, KidsGardenState>(
          builder: (context, garden) {
            final task = plan.todayTask ?? plan.tasks.firstOrNull;
            return SafeArea(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 800),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(bottom: 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(
                            'أهلًا ${profile?.name ?? 'يا بطل'} ⭐',
                            style: const TextStyle(
                              fontSize: 24,
                              fontWeight: FontWeight.bold,
                              color: KidsColors.primaryPurple,
                            ),
                          ),
                        ),
                        VirtualMascotWidget(
                          mascotName: garden.mascotName,
                          emotion: garden.mascotEmotion,
                          speechText: garden.mascotSpeechText,
                          onTap: () =>
                              context.read<KidsGardenCubit>().setMascotName(
                                profile?.name ?? garden.mascotName,
                              ),
                        ),
                        QuranGardenTreeWidget(
                          stage: garden.gardenStage,
                          waterDrops: garden.waterDropsEarned,
                          stars: garden.starsCollected,
                          onWaterTree: () =>
                              context.read<KidsGardenCubit>().waterTree(),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16),
                          child: Text(
                            garden.stageTitle,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        if (plan.isLoading)
                          const Center(child: CircularProgressIndicator()),
                        if (task != null) ...[
                          Card(
                            margin: const EdgeInsets.all(16),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  const Text(
                                    'وردك اليوم',
                                    style: TextStyle(
                                      fontSize: 20,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    '${task.surahArabicName} · الآيات ${task.fromAyah}–${task.toAyah}',
                                  ),
                                  const SizedBox(height: 12),
                                  Wrap(
                                    spacing: 10,
                                    runSpacing: 10,
                                    children: [
                                      FilledButton.icon(
                                        onPressed: () => _playWithReciter(
                                          'husary_muallim',
                                          task,
                                        ),
                                        icon: const Icon(Icons.record_voice_over),
                                        label: const Text('ردّد معايا'),
                                      ),
                                      OutlinedButton.icon(
                                        onPressed: () => _playWithReciter(
                                          'husary_murattal',
                                          task,
                                        ),
                                        icon: const Icon(Icons.headphones),
                                        label: const Text('اسمع بس'),
                                      ),
                                      OutlinedButton.icon(
                                        onPressed: () =>
                                            VoiceRecordingSheet.show(
                                              context,
                                              hint:
                                                  'سجّل تلاوتك للآية وبعدها اسمعها وقارنها بالشيخ.',
                                            ),
                                        icon: const Icon(Icons.mic_none_rounded),
                                        label: const Text('سجّل صوتي'),
                                      ),
                                      OutlinedButton.icon(
                                        onPressed: () =>
                                            context.read<PlanBloc>().add(
                                              ToggleTaskCompletedEvent(task),
                                            ),
                                        icon: Icon(
                                          task.isCompleted
                                              ? Icons.check_circle
                                              : Icons.check_circle_outline,
                                        ),
                                        label: Text(
                                          task.isCompleted
                                              ? 'تم الحفظ · تراجع'
                                              : 'أتممت وردي',
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          ),
                          BlocBuilder<AudioCubit, PlaybackProgressState>(
                            builder: (context, audio) =>
                                audio.reciter.riwayahId != 'hafs'
                                ? RiwayahListeningCard(
                                    surahNumber: task.surahNumber,
                                  )
                                : MadaniMushafViewWidget(
                                    pageNumber: task.pageNumber ?? 1,
                                    surahNumber: task.surahNumber,
                                    fromAyah: task.fromAyah,
                                    toAyah: task.toAyah,
                                    activePlayingAyah:
                                        audio.currentItem?.surahNumber ==
                                            task.surahNumber
                                        ? audio.highlightedAyah
                                        : null,
                                    onAyahTapped: (ayah) => context
                                        .read<AudioCubit>()
                                        .playAyahRange(
                                          surahNumber: task.surahNumber,
                                          surahArabicName: task.surahArabicName,
                                          fromAyah: task.fromAyah,
                                          toAyah: task.toAyah,
                                          startAyah: ayah,
                                        ),
                                  ),
                          ),
                        ],
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: FilledButton.icon(
                            icon: const Icon(Icons.bubble_chart),
                            label: const Padding(
                              padding: EdgeInsets.all(10),
                              child: Text('لعبة ترتيب كلمات الآيات'),
                            ),
                            onPressed: () {
                              context.read<KidsGardenCubit>().startQuiz();
                              BubblePopQuizDialog.show(context);
                            },
                          ),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 16),
                          child: Text(
                            'مكافآت ولي الأمر 🎁',
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        StreamBuilder<List<ParentalReward>>(
                          stream: context
                              .read<AppDatabase>()
                              .watchRewardsForUser(profile?.userId ?? ''),
                          builder: (context, snapshot) => Column(
                            children: [
                              if ((snapshot.data ?? []).isEmpty)
                                const Padding(
                                  padding: EdgeInsets.all(16),
                                  child: Text(
                                    'يمكن لولي الأمر إضافة مكافأة من زر القفل بالأعلى.',
                                  ),
                                ),
                              for (final reward
                                  in snapshot.data ?? <ParentalReward>[])
                                ParentalRewardCard(
                                  reward: reward,
                                  currentQuartersCount:
                                      plan.analytics.totalQuartersMemorized,
                                  currentStreak:
                                      plan.analytics.activeStreakDays,
                                  onClaim: () => _claim(reward),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
