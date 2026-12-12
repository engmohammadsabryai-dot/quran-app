import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/audio/hybrid_audio_player_service.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/datasources/local/quran_text_data.dart';
import '../../../data/datasources/local/tajweed_text_data.dart';
import '../../blocs/audio/audio_cubit.dart';
import '../../blocs/kids/kids_journey_cubit.dart';
import '../adult/widgets/mushaf_pages_view.dart';
import '../audio/voice_recording_sheet.dart';
import 'kids_garden_view.dart';

/// One surah for the child: the mushaf page in front of them, the playback
/// engine underneath (repeat count, auto-advance, reciter), and the finish bar.
class KidsSurahSessionView extends StatefulWidget {
  final int surahNumber;
  const KidsSurahSessionView({super.key, required this.surahNumber});

  @override
  State<KidsSurahSessionView> createState() => _KidsSurahSessionViewState();
}

class _KidsSurahSessionViewState extends State<KidsSurahSessionView> {
  static const List<int> _repeatChoices = <int>[1, 2, 3, 5, 7, 10];

  int _ayah = 1;
  int _repeatTarget = 3;
  bool _autoAdvance = true;
  bool _playing = false;
  bool _showPageImage = true;
  late ReciterInfo _reciter;
  AudioCubit? _audio;
  StreamSubscription<PlaybackProgressState>? _audioSub;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _audio = context.read<AudioCubit>();
    _audioSub ??= _audio!.stream.listen(_onAudioState);
  }

  /// Follow the recitation: the ayah on screen changes with the audio, and the
  /// page turns by itself once the playing ayah moves to another page.
  void _onAudioState(PlaybackProgressState audio) {
    if (!mounted) return;
    final item = audio.currentItem;
    final playing = audio.isPlaying;
    if (item == null || item.surahNumber != widget.surahNumber) {
      if (playing != _playing) setState(() => _playing = playing);
      return;
    }
    setState(() {
      _playing = playing;
      if (_autoAdvance && item.ayahNumber != _ayah) {
        _ayah = item.ayahNumber;
      }
    });
  }

  @override
  void initState() {
    super.initState();
    _reciter = _teacherReciter();
  }

  ReciterInfo _teacherReciter() {
    for (final reciter in AppConstants.availableReciters) {
      if (reciter.id == 'minshawi_teacher_kids') return reciter;
    }
    for (final reciter in AppConstants.availableReciters) {
      if (reciter.isTeacherStyle) return reciter;
    }
    return AppConstants.availableReciters.first;
  }

  ReciterInfo _husaryReciter() {
    for (final reciter in AppConstants.availableReciters) {
      if (reciter.cdnSubfolder == 'Husary_128kbps') return reciter;
    }
    return AppConstants.availableReciters.first;
  }

  @override
  void dispose() {
    _audioSub?.cancel();
    // Leaving the screen must not keep reciting in the background.
    _audio?.stop();
    super.dispose();
  }

  Future<void> _togglePlayback() async {
    final audio = context.read<AudioCubit>();
    if (_playing) {
      await audio.togglePlayPause();
      if (mounted) setState(() => _playing = false);
      return;
    }
    final info = AppConstants.getSurah(widget.surahNumber);
    audio.setRepetitionSettings(ayahRepeats: _repeatTarget, reciter: _reciter);
    await audio.playAyahRange(
      surahNumber: widget.surahNumber,
      surahArabicName: info.nameArabic,
      fromAyah: _ayah,
      toAyah: _autoAdvance ? info.totalAyahs : _ayah,
      startAyah: _ayah,
    );
    if (mounted) {
      setState(() => _playing = true);
      context.read<KidsJourneyCubit>().markListened(widget.surahNumber, _ayah);
    }
  }

  Future<void> _stepAyah(int delta) async {
    final info = AppConstants.getSurah(widget.surahNumber);
    final next = (_ayah + delta).clamp(1, info.totalAyahs);
    if (next == _ayah) return;
    final wasPlaying = _playing;
    if (wasPlaying) {
      await context.read<AudioCubit>().stop();
    }
    if (!mounted) return;
    setState(() {
      _ayah = next;
      _playing = false;
    });
    if (wasPlaying) await _togglePlayback();
  }

  @override
  Widget build(BuildContext context) {
    final info = AppConstants.getSurah(widget.surahNumber);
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
        actions: [
          Padding(
            padding: const EdgeInsets.only(left: 12),
            child: _PageModeToggle(
              image: _showPageImage,
              onChanged: (value) => setState(() => _showPageImage = value),
            ),
          ),
        ],
      ),
      body: BlocBuilder<KidsJourneyCubit, KidsJourneyState>(
        builder: (context, state) {
          final progress = state.progressFor(widget.surahNumber);
          return SafeArea(
            child: Column(
              children: [
                _Counters(
                  listened: progress.listened.length,
                  memorized: progress.memorized.length,
                  stars: state.stars,
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: _showPageImage
                        ? _PagePane(
                            surah: widget.surahNumber,
                            ayah: _ayah,
                          )
                        : _TajweedPane(
                            surah: widget.surahNumber,
                            ayah: _ayah,
                            onAyahTap: (a) => setState(() => _ayah = a),
                          ),
                  ),
                ),
                const SizedBox(height: 6),
                _PlaybackCard(
                  surahName: info.nameArabic,
                  ayah: _ayah,
                  totalAyahs: info.totalAyahs,
                  playing: _playing,
                  repeatTarget: _repeatTarget,
                  repeatChoices: _repeatChoices,
                  autoAdvance: _autoAdvance,
                  memorized: progress.memorized.contains(_ayah),
                  teacherName: 'المنشاوي مع الأطفال',
                  husaryName: 'الحصري',
                  reciterIsTeacher: _reciter.isTeacherStyle,
                  onPlay: _togglePlayback,
                  onRepeatChanged: (value) => setState(() => _repeatTarget = value),
                  onAutoAdvanceChanged: (value) =>
                      setState(() => _autoAdvance = value),
                  onReciterChanged: (teacher) => setState(() {
                    _reciter = teacher ? _teacherReciter() : _husaryReciter();
                  }),
                  onMemorized: () => context
                      .read<KidsJourneyCubit>()
                      .markMemorized(widget.surahNumber, _ayah),
                  onPrevious: () => _stepAyah(-1),
                  onNext: () => _stepAyah(1),
                ),
                _FinishBar(
                  surahNumber: widget.surahNumber,
                  onFinish: () {
                    context
                        .read<KidsJourneyCubit>()
                        .finishSurah(widget.surahNumber);
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const KidsGardenView(),
                      ),
                    );
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _PageModeToggle extends StatelessWidget {
  final bool image;
  final ValueChanged<bool> onChanged;
  const _PageModeToggle({required this.image, required this.onChanged});

  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(999),
      border: Border.all(color: const Color(0xFFE6DCC2)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _segment('مصور', image, () => onChanged(true)),
        _segment('تجويد', !image, () => onChanged(false)),
      ],
    ),
  );

  Widget _segment(String label, bool selected, VoidCallback onTap) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(999),
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: selected ? AdultColors.primaryGreen : Colors.transparent,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: selected ? Colors.white : const Color(0xFF6B7A71),
        ),
      ),
    ),
  );
}

class _Counters extends StatelessWidget {
  final int listened;
  final int memorized;
  final int stars;
  const _Counters({
    required this.listened,
    required this.memorized,
    required this.stars,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: Row(
      children: [
        _Counter(label: 'سمعت', value: '$listened'),
        const SizedBox(width: 8),
        _Counter(label: 'حفظت', value: '$memorized'),
        const SizedBox(width: 8),
        _Counter(label: 'نجوم', value: '$stars'),
      ],
    ),
  );
}

class _Counter extends StatelessWidget {
  final String label;
  final String value;
  const _Counter({required this.label, required this.value});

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
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w900,
              color: AdultColors.primaryGreen,
            ),
          ),
          Text(
            label,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: Color(0xFF6B7A71),
            ),
          ),
        ],
      ),
    ),
  );
}

class _PagePane extends StatelessWidget {
  final int surah;
  final int ayah;
  const _PagePane({required this.surah, required this.ayah});

  @override
  Widget build(BuildContext context) {
    final page = QuranTextData.originalPageForAyah(surah, ayah);
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFFFDF6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE7D9AE)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InteractiveViewer(
        maxScale: 4,
        child: Center(child: MushafPageImage(pageNumber: page)),
      ),
    );
  }
}

class _TajweedPane extends StatelessWidget {
  final int surah;
  final int ayah;
  final ValueChanged<int> onAyahTap;
  const _TajweedPane({
    required this.surah,
    required this.ayah,
    required this.onAyahTap,
  });

  @override
  Widget build(BuildContext context) {
    final total = AppConstants.getSurah(surah).totalAyahs;
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFFFDF6),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE7D9AE)),
      ),
      child: FutureBuilder<void>(
        future: TajweedTextData.ensureLoaded(),
        builder: (context, snapshot) {
          final spans = TajweedTextData.spans(surah, ayah);
          return LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (box.maxHeight - 28).clamp(0, double.infinity),
              ),
              child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'الآية $ayah من $total',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF6B7A71),
                  ),
                ),
                const SizedBox(height: 8),
                Text.rich(
                  TextSpan(
                    children: spans.isEmpty
                        ? <InlineSpan>[
                            TextSpan(
                              text: QuranTextData.getAyahText(surah, ayah),
                            ),
                          ]
                        : spans,
                  ),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 24,
                    height: 2.0,
                    color: Color(0xFF14201A),
                  ),
                ),
                const SizedBox(height: 12),
                const TajweedLegend(),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    TextButton.icon(
                      onPressed: ayah > 1 ? () => onAyahTap(ayah - 1) : null,
                      icon: const Icon(Icons.chevron_right, size: 18),
                      label: const Text('السابقة'),
                    ),
                    TextButton.icon(
                      onPressed: ayah < total ? () => onAyahTap(ayah + 1) : null,
                      icon: const Icon(Icons.chevron_left, size: 18),
                      label: const Text('التالية'),
                    ),
                  ],
                ),
              ],
            ),
            ),
            ),
          );
        },
      ),
    );
  }
}

class _PlaybackCard extends StatelessWidget {
  final String surahName;
  final int ayah;
  final int totalAyahs;
  final bool playing;
  final int repeatTarget;
  final List<int> repeatChoices;
  final bool autoAdvance;
  final bool memorized;
  final String teacherName;
  final String husaryName;
  final bool reciterIsTeacher;
  final Future<void> Function() onPlay;
  final ValueChanged<int> onRepeatChanged;
  final ValueChanged<bool> onAutoAdvanceChanged;
  final ValueChanged<bool> onReciterChanged;
  final VoidCallback onMemorized;
  final VoidCallback onPrevious;
  final VoidCallback onNext;

  const _PlaybackCard({
    required this.surahName,
    required this.ayah,
    required this.totalAyahs,
    required this.playing,
    required this.repeatTarget,
    required this.repeatChoices,
    required this.autoAdvance,
    required this.memorized,
    required this.teacherName,
    required this.husaryName,
    required this.reciterIsTeacher,
    required this.onPlay,
    required this.onRepeatChanged,
    required this.onAutoAdvanceChanged,
    required this.onReciterChanged,
    required this.onMemorized,
    required this.onPrevious,
    required this.onNext,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: playing ? AdultColors.goldAccent : const Color(0xFFE6DCC2),
          width: playing ? 1.6 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              SizedBox(
                width: 44,
                height: 44,
                child: FilledButton(
                  onPressed: onPlay,
                  style: FilledButton.styleFrom(
                    padding: EdgeInsets.zero,
                    backgroundColor: AdultColors.primaryGreen,
                    shape: const CircleBorder(),
                  ),
                  child: Icon(
                    playing ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    size: 24,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'الآية $ayah من $totalAyahs',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: AdultColors.primaryGreen,
                      ),
                    ),
                    Text(
                      'سورة $surahName · تكرار $repeatTarget',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF6B7A71),
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onPrevious,
                icon: const Icon(Icons.skip_next_rounded, size: 20),
                tooltip: 'الآية السابقة',
                color: AdultColors.primaryGreen,
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                onPressed: onNext,
                icon: const Icon(Icons.skip_previous_rounded, size: 20),
                tooltip: 'الآية التالية',
                color: AdultColors.primaryGreen,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'تكرار الآية',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF6B7A71),
                ),
              ),
              for (final choice in repeatChoices)
                _Chip(
                  label: '$choice',
                  selected: repeatTarget == choice,
                  onTap: () => onRepeatChanged(choice),
                ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'القارئ',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF6B7A71),
                ),
              ),
              _Chip(
                label: teacherName,
                selected: reciterIsTeacher,
                onTap: () => onReciterChanged(true),
              ),
              _Chip(
                label: husaryName,
                selected: !reciterIsTeacher,
                onTap: () => onReciterChanged(false),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Switch(
                      value: autoAdvance,
                      onChanged: onAutoAdvanceChanged,
                      activeThumbColor: AdultColors.primaryGreen,
                    ),
                    const Flexible(
                      child: Text(
                        'انتقال تلقائي للآية اللي بعدها',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF4A5D52),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              TextButton.icon(
                onPressed: memorized ? null : onMemorized,
                icon: Icon(
                  memorized
                      ? Icons.check_circle_rounded
                      : Icons.check_circle_outline,
                  size: 18,
                ),
                label: Text(memorized ? 'محفوظة' : 'حفظتها'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _Chip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(999),
    child: Container(
      constraints: const BoxConstraints(minHeight: 34),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: selected ? AdultColors.primaryGreen : const Color(0xFFFDFBF7),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: selected ? AdultColors.primaryGreen : const Color(0xFFE6DCC2),
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          color: selected ? Colors.white : AdultColors.primaryGreen,
        ),
      ),
    ),
  );
}

class _FinishBar extends StatelessWidget {
  final int surahNumber;
  final VoidCallback onFinish;
  const _FinishBar({required this.surahNumber, required this.onFinish});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () => VoiceRecordingSheet.show(
                context,
                hint: 'سجّل تسميعك للآية',
              ),
              icon: const Icon(Icons.mic_none_rounded, size: 18),
              label: const Text('سجّل صوتك'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AdultColors.primaryGreen,
                minimumSize: const Size(0, 48),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton.icon(
              onPressed: onFinish,
              icon: const Icon(Icons.card_giftcard_rounded, size: 18),
              label: const Text('خلّصت السورة'),
              style: FilledButton.styleFrom(
                backgroundColor: AdultColors.goldAccent,
                foregroundColor: const Color(0xFF3A2C07),
                minimumSize: const Size(0, 48),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The colour key for the tajweed text view.
class TajweedLegend extends StatelessWidget {
  const TajweedLegend({super.key});

  @override
  Widget build(BuildContext context) {
    const rules = <String, String>{
      'مد': 'madda',
      'قلقلة': 'qalaqah',
      'غنة': 'ghunnah',
      'إخفاء': 'ikhafa',
      'إدغام': 'idgham',
      'إقلاب': 'iqlab',
      'لا تُلفظ': 'silent',
    };
    return Wrap(
      spacing: 10,
      runSpacing: 6,
      children: [
        for (final entry in rules.entries)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: TajweedTextData.colourForFamily(entry.value),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
              const SizedBox(width: 4),
              Text(
                entry.key,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF4A5D52),
                ),
              ),
            ],
          ),
      ],
    );
  }
}
