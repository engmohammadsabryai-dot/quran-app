import 'package:flutter/material.dart';

/// One page of the Madani mushaf as a bundled image.
///
/// The 604 page images live in `assets/mushaf_pages/NNN.webp` and are fetched
/// and compressed at build time (see `.github/workflows/build_apk.yml`).
class MushafPageImage extends StatelessWidget {
  final int pageNumber;
  final BoxFit fit;
  const MushafPageImage({super.key, required this.pageNumber, this.fit = BoxFit.contain});

  static String assetFor(int pageNumber) =>
      'assets/mushaf_pages/${pageNumber.toString().padLeft(3, '0')}.webp';

  @override
  Widget build(BuildContext context) => Image.asset(
    assetFor(pageNumber),
    fit: fit,
    filterQuality: FilterQuality.medium,
    errorBuilder: (context, error, stack) => const Center(
      child: Padding(
        padding: EdgeInsets.all(16),
        child: Text(
          'صفحة المصحف غير متوفرة في هذه النسخة',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: Color(0xFF6B7A71)),
        ),
      ),
    ),
  );
}

/// A swipeable reader over the whole mushaf, one bundled page at a time.
class MushafPagesView extends StatefulWidget {
  final int initialPage;
  final void Function(int page)? onPageChanged;
  const MushafPagesView({
    super.key,
    required this.initialPage,
    this.onPageChanged,
  });

  @override
  State<MushafPagesView> createState() => _MushafPagesViewState();
}

class _MushafPagesViewState extends State<MushafPagesView> {
  late final PageController _controller;
  late int _page;
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    _page = widget.initialPage.clamp(1, 604);
    _controller = PageController(initialPage: _page - 1);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _go(int delta) {
    final next = (_page + delta).clamp(1, 604);
    if (next == _page) return;
    setState(() => _zoomed = false);
    _controller.animateToPage(
      next - 1,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: Row(
            children: [
              _ArrowButton(
                icon: Icons.chevron_right,
                onTap: () => _go(-1),
                label: 'الصفحة السابقة',
              ),
              Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _zoomed = !_zoomed),
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: 604,
                    onPageChanged: (index) {
                      setState(() => _page = index + 1);
                      widget.onPageChanged?.call(index + 1);
                    },
                    itemBuilder: (context, index) => Container(
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFFDF6),
                        border: Border.all(color: const Color(0xFFE7D9AE)),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: _zoomed
                          ? InteractiveViewer(
                              maxScale: 4,
                              child: MushafPageImage(
                                pageNumber: index + 1,
                                fit: BoxFit.fitWidth,
                              ),
                            )
                          : MushafPageImage(pageNumber: index + 1),
                    ),
                  ),
                ),
              ),
              _ArrowButton(
                icon: Icons.chevron_left,
                onTap: () => _go(1),
                label: 'الصفحة التالية',
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'صفحة $_page من ٦٠٤',
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: Color(0xFF6B7A71),
            ),
          ),
        ),
      ],
    );
  }
}

class _ArrowButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String label;
  const _ArrowButton({
    required this.icon,
    required this.onTap,
    required this.label,
  });

  @override
  Widget build(BuildContext context) => IconButton(
    onPressed: onTap,
    icon: Icon(icon, size: 22),
    color: const Color(0xFF1B4D3E),
    tooltip: label,
    visualDensity: VisualDensity.compact,
  );
}
