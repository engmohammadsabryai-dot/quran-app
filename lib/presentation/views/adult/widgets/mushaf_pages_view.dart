import 'package:flutter/material.dart';

import '../../../../data/datasources/local/mushaf_page_store.dart';
import '../../mushaf_download_screen.dart';

/// One page of the Madani mushaf as a bundled image.
///
/// The 604 page images live in `assets/mushaf_pages/NNN.webp` and are fetched
/// and compressed at build time (see `.github/workflows/build_apk.yml`).
class MushafPageImage extends StatelessWidget {
  final int pageNumber;
  final BoxFit fit;

  /// The big build ships the artwork inside the app; the light build downloads
  /// it once and keeps it on the device.
  static const bool bundled = bool.fromEnvironment('BUNDLE_PAGES');

  const MushafPageImage({
    super.key,
    required this.pageNumber,
    this.fit = BoxFit.contain,
  });

  static String assetFor(int pageNumber) =>
      'assets/mushaf_pages/${pageNumber.toString().padLeft(3, '0')}.webp';

  @override
  Widget build(BuildContext context) {
    if (bundled) {
      return Image.asset(
        assetFor(pageNumber),
        fit: fit,
        filterQuality: FilterQuality.medium,
        errorBuilder: (context, error, stack) =>
            _MissingPage(pageNumber: pageNumber),
      );
    }
    final store = MushafPageStore.instance;
    final file = store.fileFor(pageNumber);
    if (file != null && store.has(pageNumber)) {
      return Image.file(
        file,
        fit: fit,
        filterQuality: FilterQuality.medium,
        errorBuilder: (context, error, stack) =>
            _MissingPage(pageNumber: pageNumber),
      );
    }
    // A build that ships the pages inside the app reads them from the bundle
    // even before the on-device store is ready; when the asset is not there
    // the placeholder below is what the reader sees.
    return Image.asset(
      assetFor(pageNumber),
      fit: fit,
      filterQuality: FilterQuality.medium,
      errorBuilder: (context, error, stack) =>
          _MissingPage(pageNumber: pageNumber),
    );
  }
}

class _MissingPage extends StatelessWidget {
  final int pageNumber;
  const _MissingPage({required this.pageNumber});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.download_for_offline_outlined, size: 34),
          const SizedBox(height: 8),
          Text(
            'صفحة $pageNumber محتاجة تتحمّل أول مرة',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: Color(0xFF6B7A71)),
          ),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: () => MushafDownloadScreen.show(context),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF1B4D3E),
              minimumSize: const Size(0, 44),
            ),
            child: const Text('تحميل المصحف'),
          ),
        ],
      ),
    ),
  );
}

/// A swipeable reader over the whole mushaf, one bundled page at a time.
class MushafPagesView extends StatefulWidget {
  /// Width over height of one scanned Madinah page. Taken from the shipped
  /// page file itself: assets/mushaf_pages/042.webp is 900x1294.
  static const double pageAspectRatio = 900 / 1294;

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
  late PageController _controller;
  late int _page;
  bool _zoomed = false;

  @override
  void initState() {
    super.initState();
    _page = widget.initialPage.clamp(1, 604);
    _controller = PageController(initialPage: _page - 1);
  }

  @override
  void didUpdateWidget(covariant MushafPagesView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final target = widget.initialPage.clamp(1, 604);
    if (target == _page) return;
    // A search jump or a new selection must move the open page, not leave the
    // reader on whatever page the widget was first built with.
    _page = target;
    if (_controller.hasClients) {
      _controller.jumpToPage(target - 1);
    } else {
      _controller.dispose();
      _controller = PageController(initialPage: target - 1);
    }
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
          child: Stack(
            children: [
              Positioned.fill(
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
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                child: Center(
                  child: _ArrowButton(
                    icon: Icons.chevron_right,
                    onTap: () => _go(-1),
                    label: 'الصفحة السابقة',
                  ),
                ),
              ),
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                child: Center(
                  child: _ArrowButton(
                    icon: Icons.chevron_left,
                    onTap: () => _go(1),
                    label: 'الصفحة التالية',
                  ),
                ),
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
