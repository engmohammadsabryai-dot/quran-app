import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/audio/hybrid_audio_player_service.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../data/datasources/local/quran_text_data.dart';
import '../../../blocs/audio/audio_cubit.dart';

class QuranRangeSelectorWidget extends StatefulWidget {
  final List<MadaniPageInfo> selectedSegments;
  final ValueChanged<List<MadaniPageInfo>>? onSegmentsChanged;
  final int selectedSurah, selectedPage, fromAyah, toAyah;
  final String memorizationSystem;
  final void Function({
    required int surahNumber,
    required String surahArabicName,
    required int fromAyah,
    required int toAyah,
    required int pageNumber,
    required String system,
  })
  onRangeChanged;
  const QuranRangeSelectorWidget({
    this.selectedSegments = const [],
    this.onSegmentsChanged,
    super.key,
    required this.selectedSurah,
    required this.selectedPage,
    required this.fromAyah,
    required this.toAyah,
    this.memorizationSystem = 'page',
    required this.onRangeChanged,
  });
  @override
  State<QuranRangeSelectorWidget> createState() =>
      _QuranRangeSelectorWidgetState();
}

class _QuranRangeSelectorWidgetState extends State<QuranRangeSelectorWidget> {
  bool _allSegments = false;
  late int _surah, _page, _quarter, _from, _to;
  late String _system;
  @override
  void initState() {
    super.initState();
    _sync();
  }

  void _sync() {
    _allSegments = widget.selectedSegments.isNotEmpty;
    _surah = widget.selectedSurah;
    _page = widget.selectedPage;
    _from = widget.fromAyah;
    _to = widget.toAyah;
    _quarter = QuranTextData.getAyahInfo(_surah, _from).rubNumber;
    _system = widget.memorizationSystem;
  }

  @override
  void didUpdateWidget(covariant QuranRangeSelectorWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedSurah != widget.selectedSurah ||
        oldWidget.fromAyah != widget.fromAyah ||
        oldWidget.toAyah != widget.toAyah ||
        oldWidget.selectedPage != widget.selectedPage ||
        oldWidget.memorizationSystem != widget.memorizationSystem) {
      _sync();
    }
  }

  List<MadaniPageInfo> get _segments => _system == 'page'
      ? QuranTextData.getPageSegments(_page)
      : QuranTextData.getQuarterSegments(_quarter);
  void _take(MadaniPageInfo part) {
    _surah = part.surahNumber;
    _from = part.startAyah;
    _to = part.endAyah;
    _page = part.pageNumber;
    _quarter = part.rubNumber;
  }

  void _commit({bool play = false}) {
    final audio = context.read<AudioCubit>();
    widget.onRangeChanged(
      surahNumber: _surah,
      surahArabicName: AppConstants.getSurah(_surah).nameArabic,
      fromAyah: _from,
      toAyah: _to,
      pageNumber: _page,
      system: _system,
    );
    widget.onSegmentsChanged?.call(
      _allSegments ? _segments : [],
    );
    if (_allSegments && audio.state.reciter.riwayahId == 'hafs') {
      unawaited(
        play ? audio.playSegments(_segments) : audio.applySegments(_segments),
      );
      return;
    }
    if (play) {
      unawaited(
        audio.playAyahRange(
          surahNumber: _surah,
          surahArabicName: AppConstants.getSurah(_surah).nameArabic,
          fromAyah: _from,
          toAyah: _to,
        ),
      );
    } else {
      unawaited(
        audio.applyAyahRange(surahNumber: _surah, fromAyah: _from, toAyah: _to),
      );
    }
  }

  void _move(int delta) {
    final current = _system == 'page' ? _page : _quarter;
    final next = (current + delta).clamp(1, _system == 'page' ? 604 : 240);
    if (current == next) return;
    setState(() {
      _allSegments = true;
      _take(
        (_system == 'page'
                ? QuranTextData.getPageSegments(next)
                : QuranTextData.getQuarterSegments(next))
            .first,
      );
    });
    _commit();
  }

  void _preset(String id) {
    setState(() {
      if (id == 'page') {
        _allSegments = true;
        _system = 'page';
        _page = QuranTextData.getAyahInfo(_surah, _from).pageNumber;
        _take(
          QuranTextData.getPageSegments(
            _page,
          ).firstWhere((p) => p.surahNumber == _surah),
        );
      } else {
        _allSegments = false;
        _to =
            (_from +
                    (id == 'one'
                        ? 0
                        : id == 'three'
                        ? 2
                        : 9))
                .clamp(_from, AppConstants.getSurah(_surah).totalAyahs);
      }
    });
    _commit();
  }

  Widget _field(String title, Widget child) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      child,
    ],
  );
  Widget _presetChip(String id, String label) => ActionChip(
    label: Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 12),
    ),
    padding: EdgeInsets.zero,
    visualDensity: VisualDensity.compact,
    onPressed: () => _preset(id),
  );

  Widget _counter(
    String label,
    int value,
    VoidCallback? minus,
    VoidCallback? plus,
  ) => InputDecorator(
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
    child: Row(
      children: [
        IconButton(
          key: ValueKey('$label-plus'),
          tooltip: 'زيادة $label',
          onPressed: plus,
          visualDensity: VisualDensity.compact,
          iconSize: 20,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 34, height: 34),
          icon: const Icon(Icons.add),
        ),
        Expanded(
          child: Text(
            '$value',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
        ),
        IconButton(
          key: ValueKey('$label-minus'),
          tooltip: 'تقليل $label',
          onPressed: minus,
          visualDensity: VisualDensity.compact,
          iconSize: 20,
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints.tightFor(width: 34, height: 34),
          icon: const Icon(Icons.remove),
        ),
      ],
    ),
  );
  void _changeAyah(bool start, int delta) {
    setState(() {
      _allSegments = false;
      if (start) {
        _from = (_from + delta).clamp(1, _to);
      } else {
        _to = (_to + delta).clamp(
          _from,
          AppConstants.getSurah(_surah).totalAyahs,
        );
      }
      final location = QuranTextData.getAyahInfo(_surah, _from);
      _page = location.pageNumber;
      _quarter = location.rubNumber;
    });
    _commit();
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<AudioCubit, PlaybackProgressState>(
    builder: (context, audio) => Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'لوحة الحفظ والتلاوة',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AdultColors.primaryGreen,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'اختر المقدار والقارئ، ثم ابدأ وردك',
              style: TextStyle(color: AdultColors.textSecondary),
            ),
            const SizedBox(height: 20),
            _field(
              '١ · نظام الحفظ',
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final option in [
                    ('page', 'صفحات المصحف · 604'),
                    ('rub', 'أرباع المصحف · 240'),
                  ])
                    ChoiceChip(
                      label: Text(option.$2),
                      selected: _system == option.$1,
                      onSelected: (_) {
                        setState(() {
                          _system = option.$1;
                          _allSegments = true;
                          _take(_segments.first);
                        });
                        _commit();
                      },
                    ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            _field(
              '٢ · الرواية',
              DropdownButtonFormField<String>(
                key: ValueKey('riwayah-${audio.reciter.riwayahId}'),
                initialValue: audio.reciter.riwayahId,
                isExpanded: true,
                menuMaxHeight: 360,
                decoration: const InputDecoration(border: OutlineInputBorder()),
                items: AppConstants.availableRiwayat
                    .map(
                      (r) => DropdownMenuItem(
                        value: r.id,
                        enabled: true,
                        child: Text(
                          r.nameArabic,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value == null) return;
                  final reciters = AppConstants.getRecitersForRiwayah(value);
                  if (reciters.isEmpty) return;
                  final reciter = reciters.first;
                  context.read<AudioCubit>().setRepetitionSettings(
                    reciter: reciter,
                  );
                  _commit();
                },
              ),
            ),
            const SizedBox(height: 6),
            Text(
              audio.reciter.riwayahId == 'hafs'
                  ? 'رواية حفص عن عاصم · حفظ الآيات والتظليل المتزامن بالمصحف المدني الشريف.'
                  : 'تلاوة موثقة برواية ${AppConstants.getRiwayah(audio.reciter.riwayahId).nameArabic} بصوت ${audio.reciter.nameArabic}.',
              style: const TextStyle(
                fontSize: 12,
                color: AdultColors.textSecondary,
              ),
            ),
            const SizedBox(height: 18),
            _field(
              '٣ · الشيخ القارئ',
              DropdownButtonFormField<String>(
                key: ValueKey('reciter-${audio.reciter.id}'),
                initialValue: audio.reciter.id,
                isExpanded: true,
                menuMaxHeight: 400,
                decoration: const InputDecoration(border: OutlineInputBorder()),
                selectedItemBuilder: (context) => AppConstants.availableReciters
                    .where((r) => r.riwayahId == audio.reciter.riwayahId)
                    .map(
                      (r) => Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: Text(
                          r.nameArabic,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                items: AppConstants.availableReciters
                    .where((r) => r.riwayahId == audio.reciter.riwayahId)
                    .map(
                      (r) => DropdownMenuItem(
                        value: r.id,
                        child: Text(
                          r.nameArabic,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (id) {
                  if (id == null) return;
                  context.read<AudioCubit>().setRepetitionSettings(
                    reciter: AppConstants.availableReciters.firstWhere(
                      (r) => r.id == id,
                    ),
                  );
                  _commit();
                },
              ),
            ),
            if (audio.reciter.sourceType == 'bundled' ||
                (audio.reciter.sourceType == 'azzawi-timed' && _surah == 71))
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  audio.reciter.sourceType == 'azzawi-timed'
                      ? 'تسجيل نوح المتاح ينتهي عند الآية ٢٣. اختر قارئًا آخر للآيات ٢٤–٢٨.'
                      : audio.reciter.style,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AdultColors.textSecondary,
                  ),
                ),
              ),
            const SizedBox(height: 18),
            _field(
              '٤ · السورة',
              DropdownButtonFormField<int>(
                key: ValueKey('surah-$_surah'),
                initialValue: _surah,
                isExpanded: true,
                menuMaxHeight: 400,
                decoration: const InputDecoration(border: OutlineInputBorder()),
                items: AppConstants.quranSurahs
                    .map(
                      (s) => DropdownMenuItem(
                        value: s.number,
                        child: Text(
                          audio.reciter.riwayahId == 'hafs'
                              ? '${s.number} · ${s.nameArabic} · ${s.totalAyahs} آية'
                              : '${s.number} · ${s.nameArabic}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value == null) return;
                  setState(() {
                    final location = QuranTextData.getAyahInfo(value, 1);
                    _surah = value;
                    _allSegments = false;
                    _page = location.pageNumber;
                    _quarter = location.rubNumber;
                    _take(
                      _segments.firstWhere(
                        (p) => p.surahNumber == value,
                        orElse: () => _segments.first,
                      ),
                    );
                  });
                  _commit();
                },
              ),
            ),
            const SizedBox(height: 18),
            _field(
              '٥ · ${_system == 'page' ? 'الصفحة' : 'الربع'}',
              Row(
                children: [
                  IconButton(
                    key: const ValueKey('division-previous'),
                    tooltip: 'السابق',
                    onPressed: (_system == 'page' ? _page : _quarter) > 1
                        ? () => _move(-1)
                        : null,
                    icon: const Icon(Icons.chevron_right),
                  ),
                  Expanded(
                    child: Text(
                      _system == 'page'
                          ? 'الصفحة $_page من 604'
                          : 'الربع $_quarter من 240',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  IconButton(
                    key: const ValueKey('division-next'),
                    tooltip: 'التالي',
                    onPressed:
                        (_system == 'page' ? _page < 604 : _quarter < 240)
                        ? () => _move(1)
                        : null,
                    icon: const Icon(Icons.chevron_left),
                  ),
                ],
              ),
            ),
            if (_segments.length > 1) ...[
              const Text(
                'هذا المقدار يمتد لأكثر من سورة. اختر المقطع:',
                style: TextStyle(fontSize: 12),
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: _segments
                    .map(
                      (part) => ChoiceChip(
                        label: Text(
                          '${part.surahArabicName} ${part.startAyah}–${part.endAyah}',
                        ),
                        selected: part.surahNumber == _surah,
                        onSelected: (_) {
                          setState(() {
                            _allSegments = false;
                            _take(part);
                          });
                          _commit();
                        },
                      ),
                    )
                    .toList(),
              ),
            ],
            const SizedBox(height: 18),
            _field(
              '٦ · نطاق الآيات والتلاوة',
              audio.reciter.riwayahId == 'hafs'
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _counter(
                                'من آية',
                                _from,
                                _from > 1 ? () => _changeAyah(true, -1) : null,
                                _from < _to ? () => _changeAyah(true, 1) : null,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _counter(
                                'إلى آية',
                                _to,
                                _to > _from ? () => _changeAyah(false, -1) : null,
                                _to < AppConstants.getSurah(_surah).totalAyahs
                                    ? () => _changeAyah(false, 1)
                                    : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Column(
                          children: [
                            Row(
                              children: [
                                Expanded(child: _presetChip('page', 'كامل الصفحة')),
                                const SizedBox(width: 8),
                                Expanded(child: _presetChip('one', 'الآية الحالية')),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(child: _presetChip('three', '3 آيات')),
                                const SizedBox(width: 8),
                                Expanded(child: _presetChip('ten', '10 آيات')),
                              ],
                            ),
                          ],
                        ),
                      ],
                    )
                  : Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: AdultColors.primaryGreen.withValues(alpha: 0.06),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AdultColors.primaryGreen.withValues(alpha: 0.18),
                        ),
                      ),
                      child: Text(
                        'تلاوة السورة كاملة موثقة برواية ${AppConstants.getRiwayah(audio.reciter.riwayahId).nameArabic} بصوت ${audio.reciter.nameArabic}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AdultColors.primaryGreen,
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ),
            ),
            const Divider(height: 32),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: [
                OutlinedButton.icon(
                  key: const ValueKey('apply-selection'),
                  onPressed: () => _commit(),
                  icon: const Icon(Icons.check),
                  label: const Text('تطبيق'),
                ),
                FilledButton.icon(
                  key: const ValueKey('play-selection'),
                  onPressed: () => _commit(play: true),
                  icon: const Icon(Icons.play_arrow),
                  label: const Text('تشغيل'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.read<AudioCubit>().pause(),
                  icon: const Icon(Icons.pause),
                  label: const Text('مؤقت'),
                ),
                OutlinedButton.icon(
                  onPressed: () => context.read<AudioCubit>().stop(),
                  icon: const Icon(Icons.stop),
                  label: const Text('إيقاف'),
                ),
              ],
            ),
            if (audio.errorMessage != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Text(
                  audio.errorMessage!,
                  style: const TextStyle(color: Colors.red),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
