import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../../../data/datasources/local/mushaf_page_store.dart';

/// Downloading the mushaf pages for offline reading: how big it is, how far
/// it got, and a stop/resume that keeps what already arrived.
class MushafDownloadScreen extends StatefulWidget {
  const MushafDownloadScreen({super.key});

  static Future<bool?> show(BuildContext context) => Navigator.of(context).push<bool>(
    MaterialPageRoute<bool>(builder: (_) => const MushafDownloadScreen()),
  );

  @override
  State<MushafDownloadScreen> createState() => _MushafDownloadScreenState();
}

class _MushafDownloadScreenState extends State<MushafDownloadScreen> {
  final MushafPageStore _store = MushafPageStore.instance;

  bool _running = false;
  bool _cancelRequested = false;
  int _received = 0;
  int _total = MushafPageStore.approxBytes;
  int _pages = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final pending = await _store.pendingBytes();
    if (!mounted) return;
    setState(() {
      _pages = _store.downloadedPages;
      if (pending > 0) {
        _received = pending;
        _total = pending + MushafPageStore.approxBytes;
      }
    });
  }

  Future<void> _start() async {
    setState(() {
      _running = true;
      _cancelRequested = false;
      _error = null;
    });
    try {
      final done = await _store.download(
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _received = received;
            _total = total;
            _pages = _store.downloadedPages;
          });
        },
        isCancelled: () => _cancelRequested,
      );
      if (!mounted) return;
      setState(() {
        _running = false;
        _pages = _store.downloadedPages;
      });
      if (done) {
        Navigator.of(context).pop(true);
      }
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _running = false;
        _error = 'التحميل وقف. تقدر تكمل من نفس المكان.';
      });
    }
  }

  void _stop() {
    setState(() => _cancelRequested = true);
  }

  String _mb(int bytes) => (bytes / 1048576).toStringAsFixed(1);

  @override
  Widget build(BuildContext context) {
    final complete = _pages >= MushafPageStore.pageCount;
    final progress = _total <= 0 ? 0.0 : (_received / _total).clamp(0.0, 1.0);
    return Scaffold(
      backgroundColor: AdultColors.parchmentBackground,
      appBar: AppBar(
        backgroundColor: AdultColors.parchmentBackground,
        elevation: 0,
        foregroundColor: AdultColors.primaryGreen,
        title: const Text(
          'تحميل المصحف للقراءة بدون إنترنت',
          style: TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE6DCC2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'صفحات المصحف المدني (٦٠٤ صفحة)',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: AdultColors.primaryGreen,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      complete
                          ? 'محمّلة بالكامل على جهازك — تقدر تقرأ بدون إنترنت.'
                          : 'الحجم ${_mb(MushafPageStore.approxBytes)} ميجا. بتتحمّل مرة واحدة وتتخزن على جهازك، وبعدها المصحف بيشتغل أوفلاين.',
                      style: const TextStyle(
                        fontSize: 12.5,
                        height: 1.6,
                        color: Color(0xFF556B5D),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              ClipRRect(
                borderRadius: BorderRadius.circular(999),
                child: LinearProgressIndicator(
                  value: complete ? 1 : progress,
                  minHeight: 12,
                  backgroundColor: const Color(0xFFE8E0CB),
                  valueColor: const AlwaysStoppedAnimation<Color>(
                    AdultColors.goldAccent,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'الصفحات: $_pages من ${MushafPageStore.pageCount}'
                '${_running || _received > 0 ? '  ·  ${_mb(_received)} من ${_mb(_total)} ميجا' : ''}',
                style: const TextStyle(fontSize: 12, color: Color(0xFF6B7A71)),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(
                  _error!,
                  style: const TextStyle(fontSize: 12, color: Color(0xFFC62828)),
                ),
              ],
              const SizedBox(height: 18),
              if (!complete)
                FilledButton(
                  onPressed: _running ? _stop : _start,
                  style: FilledButton.styleFrom(
                    backgroundColor: _running
                        ? const Color(0xFFE7D9AE)
                        : AdultColors.primaryGreen,
                    foregroundColor: _running
                        ? const Color(0xFF3A2C07)
                        : Colors.white,
                    minimumSize: const Size.fromHeight(52),
                  ),
                  child: Text(
                    _running
                        ? 'إيقاف مؤقت'
                        : (_received > 0 ? 'استكمال التحميل' : 'ابدأ التحميل'),
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                ),
              if (complete)
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  style: FilledButton.styleFrom(
                    backgroundColor: AdultColors.primaryGreen,
                    minimumSize: const Size.fromHeight(52),
                  ),
                  child: const Text('تمام، افتح المصحف'),
                ),
              const SizedBox(height: 10),
              if (!complete && _received > 0 && !_running)
                TextButton(
                  onPressed: () async {
                    await _store.discardPartial();
                    if (!mounted) return;
                    setState(() {
                      _received = 0;
                      _total = MushafPageStore.approxBytes;
                    });
                  },
                  child: const Text('إلغاء وحذف التحميل الجزئي'),
                ),
              const Spacer(),
              const Text(
                'الصفحات من مصحف المدينة (KFGQPC). التحميل مرة واحدة فقط، ولو اتقطع بيكمل من حيث وقف.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: Color(0xFF6B7A71)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
