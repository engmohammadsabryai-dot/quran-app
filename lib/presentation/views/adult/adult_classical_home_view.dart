import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/audio/hybrid_audio_player_service.dart';
import '../../../core/constants/app_constants.dart';
import '../../../data/datasources/local/quran_text_data.dart';
import '../../../domain/models/daily_task.dart';
import '../../blocs/audio/audio_cubit.dart';
import '../../blocs/mutashabihat/mutashabihat_cubit.dart';
import '../../blocs/plan/plan_bloc.dart';
import '../../blocs/plan/plan_event.dart';
import '../../blocs/plan/plan_state.dart';
import '../audio/bottom_mini_player.dart';
import '../audio/riwayah_listening_card.dart';
import '../profile/profile_switcher_sheet.dart';
import 'widgets/analytics_dashboard_header.dart';
import 'widgets/classical_tabular_tracker.dart';
import 'widgets/delay_compensation_dialog.dart';
import 'widgets/madani_mushaf_view_widget.dart';
import 'widgets/mutashabiha_badge_and_modal.dart';
import 'widgets/prayer_splitter_widget.dart';
import 'widgets/quran_range_selector_widget.dart';
import 'widgets/quran_search_dialog.dart';
import 'widgets/repetition_controller_card.dart';

class AdultClassicalHomeView extends StatefulWidget {
  final VoidCallback? onSwitchProfile;
  const AdultClassicalHomeView({super.key, this.onSwitchProfile});
  @override
  State<AdultClassicalHomeView> createState() => _AdultClassicalHomeViewState();
}

class _AdultClassicalHomeViewState extends State<AdultClassicalHomeView> {
  int _surah = 2, _page = 2, _from = 1, _to = 5;
  String _system = 'page';
  List<MadaniPageInfo> _displayed = [];
  List<MadaniPageInfo> get _visible => _displayed.isNotEmpty
      ? _displayed
      : [
          MadaniPageInfo(
            pageNumber: _page,
            surahNumber: _surah,
            surahArabicName: AppConstants.getSurah(_surah).nameArabic,
            startAyah: _from,
            endAyah: _to,
            juzNumber: 1,
            hizbNumber: 1,
            rubNumber: 1,
          ),
        ];
  String? _selectedId;
  bool _synced = false;
  void _select(DailyTask task) {
    _displayed = [];
    _selectedId = task.taskId;
    _surah = task.surahNumber;
    _from = task.fromAyah;
    _to = task.toAyah;
    _page = QuranTextData.getAyahInfo(_surah, _from).pageNumber;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text(
        'مصحف الحفظ والورد',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      actions: [
        IconButton(
          key: const ValueKey('quran-search-button'),
          tooltip: 'البحث في القرآن الكريم',
          icon: const Icon(Icons.search_rounded),
          onPressed: () {
            QuranSearchDialog.show(
              context,
              onSelectVerse: (surahNumber, ayahNumber, pageNumber) {
                final audio = context.read<AudioCubit>();
                if (audio.state.reciter.riwayahId != 'hafs') {
                  audio.stop();
                  audio.setRepetitionSettings(
                    reciter: AppConstants.getRecitersForRiwayah('hafs').first,
                  );
                }
                setState(() {
                  _displayed = [];
                  _surah = surahNumber;
                  _from = ayahNumber;
                  _to = ayahNumber;
                  _page = QuranTextData.getAyahInfo(
                    surahNumber,
                    ayahNumber,
                  ).pageNumber;
                });
              },
            );
          },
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
    bottomNavigationBar: const SafeArea(top: false, child: BottomMiniPlayer()),
    body: BlocConsumer<PlanBloc, PlanState>(
      listener: (context, state) {
        final message = state.errorMessage ?? state.compensationMessage;
        if (message != null) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(message)));
        }
      },
      builder: (context, plan) {
        if (plan.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }
        final task =
            plan.tasks.where((t) => t.taskId == _selectedId).firstOrNull ??
            plan.todayTask;
        if (!_synced && task != null) {
          _synced = true;
          _select(task);
        }
        final matches = context
            .watch<MutashabihatCubit>()
            .state
            .items
            .where(
              (m) => _visible.any(
                (part) =>
                    m.isInRange(part.surahNumber, part.startAyah, part.endAyah),
              ),
            )
            .toList();
        final audio = context.watch<AudioCubit>().state;
        final info = AppConstants.getSurah(_surah);
        return SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1000),
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (plan.activePlan != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                        child: Text(
                          plan.activePlan!.name,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                      child: SegmentedButton<PlaybackMode>(
                        key: const ValueKey('playback-mode-switch'),
                        segments: const [
                          ButtonSegment<PlaybackMode>(
                            value: PlaybackMode.hifz,
                            label: Text('وضع الحفظ'),
                            icon: Icon(Icons.repeat_rounded),
                          ),
                          ButtonSegment<PlaybackMode>(
                            value: PlaybackMode.tilawa,
                            label: Text('وضع التلاوة'),
                            icon: Icon(Icons.play_circle_outline),
                          ),
                        ],
                        selected: {audio.mode},
                        onSelectionChanged: (selection) => context
                            .read<AudioCubit>()
                            .setPlaybackMode(selection.first),
                      ),
                    ),
                    QuranRangeSelectorWidget(
                      selectedSegments: _displayed,
                      onSegmentsChanged: (parts) =>
                          setState(() => _displayed = parts),
                      selectedSurah: _surah,
                      selectedPage: _page,
                      fromAyah: _from,
                      toAyah: _to,
                      memorizationSystem: _system,
                      onRangeChanged:
                          ({
                            required int surahNumber,
                            required String surahArabicName,
                            required int fromAyah,
                            required int toAyah,
                            required int pageNumber,
                            required String system,
                          }) {
                            setState(() {
                              _surah = surahNumber;
                              _page = pageNumber;
                              _from = fromAyah;
                              _to = toAyah;
                              _system = system;
                            });
                          },
                    ),
                    if (audio.reciter.riwayahId != 'hafs')
                      HafsTextNote(
                        riwayahName: AppConstants.getRiwayah(
                          audio.reciter.riwayahId,
                        ).nameArabic,
                      ),
                    MadaniMushafViewWidget(
                        portions: _visible,
                        pageNumber: _page,
                        surahNumber: _surah,
                        fromAyah: _from,
                        toAyah: _to,
                        activePlayingSurah: audio.currentItem?.surahNumber,
                        activePlayingAyah: audio.highlightedAyah,
                        onAyahTapped: (ayah) =>
                            context.read<AudioCubit>().playSegments(
                              _visible,
                              startSurah: _surah,
                              startAyah: ayah,
                            ),
                        onVerseTapped: (surah, ayah) {
                          if (_visible.any(
                            (p) =>
                                p.surahNumber == surah &&
                                ayah >= p.startAyah &&
                                ayah <= p.endAyah,
                          )) {
                            context.read<AudioCubit>().playSegments(
                              _visible,
                              startSurah: surah,
                              startAyah: ayah,
                            );
                          } else {
                            setState(() {
                              _displayed = [];
                              _surah = surah;
                              _from = ayah;
                              _to = ayah;
                              _page = QuranTextData.getAyahInfo(
                                surah,
                                ayah,
                              ).pageNumber;
                            });
                            context.read<AudioCubit>().playAyahRange(
                              surahNumber: surah,
                              surahArabicName: AppConstants.getSurah(
                                surah,
                              ).nameArabic,
                              fromAyah: ayah,
                              toAyah: ayah,
                            );
                          }
                        },
                      ),
                    if (audio.reciter.riwayahId != 'hafs')
                      RiwayahListeningCard(surahNumber: _surah),
                    if (matches.isNotEmpty)
                      Card(
                        margin: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 8,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                'تنبيهات المتشابهات',
                                style: TextStyle(fontWeight: FontWeight.bold),
                              ),
                              for (final match in matches)
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: const Icon(Icons.compare_arrows),
                                  title: Text(
                                    '${match.surah1Name} ${match.ayah1} ↔ ${match.surah2Name} ${match.ayah2}',
                                  ),
                                  subtitle: Text(match.category),
                                  onTap: () => MutashabihaComparisonModal.show(
                                    context,
                                    match,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    RepetitionControllerCard(
                      audioState: audio,
                      surahNumber: _surah,
                      surahArabicName: info.nameArabic,
                      fromAyah: _from,
                      toAyah: _to,
                      onPlayRange: () {
                        final cubit = context.read<AudioCubit>();
                        if (audio.mode == PlaybackMode.tilawa) {
                          cubit.playSurahContinuously(_surah);
                        } else {
                          cubit.playSegments(_visible);
                        }
                      },
                      onTogglePlayPause: () =>
                          context.read<AudioCubit>().togglePlayPause(),
                      onSkipNext: () => context.read<AudioCubit>().skipNext(),
                      onSkipPrevious: () =>
                          context.read<AudioCubit>().skipPrevious(),
                      onSetAyahRepeats: (v) => context
                          .read<AudioCubit>()
                          .setRepetitionSettings(ayahRepeats: v),
                      onSetPortionCycles: (v) => context
                          .read<AudioCubit>()
                          .setRepetitionSettings(portionCycles: v),
                      onSetIntervalDelay: (v) => context
                          .read<AudioCubit>()
                          .setRepetitionSettings(intervalDelay: v),
                      onReciterChanged: (v) => context
                          .read<AudioCubit>()
                          .setRepetitionSettings(reciter: v),
                    ),
                    if (task != null)
                      Card(
                        margin: const EdgeInsets.all(16),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text(
                                'متابعة ورد الخطة',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(task.portionTitle),
                              CheckboxListTile(
                                contentPadding: EdgeInsets.zero,
                                title: const Text('أتممت حفظ هذا المقدار'),
                                value: task.isCompleted,
                                onChanged: (_) => context.read<PlanBloc>().add(
                                  ToggleTaskCompletedEvent(task),
                                ),
                              ),
                              PrayerSplitterWidget(
                                task: task,
                                onTogglePrayer: (index, done) =>
                                    context.read<PlanBloc>().add(
                                      TogglePrayerCheckoffEvent(
                                        taskId: task.taskId,
                                        prayerIndex: index,
                                        isCompleted: done,
                                      ),
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    AnalyticsDashboardHeader(
                      analytics: plan.analytics,
                      onOpenCompensation: () => DelayCompensationDialog.show(
                        context,
                        delayedCount: plan.delayedTasks.length,
                        onApply: (strategy, days) =>
                            context.read<PlanBloc>().add(
                              ApplyCompensationStrategyEvent(
                                strategy: strategy,
                                shiftDays: days,
                              ),
                            ),
                      ),
                    ),
                    ClassicalTabularTracker(
                      tasks: plan.tasks,
                      mutashabihatList: context
                          .read<MutashabihatCubit>()
                          .state
                          .items,
                      onSelectTask: (t) => setState(() => _select(t)),
                      onPlayTask: (t) {
                        setState(() => _select(t));
                        context.read<AudioCubit>().playTask(t);
                      },
                      onToggleComplete: (t) => context.read<PlanBloc>().add(
                        ToggleTaskCompletedEvent(t),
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
  );
}

/// Shown above the ayah text whenever the chosen reading has no verified text
/// of its own: the written text stays Hafs, the audio follows the reading.
class HafsTextNote extends StatelessWidget {
  final String riwayahName;
  const HafsTextNote({super.key, required this.riwayahName});
  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('hafs-text-note'),
    margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.secondaryContainer,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(Icons.info_outline, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            'النص المكتوب هنا لرواية حفص عن عاصم. التلاوة الصوتية '
            'برواية $riwayahName زي ما اخترتها.',
            style: const TextStyle(fontSize: 13, height: 1.4),
          ),
        ),
      ],
    ),
  );
}
