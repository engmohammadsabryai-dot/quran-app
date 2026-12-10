import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../data/datasources/local/quran_text_data.dart';
import '../../../../data/datasources/local/tajweed_text_data.dart';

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
  bool _original = true;

  /// The Madani page artwork (one SVG + hit-region JSON per page) is not in
  /// the repository, so the original-page mode can only be offered when the
  /// files are actually bundled. Without them the page view silently failed
  /// with "تعذر فتح صفحة المصحف" on every page.
  bool _pageArtwork = false;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _prepare() async {
    var artwork = false;
    try {
      await rootBundle.load('assets/mushaf/001.svg');
      artwork = true;
    } catch (_) {
      artwork = false;
    }
    await TajweedTextData.ensureLoaded();
    if (!mounted) return;
    setState(() {
      _pageArtwork = artwork;
      _original = artwork;
    });
  }

  List<InlineSpan> _ayahSpans(int surah, int ayah) {
    final tajweed = TajweedTextData.spans(surah, ayah);
    if (tajweed.isNotEmpty) return tajweed;
    return <InlineSpan>[
      TextSpan(
        text:
            '${QuranTextData.getAyahText(surah, ayah)} ﴿${QuranTextData.toArabicDigits(ayah)}﴾',
      ),
    ];
  }
  List<MadaniPageInfo> get _portions => widget.portions.isNotEmpty
      ? widget.portions
      : [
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
  bool _selected(int surah, int ayah) => _portions.any(
    (p) => p.surahNumber == surah && ayah >= p.startAyah && ayah <= p.endAyah,
  );
  void _tap(int surah, int ayah) {
    if (widget.onVerseTapped != null) {
      widget.onVerseTapped!(surah, ayah);
    } else if (surah == widget.surahNumber) {
      widget.onAyahTapped(ayah);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pages = <int>{};
    for (final part in _portions) {
      for (var ayah = part.startAyah; ayah <= part.endAyah; ayah++) {
        pages.add(QuranTextData.originalPageForAyah(part.surahNumber, ayah));
      }
    }
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: AdultColors.parchmentBackground,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AdultColors.goldAccent, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [
                if (_pageArtwork)
                  ChoiceChip(
                    label: const Text('صفحة المصحف الأصلية'),
                    selected: _original,
                    onSelected: (_) => setState(() => _original = true),
                  ),
                ChoiceChip(
                  label: const Text('نص مرن'),
                  selected: !_original,
                  onSelected: (_) => setState(() => _original = false),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (!_original && TajweedTextData.isAvailable) ...[
              const _TajweedLegend(),
              const SizedBox(height: 4),
            ],
            if (_original && _pageArtwork) ...[
              const Text(
                'كبّر بإصبعين، واضغط على الآية لبدء تلاوتها.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 8),
              for (final page in pages.toList()..sort()) ...[
                _OriginalPage(
                  page: page,
                  activeSurah: widget.activePlayingSurah ?? widget.surahNumber,
                  activeAyah: widget.activePlayingAyah,
                  selected: _selected,
                  onTap: _tap,
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    'صفحة المصدر $page · حفص عن عاصم',
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ] else
              for (final part in _portions) ...[
                Text(
                  'سورة ${part.surahArabicName}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Amiri',
                    fontSize: 25,
                    fontWeight: FontWeight.bold,
                    color: AdultColors.primaryGreen,
                  ),
                ),
                for (var ayah = part.startAyah; ayah <= part.endAyah; ayah++)
                  InkWell(
                    onTap: () => _tap(part.surahNumber, ayah),
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        color:
                            widget.activePlayingAyah == ayah &&
                                (widget.activePlayingSurah ??
                                        widget.surahNumber) ==
                                    part.surahNumber
                            ? AdultColors.goldAccent.withValues(alpha: .35)
                            : null,
                      ),
                      child: Text.rich(
                        TextSpan(
                          children: _ayahSpans(part.surahNumber, ayah),
                        ),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 23,
                          height: 1.9,
                        ),
                      ),
                    ),
                  ),
              ],
          ],
        ),
      ),
    );
  }
}

class _PageGeometry {
  final double width, height;
  final List<List<num>> rects;
  _PageGeometry(Map<String, dynamic> json)
    : width = (json['viewBox'][2] as num).toDouble(),
      height = (json['viewBox'][3] as num).toDouble(),
      rects = (json['rects'] as List)
          .map((r) => (r as List).cast<num>())
          .toList();
  static final Map<int, _PageGeometry> _cache = {};
  static Future<_PageGeometry> load(int page) async {
    if (_cache.containsKey(page)) return _cache[page]!;
    final data = await rootBundle.loadString(
      'assets/mushaf/${page.toString().padLeft(3, '0')}.json',
      cache: false,
    );
    return _cache[page] = _PageGeometry(
      jsonDecode(data) as Map<String, dynamic>,
    );
  }
}

class _OriginalPage extends StatelessWidget {
  final int page, activeSurah;
  final int? activeAyah;
  final bool Function(int, int) selected;
  final void Function(int, int) onTap;
  const _OriginalPage({
    required this.page,
    required this.activeSurah,
    required this.activeAyah,
    required this.selected,
    required this.onTap,
  });
  @override
  Widget build(BuildContext context) => FutureBuilder<_PageGeometry>(
    future: _PageGeometry.load(page),
    builder: (context, snapshot) {
      if (snapshot.hasError) {
        return const Text('تعذر فتح صفحة المصحف. أعد فتح التطبيق.');
      }
      if (!snapshot.hasData) {
        return const SizedBox(
          height: 160,
          child: Center(child: CircularProgressIndicator()),
        );
      }
      final geometry = snapshot.data!;
      return Semantics(
        label: 'صفحة المصحف $page',
        child: InteractiveViewer(
          minScale: 1,
          maxScale: 4,
          child: AspectRatio(
            aspectRatio: geometry.width / geometry.height,
            child: LayoutBuilder(
              builder: (context, box) {
                final scale = box.maxWidth / geometry.width;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapUp: (tap) {
                    final point = tap.localPosition / scale;
                    final hits = geometry.rects.where(
                      (r) => Rect.fromLTRB(
                        r[3].toDouble() - 1,
                        r[4].toDouble() - 2,
                        r[5].toDouble() + 1,
                        r[6].toDouble() + 2,
                      ).contains(point),
                    );
                    if (hits.isNotEmpty) {
                      onTap(hits.first[0].toInt(), hits.first[1].toInt());
                    }
                  },
                  child: Stack(
                    children: [
                      for (final rect in geometry.rects)
                        if (selected(rect[0].toInt(), rect[1].toInt()) ||
                            (rect[0] == activeSurah && rect[1] == activeAyah))
                          Positioned(
                            left: (rect[3].toDouble() - 1) * scale,
                            top: (rect[4].toDouble() - 2) * scale,
                            width: (rect[5] - rect[3] + 2) * scale,
                            height: (rect[6] - rect[4] + 4) * scale,
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(3),
                                color:
                                    rect[0] == activeSurah &&
                                        rect[1] == activeAyah
                                    ? AdultColors.goldAccent.withValues(
                                        alpha: .5,
                                      )
                                    : AdultColors.primaryGreen.withValues(
                                        alpha: .045,
                                      ),
                              ),
                            ),
                          ),
                      Positioned.fill(
                        child: SvgPicture.asset(
                          'assets/mushaf/${page.toString().padLeft(3, '0')}.svg',
                          key: ValueKey('original-mushaf-page-$page'),
                          fit: BoxFit.fill,
                          excludeFromSemantics: true,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      );
    },
  );
}

class _TajweedLegend extends StatelessWidget {
  const _TajweedLegend();

  static const Map<String, Color> _items = <String, Color>{
    'مد': Color(0xFFD9822B),
    'غنة': Color(0xFF00897B),
    'قلقة': Color(0xFF2E7D32),
    'إخفاء': Color(0xFF1E88E5),
    'إدغام': Color(0xFF8E24AA),
    'إقلاب': Color(0xFFC62828),
    'همزة وصل': Color(0xFF9AA0A6),
  };

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 10,
    runSpacing: 4,
    alignment: WrapAlignment.center,
    children: [
      for (final entry in _items.entries)
        Text(
          entry.key,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.bold,
            color: entry.value,
          ),
        ),
    ],
  );
}
