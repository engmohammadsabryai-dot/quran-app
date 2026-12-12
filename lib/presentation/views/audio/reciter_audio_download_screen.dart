import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../data/datasources/local/reciter_audio_store.dart';

/// «نزّل صوت الشيخ» — one button, the real size, and a progress bar. What has
/// already arrived is kept, so stopping and coming back continues the rest.
class ReciterAudioDownloadScreen extends StatefulWidget {
  final ReciterInfo reciter;
  const ReciterAudioDownloadScreen({super.key, required this.reciter});

  static Future<void> show(BuildContext context, ReciterInfo reciter) =>
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => ReciterAudioDownloadScreen(reciter: reciter),
        ),
      );

  @override
  State<ReciterAudioDownloadScreen> createState() =>
      _ReciterAudioDownloadScreenState();
}

class _ReciterAudioDownloadScreenState
    extends State<ReciterAudioDownloadScreen> {
  final ReciterAudioStore _store = ReciterAudioStore.instance;

  bool _running = false;
  bool _measuring = false;
  bool _cancelRequested = false;
  int _surahs = 0;
  int _received = 0;
  int _total = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final done = await _store.downloadedSurahs(widget.reciter.id);
    final bytes = await _store.storedBytes(widget.reciter.id);
    if (!mounted) return;
    setState(() {
      _surahs = done;
      _received = bytes;
    });
    if (_total == 0) await _measure();
  }

  Future<void> _measure() async {
    if (_measuring) return;
    setState(() => _measuring = true);
    final total = await _store.measure(
      urlFor: (surah) => widget.reciter.getSurahAudioUrl(surah),
    );
    if (!mounted) return;
    setState(() {
      _total = total;
      _measuring = false;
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
        reciterId: widget.reciter.id,
        urlFor: (surah) => widget.reciter.getSurahAudioUrl(surah),
        totalBytes: _total,
        isCancelled: () => _cancelRequested,
        onProgress: (surahs, received, total) {
          if (!mounted) return;
          setState(() {
            _surahs = surahs;
            _received = received;
            if (total > 0) _total = total;
          });
        },
      );
      if (!mounted) return;
      setState(() => _surahs = done);
    } catch (error) {
      if (mounted) setState(() => _error = '$error');
    } finally {
      if (mounted) setState(() => _running = false);
    }
  }

  String _size(int bytes) {
    if (bytes <= 0) return '—';
    final mb = bytes / (1024 * 1024);
    if (mb >= 1000) return '${(mb / 1024).toStringAsFixed(2)} جيجا';
    return '${mb.toStringAsFixed(0)} ميجا';
  }

  @override
  Widget build(BuildContext context) {
    final complete = _surahs >= ReciterAudioStore.surahCount;
    final progress = _total > 0
        ? (_received / _total).clamp(0.0, 1.0)
        : (_surahs / ReciterAudioStore.surahCount).clamp(0.0, 1.0);
    return Scaffold(
      appBar: AppBar(title: Text('صوت ${widget.reciter.nameArabic}')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                complete
                    ? 'التلاوة كاملة محفوظة على جهازك'
                    : 'نزّل تلاوة الشيخ كاملة (${ReciterAudioStore.surahCount} سورة)',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                complete
                    ? '${_size(_received)} على الجهاز — بتشتغل من غير إنترنت'
                    : 'الحجم ${_measuring ? '…' : _size(_total)} — بيتحمّل مرة واحدة ويفضل على جهازك',
                style: const TextStyle(fontSize: 13, color: Color(0xFF4A5D52)),
              ),
              const SizedBox(height: 20),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: complete ? 1 : progress,
                  minHeight: 12,
                  backgroundColor: const Color(0xFFEDE4CC),
                  color: AdultColors.primaryGreen,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                '$_surahs من ${ReciterAudioStore.surahCount} سورة · ${_size(_received)}'
                '${_total > 0 && !complete ? ' من ${_size(_total)}' : ''}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  'حصلت مشكلة في التحميل: $_error',
                  style: const TextStyle(fontSize: 12, color: Colors.red),
                ),
              ],
              const Spacer(),
              if (!complete)
                FilledButton.icon(
                  onPressed: _running ? null : _start,
                  icon: Icon(_running ? Icons.hourglass_top : Icons.download),
                  label: Text(_running ? 'بيتحمّل…' : 'نزّل التلاوة'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 52),
                    backgroundColor: AdultColors.primaryGreen,
                  ),
                ),
              if (_running) ...[
                const SizedBox(height: 10),
                OutlinedButton(
                  onPressed: () => setState(() => _cancelRequested = true),
                  child: const Text('إيقاف مؤقت (المحمّل بيفضل)'),
                ),
              ],
              if (complete) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    await _store.deleteAll(widget.reciter.id);
                    await _load();
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('امسح التلاوة من الجهاز'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
