import 'package:flutter/material.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../data/datasources/local/quran_text_data.dart';
import '../../../../data/datasources/local/tajweed_text_data.dart';
import '../../../views/kids/kids_surah_session_view.dart' show TajweedLegend;
import 'mushaf_pages_view.dart';

/// The adult reader: the real Madani page artwork, or the coloured tajweed
/// text, chosen by the reader.
class MadaniMushafViewWidget extends StatefulWidget {
  final int pageNumber, surahNumber, fromAyah, toAyah;
  final int? activePlayingAyah, activePlayingSurah;
  final void Function(int) onAyahTapped;
  final void Function(int surah, int ayah)? onVerseTapped;
  final List<MadaniPageInfo> portions;
  const MadaniMushafViewWidget({
    super.key,
    required this.pageNumber,
    required this.surahNumber,
    required this.fromAyah,
    required this.toAyah,
    this.activePlayingAyah,
    this.activePlayingSurah,
    required this.onAyahTapped,
    this.onVerseTapped,
    this.portions = const [],
  });
  @override
  State<MadaniMushafViewWidget> createState() => _MadaniMushafViewWidgetState();
}

class _MadaniMushafViewWidgetState extends State<MadaniMushafViewWidget> {
  bool _showPageImage = true;

  @override
  void initState() {
    super.initState();
    TajweedTextData.ensureLoaded().then((_) {
      if (mounted) setState(() {});
    });
  }

  List<MadaniPageInfo> get _portions => widget.portions.isNotEmpty
      ? widget.portions
      : <MadaniPageInfo>[
          MadaniPageInfo(
            pageNumber: widget.pageNumber,
            surahNumber: widget.surahNumber,
            surahArabicName: AppConstants.getSurah(
              widget.surahNumber,
            ).nameArabic,
            startAyah: widget.fromAyah,
            endAyah: widget.toAyah,
            juzNumber: 1,
            hizbNumber: 1,
            rubNumber: 1,
          ),
        ];

  void _tap(int surah, int ayah) {
    if (widget.onVerseTapped != null) {
      widget.onVerseTapped!(surah, ayah);
    } else if (surah == widget.surahNumber) {
      widget.onAyahTapped(ayah);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: AdultColors.parchmentBackground,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AdultColors.goldAccent, width: 1.4),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                _ModeChip(
                  label: 'صفحة المصحف',
                  selected: _showPageImage,
                  onTap: () => setState(() => _showPageImage = true),
                ),
                const SizedBox(width: 8),
                _ModeChip(
                  label: 'تجويد',
                  selected: !_showPageImage,
                  onTap: () => setState(() => _showPageImage = false),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              // The Madinah page is 1400x2048; a fixed height left parchment
              // bands above and below it on every phone.
              height: _showPageImage ? null : 520,
              child: _showPageImage
                  ? AspectRatio(
                      aspectRatio: MushafPagesView.pageAspectRatio,
                      child: MushafPagesView(initialPage: widget.pageNumber),
                    )
                  : _TajweedText(
                      portions: _portions,
                      onTap: _tap,
                      activePlayingAyah: widget.activePlayingAyah,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _ModeChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    borderRadius: BorderRadius.circular(999),
    child: Container(
      constraints: const BoxConstraints(minHeight: 36),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: selected ? AdultColors.primaryGreen : Colors.white,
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

List<InlineSpan> _ayahSpans(int surah, int ayah) {
  final spans = TajweedTextData.spans(surah, ayah);
  if (spans.isNotEmpty) return spans;
  return <InlineSpan>[TextSpan(text: QuranTextData.getAyahText(surah, ayah))];
}

class _TajweedText extends StatelessWidget {
  final List<MadaniPageInfo> portions;
  final void Function(int surah, int ayah) onTap;
  final int? activePlayingAyah;
  const _TajweedText({
    required this.portions,
    required this.onTap,
    this.activePlayingAyah,
  });

  @override
  Widget build(BuildContext context) {
    final ayahs = <(int surah, int ayah)>[];
    for (final portion in portions) {
      for (var a = portion.startAyah; a <= portion.endAyah; a++) {
        ayahs.add((portion.surahNumber, a));
      }
    }
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFFFFDF6),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE7D9AE)),
      ),
      child: LayoutBuilder(
        builder: (context, box) => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            minHeight: (box.maxHeight - 24).clamp(0, double.infinity),
          ),
          child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // السطر يبدأ من اليمين: الآية الأولى في أقصى اليمين واللي بعدها
            // على شمالها. الـWrap بيحترم اتجاه RTL، بخلاف ترتيب الـWidgetSpan
            // جوه فقرة نصية كان بيرصّ الآيات من الشمال لليمين.
            Directionality(
              textDirection: TextDirection.rtl,
              child: Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 2,
                runSpacing: 4,
                children: [
                  for (final entry in ayahs)
                    GestureDetector(
                      onTap: () => onTap(entry.$1, entry.$2),
                      child: Text.rich(
                        TextSpan(
                          children: _ayahSpans(entry.$1, entry.$2),
                        ),
                        textDirection: TextDirection.rtl,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 23,
                          height: 2.05,
                          color: const Color(0xFF14201A),
                          backgroundColor: entry.$2 == activePlayingAyah
                              ? AdultColors.goldAccent.withValues(alpha: 0.3)
                              : null,
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            const TajweedLegend(),
          ],
          ),
        ),
        ),
      ),
    );
  }
}
