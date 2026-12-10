import 'dart:async';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// One shared voice-recording sheet for the kids garden and the adult home.
///
/// It records the learner's own recitation with the device microphone, keeps
/// the clip in the app's documents directory and plays it back next to the
/// teacher's recitation so the learner can compare.
class VoiceRecordingSheet extends StatefulWidget {
  const VoiceRecordingSheet({super.key, this.hint});

  final String? hint;

  static Future<void> show(BuildContext context, {String? hint}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => VoiceRecordingSheet(hint: hint),
    );
  }

  @override
  State<VoiceRecordingSheet> createState() => _VoiceRecordingSheetState();
}

class _VoiceRecordingSheetState extends State<VoiceRecordingSheet> {
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();

  bool _recording = false;
  bool _busy = false;
  String? _clipPath;
  String? _message;
  Duration _clipLength = Duration.zero;

  @override
  void initState() {
    super.initState();
    _message = widget.hint ?? 'اضغط «ابدأ التسجيل» واتلُ الآية، وبعدها قارن تلاوتك بالشيخ.';
  }

  @override
  void dispose() {
    _recorder.dispose();
    _player.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    setState(() {
      _busy = true;
      _message = 'بنجهّز الميكروفون...';
    });
    try {
      if (!await _recorder.hasPermission()) {
        setState(() {
          _busy = false;
          _message = 'التطبيق محتاج إذن الميكروفون. افتح إعدادات الجهاز واسمح للتطبيق بالميكروفون.';
        });
        return;
      }
      final dir = await getApplicationDocumentsDirectory();
      final folder = Directory(p.join(dir.path, 'recordings'));
      if (!folder.existsSync()) folder.createSync(recursive: true);
      final path = p.join(
        folder.path,
        'tilawa_${DateTime.now().millisecondsSinceEpoch}.m4a',
      );
      await _recorder.start(const RecordConfig(), path: path);
      setState(() {
        _busy = false;
        _recording = true;
        _clipPath = null;
        _message = 'بنسجّل دلوقتي... اتلُ الآية وبعدين اضغط «وقّف التسجيل».';
      });
    } catch (e) {
      setState(() {
        _busy = false;
        _recording = false;
        _message = 'مش قادر أبدأ التسجيل على الجهاز ده.';
      });
    }
  }

  Future<void> _stop() async {
    setState(() => _busy = true);
    try {
      final path = await _recorder.stop();
      if (path != null) {
        await _player.setFilePath(path);
        final length = _player.duration ?? Duration.zero;
        setState(() {
          _clipPath = path;
          _clipLength = length;
          _message = 'تم التسجيل. اسمع نفسك وقارن بالمنشاوي المعلّم.';
        });
      } else {
        setState(() => _message = 'التسجيل مطلعش فاضي، جرّب تاني.');
      }
    } catch (e) {
      setState(() => _message = 'حصلت مشكلة في حفظ التسجيل.');
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
          _recording = false;
        });
      }
    }
  }

  Future<void> _playClip() async {
    if (_clipPath == null) return;
    if (_player.playing) {
      await _player.pause();
    } else {
      if (_player.processingState == ProcessingState.completed) {
        await _player.seek(Duration.zero);
      }
      await _player.play();
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasClip = _clipPath != null;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'سجّل تلاوتك',
              style: theme.textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _recording
                    ? theme.colorScheme.errorContainer
                    : theme.colorScheme.surfaceContainerHighest,
                border: Border.all(
                  color: _recording
                      ? theme.colorScheme.error
                      : theme.colorScheme.outlineVariant,
                  width: 2,
                ),
              ),
              child: Icon(
                _recording ? Icons.stop_rounded : Icons.mic_none_rounded,
                size: 44,
                color: _recording
                    ? theme.colorScheme.error
                    : theme.colorScheme.primary,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _message ?? '',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _busy ? null : (_recording ? _stop : _start),
                    icon: Icon(
                      _recording ? Icons.stop_rounded : Icons.mic_rounded,
                    ),
                    label: Text(_recording ? 'وقّف التسجيل' : 'ابدأ التسجيل'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: hasClip && !_busy ? _playClip : null,
                    icon: Icon(
                      _player.playing ? Icons.pause_rounded : Icons.play_arrow,
                    ),
                    label: const Text('اسمع نفسك'),
                  ),
                ),
              ],
            ),
            if (hasClip) ...[
              const SizedBox(height: 12),
              Text(
                _clipLength == Duration.zero
                    ? 'التسجيل محفوظ على الجهاز.'
                    : 'مدة التسجيل: ${_clipLength.inSeconds} ثانية.',
                style: theme.textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 8),
            Text(
              'التسجيل بيتحفظ على الجهاز بس ومش بيتبعت لأي مكان.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
