import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/audio/hybrid_audio_player_service.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/ayah_share.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/datasources/local/bookmark_store.dart';
import '../../../data/datasources/local/quran_text_data.dart';
import '../../../domain/models/daily_task.dart';
import '../../blocs/audio/audio_cubit.dart';
import '../../blocs/mutashabihat/mutashabihat_cubit.dart';
import '../../blocs/plan/plan_bloc.dart';
import '../../blocs/plan/plan_event.dart';
import '../../blocs/plan/plan_state.dart';
import '../audio/bottom_mini_player.dart';
import '../audio/riwayah_listening_card.dart';
import '../audio/voice_recording_sheet.dart';
import '../about_view.dart';
import '../sources_view.dart';
import '../profile/profile_switcher_sheet.dart';
import 'widgets/analytics_dashboard_header.dart';
import 'widgets/bookmarks_sheet.dart';
import 'widgets/classical_tabular_tracker.dart';
import 'widgets/delay_compensation_dialog.dart';
import 'widgets/madani_mushaf_view_widget.dart';
import 'widgets/mutashabiha_badge_and_modal.dart';
import 'widgets/prayer_splitter_widget.dart';
import 'widgets/quran_range_selector_widget.dart';
import 'widgets/quran_search_dialog.dart';
import 'widgets/range_repetition_sheet.dart';
import 'widgets/repetition_controller_card.dart';
import 'widgets/tafsir_sheet.dart';

class _ListeningOptionsCard extends StatelessWidget {
  final bool followAudio;
  final ValueChanged<bool> onFollowAudioChanged;
  final bool continuous;
  final ValueChanged<bool> onContinuousChanged;
  const _ListeningOptionsCard({
    required this.followAudio,
    required this.onFollowAudioChanged,
    required this.continuous,
    required this.onContinuousChanged,
  });

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
    padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFE6DCC2)),
    ),
    child: Column(
      children: [
        _SwitchRow(
          key: const ValueKey('follow-audio-switch'),
          title: 'تتبّع الآية مع الصوت',
          subtitle: 'الآية والصفحة بيتحركوا لوحدهم مع التلاوة',
          value: followAudio,
          onChanged: onFollowAudioChanged,
        ),
        const Divider(height: 1),
        _SwitchRow(
          key: const ValueKey('continuous-recitation-switch'),
          title: 'تلاوة متتالية',
          subtitle: 'يكمّل المصحف كله ويرجع للفاتحة',
          value: continuous,
          onChanged: onContinuousChanged,
        ),
      ],
    ),
  );
}

class _SwitchRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;
  const _SwitchRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
            ),
            Text(
              subtitle,
              style: const TextStyle(fontSize: 11, color: Color(0xFF6B7A71)),
            ),
          ],
        ),
      ),
      Switch(value: value, onChanged: onChanged),
    ],
  );
}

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
  bool _followAudio = true;
  String? _followedKey;
  AudioCubit? _audio;
  StreamSubscription<PlaybackProgressState>? _audioSub;

  @override
  void initState() {
    super.initState();
    unawaited(BookmarkStore.instance.init());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _audio = context.read<AudioCubit>();
    _audioSub ??= _audio!.stream.listen(_onAudioState);
  }

  @override
  void dispose() {
    _audioSub?.cancel();
    super.dispose();
  }

  /// Keep the page and the highlighted ayah on whatever is being recited:
  /// the ayah advances by itself and the page turns at the end of a page.
  void _onAudioState(PlaybackProgressState audio) {
    if (!mounted) return;
    if (!_followAudio && !context.read<AudioCubit>().continuous) return;
    final item = audio.currentItem;
    if (item == null || item.isWholeSurah || !audio.isPlaying) return;
    // Follow only a real move of the recitation: a manual selection must not be
    // pulled back by a repeated state for the same ayah.
    final key = '${item.surahNumber}:${item.ayahNumber}';
    if (key == _followedKey) return;
    _followedKey = key;
    final page = QuranTextData.getAyahInfo(item.surahNumber, item.ayahNumber)
        .pageNumber;
    if (page == _page &&
        item.surahNumber == _surah &&
        item.ayahNumber == _from) {
      return;
    }
    final segments = QuranTextData.getPageSegments(page);
    final onPage = segments.where(
      (p) =>
          p.surahNumber == item.surahNumber &&
          item.ayahNumber >= p.startAyah &&
          item.ayahNumber <= p.endAyah,
    );
    setState(() {
      _displayed = segments;
      _page = page;
      _surah = item.surahNumber;
      if (onPage.isNotEmpty) {
        _from = onPage.first.startAyah;
        _to = onPage.first.endAyah;
      } else {
        _from = item.ayahNumber;
        _to = item.ayahNumber;
      }
    });
  }
  void _select(DailyTask task) {
    _displayed = [];
    _selectedId = task.taskId;
    _surah = task.surahNumber;
    _from = task.fromAyah;
    _to = task.toAyah;
    _page = QuranTextData.getAyahInfo(_surah, _from).pageNumber;
  }

  void _onMenuSelected(_HomeAction action) {
    switch (action) {
      case _HomeAction.search:
        _openSearch();
        return;
      case _HomeAction.bookmarks:
        _openBookmarks();
        return;
      case _HomeAction.share:
        _shareAyah();
        return;
      case _HomeAction.range:
        _openRangeRepetition();
        return;
      case _HomeAction.tafsir:
        TafsirSheet.show(
          context,
          surahNumber: _surah,
          ayahNumber: _from,
        );
        return;
      case _HomeAction.record:
        VoiceRecordingSheet.show(context);
        return;
      case _HomeAction.sources:
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const SourcesView()),
        );
        return;
      case _HomeAction.about:
        Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const AboutView()),
        );
        return;
    }
  }

  void _openSearch() {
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
          _page = QuranTextData.getAyahInfo(surahNumber, ayahNumber).pageNumber;
        });
      },
    );
  }

  Future<void> _shareAyah() async {
    final surah = AppConstants.getSurah(_surah);
    final payload = ayahSharePayload(
      surahNumber: _surah,
      surahName: surah.nameArabic,
      ayahNumber: _from,
      ayahText: QuranTextData.getAyahImlaeyText(_surah, _from),
    );
    await Clipboard.setData(ClipboardData(text: payload));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('الآية واللينك اتنسخوا'),
        duration: Duration(seconds: 2),
      ),
    );
    await SharePlus.instance.share(ShareParams(text: payload));
  }

  Future<void> _openRangeRepetition() async {
    final audio = context.read<AudioCubit>();
    final config = await RangeRepetitionSheet.show(
      context,
      surahNumber: _surah,
      fromAyah: _from,
      toAyah: _to,
      repeats: 3,
      waitSeconds: 2,
    );
    if (config == null || !mounted) return;
    final info = QuranTextData.getAyahInfo(config.surahNumber, config.fromAyah);
    final surah = AppConstants.getSurah(config.surahNumber);
    setState(() {
      _displayed = <MadaniPageInfo>[
        MadaniPageInfo(
          pageNumber: info.pageNumber,
          surahNumber: config.surahNumber,
          surahArabicName: surah.nameArabic,
          startAyah: config.fromAyah,
          endAyah: config.toAyah,
          juzNumber: info.juzNumber,
          hizbNumber: info.hizbNumber,
          rubNumber: info.rubNumber,
        ),
      ];
      _surah = config.surahNumber;
      _from = config.fromAyah;
      _to = config.toAyah;
      _page = info.pageNumber;
    });
    audio.setContinuous(false);
    audio.setRepetitionSettings(
      ayahRepeats: config.repeats,
      intervalDelay: config.waitSeconds,
      portionCycles: 1,
    );
    await audio.playSegments(_visible);
  }

  void _openBookmarks() {
    BookmarksSheet.show(
      context,
      onSelect: (bookmark) {
        final audio = context.read<AudioCubit>();
        if (audio.state.reciter.riwayahId != 'hafs') {
          audio.stop();
          audio.setRepetitionSettings(
            reciter: AppConstants.getRecitersForRiwayah('hafs').first,
          );
        }
        setState(() {
          _displayed = [];
          _surah = bookmark.surahNumber;
          _from = bookmark.ayahNumber;
          _to = bookmark.ayahNumber;
          _page = bookmark.page;
        });
      },
    );
  }

  Future<void> _toggleBookmark() async {
    final messenger = ScaffoldMessenger.of(context);
    final added = await BookmarkStore.instance.toggle(
      page: _page,
      surahNumber: _surah,
      ayahNumber: _from,
    );
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          added ? 'الصفحة اتحفظت في العلامات' : 'العلامة اتشالت',
        ),
        duration: const Duration(seconds: 2),
      ),
    );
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
        ValueListenableBuilder<List<QuranBookmark>>(
          valueListenable: BookmarkStore.instance.bookmarks,
          builder: (context, _, __) {
            final saved = BookmarkStore.instance.hasPage(_page);
            return IconButton(
              key: const ValueKey('bookmark-toggle'),
              tooltip: saved ? 'شيل العلامة' : 'علّم الصفحة',
              icon: Icon(
                saved
                    ? Icons.bookmark_rounded
                    : Icons.bookmark_border_rounded,
              ),
              onPressed: _toggleBookmark,
            );
          },
        ),
        PopupMenuButton<_HomeAction>(
          key: const ValueKey('home-menu-button'),
          tooltip: 'المزيد',
          icon: const Icon(Icons.more_vert_rounded),
          onSelected: _onMenuSelected,
          itemBuilder: (context) => const <PopupMenuEntry<_HomeAction>>[
            PopupMenuItem<_HomeAction>(
              key: ValueKey('menu-search'),
              value: _HomeAction.search,
              child: _MenuRow(icon: Icons.search_rounded, label: 'البحث في القرآن'),
            ),
            PopupMenuItem<_HomeAction>(
              key: ValueKey('menu-bookmarks'),
              value: _HomeAction.bookmarks,
              child: _MenuRow(
                icon: Icons.bookmarks_outlined,
                label: 'العلامات',
              ),
            ),
            PopupMenuItem<_HomeAction>(
              key: ValueKey('menu-share'),
              value: _HomeAction.share,
              child: _MenuRow(
                icon: Icons.ios_share_rounded,
                label: 'نسخ ومشاركة الآية',
              ),
            ),
            PopupMenuItem<_HomeAction>(
              key: ValueKey('menu-range'),
              value: _HomeAction.range,
              child: _MenuRow(
                icon: Icons.repeat_rounded,
                label: 'تكرار بنطاق',
              ),
            ),
            PopupMenuItem<_HomeAction>(
              key: ValueKey('menu-tafsir'),
              value: _HomeAction.tafsir,
              child: _MenuRow(
                icon: Icons.menu_book_outlined,
                label: 'تفسير الآية',
              ),
            ),
            PopupMenuItem<_HomeAction>(
              key: ValueKey('menu-record'),
              value: _HomeAction.record,
              child: _MenuRow(icon: Icons.mic_none_rounded, label: 'سجّل تلاوتك'),
            ),
            PopupMenuDivider(),
            PopupMenuItem<_HomeAction>(
              key: ValueKey('menu-sources'),
              value: _HomeAction.sources,
              child: _MenuRow(
                icon: Icons.info_outline_rounded,
                label: 'المصادر والخصوصية',
              ),
            ),
            PopupMenuItem<_HomeAction>(
              key: ValueKey('menu-about'),
              value: _HomeAction.about,
              child: _MenuRow(
                icon: Icons.person_outline_rounded,
                label: 'عن التطبيق',
              ),
            ),
          ],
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
                            decoration: TextDecoration.none,
                            decorationColor: Colors.transparent,
                          ),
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
                      RiwayahListeningCard(surahNumber: _surah)
                    else ...[
                      _ListeningOptionsCard(
                        followAudio: _followAudio,
                        onFollowAudioChanged: (value) =>
                            setState(() => _followAudio = value),
                        continuous: context.watch<AudioCubit>().continuous,
                        onContinuousChanged: (value) =>
                            context.read<AudioCubit>().setContinuous(value),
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
                    ],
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
                    if (!context.watch<AudioCubit>().continuous)
                      RepetitionControllerCard(
                      audioState: audio,
                      surahNumber: _surah,
                      surahArabicName: info.nameArabic,
                      fromAyah: _from,
                      toAyah: _to,
                      onPlayRange: () =>
                          context.read<AudioCubit>().playSegments(_visible),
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

enum _HomeAction { search, bookmarks, tafsir, share, range, record, sources, about }

class _MenuRow extends StatelessWidget {
  final IconData icon;
  final String label;
  const _MenuRow({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Icon(icon, size: 20, color: AdultColors.primaryGreen),
      const SizedBox(width: 12),
      Text(label),
    ],
  );
}
