import 'package:flutter/material.dart';

import '../../../../core/constants/app_constants.dart';

/// What the reader chose in the range sheet.
class RangeRepetitionConfig {
  const RangeRepetitionConfig({
    required this.surahNumber,
    required this.fromAyah,
    required this.toAyah,
    required this.repeats,
    required this.waitSeconds,
  });

  final int surahNumber;
  final int fromAyah;
  final int toAyah;
  final int repeats;
  final int waitSeconds;
}

/// Pick a run of ayahs, how many times each one repeats, and the pause between
/// them, then start. Everything sits on our own cards, no dropdown menus.
class RangeRepetitionSheet extends StatefulWidget {
  const RangeRepetitionSheet({
    super.key,
    required this.surahNumber,
    required this.fromAyah,
    required this.toAyah,
    required this.repeats,
    required this.waitSeconds,
  });

  final int surahNumber;
  final int fromAyah;
  final int toAyah;
  final int repeats;
  final int waitSeconds;

  static Future<RangeRepetitionConfig?> show(
    BuildContext context, {
    required int surahNumber,
    required int fromAyah,
    required int toAyah,
    required int repeats,
    required int waitSeconds,
  }) => showModalBottomSheet<RangeRepetitionConfig>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => RangeRepetitionSheet(
      surahNumber: surahNumber,
      fromAyah: fromAyah,
      toAyah: toAyah,
      repeats: repeats,
      waitSeconds: waitSeconds,
    ),
  );

  @override
  State<RangeRepetitionSheet> createState() => _RangeRepetitionSheetState();
}

class _RangeRepetitionSheetState extends State<RangeRepetitionSheet> {
  late int _surah = widget.surahNumber;
  late int _from = widget.fromAyah;
  late int _to = widget.toAyah;
  late int _repeats = widget.repeats;
  late int _wait = widget.waitSeconds;

  int get _ayahCount => AppConstants.getSurah(_surah).totalAyahs;

  void _pickSurah(int? value) {
    if (value == null) return;
    setState(() {
      _surah = value;
      final total = _ayahCount;
      _from = _from.clamp(1, total);
      _to = _to.clamp(_from, total);
    });
  }

  void _pickFrom(int? value) {
    if (value == null) return;
    setState(() {
      _from = value;
      if (_to < _from) _to = _from;
    });
  }

  void _pickTo(int? value) {
    if (value == null) return;
    setState(() {
      _to = value;
      if (_from > _to) _from = _to;
    });
  }

  Widget _card({required String title, required Widget child}) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFE6DCC2)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        child,
      ],
    ),
  );

  Widget _slider({
    required String label,
    required int value,
    required int minimum,
    required int maximum,
    required ValueChanged<int> onChanged,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('$label: $value'),
      Slider(
        value: value.clamp(minimum, maximum).toDouble(),
        min: minimum.toDouble(),
        max: maximum.toDouble(),
        divisions: maximum - minimum,
        label: '$value',
        onChanged: (v) => onChanged(v.round()),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    const surahs = AppConstants.quranSurahs;
    final total = _ayahCount;
    final fromItems = <int>[for (var a = 1; a <= total; a++) a];
    final toItems = <int>[for (var a = _from; a <= total; a++) a];
    return SizedBox(
      height: MediaQuery.sizeOf(context).height * .7,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 8, 4),
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'تكرار بنطاق',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  key: const ValueKey('range-repetition-close'),
                  tooltip: 'إغلاق',
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              children: [
                _card(
                  title: 'السورة',
                  child: DropdownButton<int>(
                    key: const ValueKey('range-surah'),
                    isExpanded: true,
                    value: _surah,
                    items: <DropdownMenuItem<int>>[
                      for (final surah in surahs)
                        DropdownMenuItem<int>(
                          value: surah.number,
                          child: Text('${surah.number}. ${surah.nameArabic}'),
                        ),
                    ],
                    onChanged: _pickSurah,
                  ),
                ),
                _card(
                  title: 'من آية',
                  child: DropdownButton<int>(
                    key: const ValueKey('range-from'),
                    isExpanded: true,
                    value: _from,
                    items: <DropdownMenuItem<int>>[
                      for (final ayah in fromItems)
                        DropdownMenuItem<int>(
                          value: ayah,
                          child: Text('$ayah'),
                        ),
                    ],
                    onChanged: _pickFrom,
                  ),
                ),
                _card(
                  title: 'إلى آية',
                  child: DropdownButton<int>(
                    key: const ValueKey('range-to'),
                    isExpanded: true,
                    value: _to,
                    items: <DropdownMenuItem<int>>[
                      for (final ayah in toItems)
                        DropdownMenuItem<int>(
                          value: ayah,
                          child: Text('$ayah'),
                        ),
                    ],
                    onChanged: _pickTo,
                  ),
                ),
                _card(
                  title: 'عدد التكرارات والانتظار',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _slider(
                        label: 'تكرار كل آية',
                        value: _repeats,
                        minimum: 1,
                        maximum: 10,
                        onChanged: (v) => setState(() => _repeats = v),
                      ),
                      _slider(
                        label: 'انتظار بين الآيات (ثانية)',
                        value: _wait,
                        minimum: 0,
                        maximum: 10,
                        onChanged: (v) => setState(() => _wait = v),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                key: const ValueKey('range-start'),
                onPressed: () => Navigator.pop(
                  context,
                  RangeRepetitionConfig(
                    surahNumber: _surah,
                    fromAyah: _from,
                    toAyah: _to,
                    repeats: _repeats,
                    waitSeconds: _wait,
                  ),
                ),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(
                  'ابدأ: من $_from إلى $_to · $_repeats '
                  '${_repeats == 1 ? 'مرة' : 'مرات'}',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
