import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// One shared voice-recording sheet for the kids garden and the adult home.
///
/// It records the learner's own recitation with the device microphone, keeps
/// the clip in the app's documents directory and plays it back next to the
/// teacher's recitation so the learner can compare. Older clips stay in the
/// same folder and can be replayed or deleted from the "تسجيلاتي" list.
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

class _VoiceRecordingSheetState extends State<VoiceRecordingSheet>
    with SingleTickerProviderStateMixin {
  static const int _maxSeconds = 60;

  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    lowerBound: 0.92,
    upperBound: 1.08,
  );

  StreamSubscription<PlayerState>? _playerSub;
  Timer? _ticker;

  bool _recording = false;
  bool _busy = false;
  int _elapsedSeconds = 0;
  String? _clipPath;
  String? _playingPath;
  String? _message;
  Duration _clipLength = Duration.zero;
  List<File> _saved = const <File>[];

  @override
  void initState() {
    super.initState();
    _message = widget.hint ??
        'اضغط «ابدأ التسجيل» واتلُ الآية، وبعدها قارن تلاوتك بالشيخ.';
    _pulse.value = 1;
    _playerSub = _player.playerStateStream.listen((_) {
      if (mounted) setState(() {});
    });
    _loadSaved();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _playerSub?.cancel();
    _pulse.dispose();
    if (_recording) {
      // Closing the sheet mid-recording must not leave the mic running.
      unawaited(_recorder.stop());
    }
    _recorder.dispose();
    _player.dispose();
    super.dispose();
  }

  Future<Directory?> _recordingsFolder({bool create = false}) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final folder = Directory(p.join(dir.path, 'recordings'));
      if (create && !folder.existsSync()) {
        folder.createSync(recursive: true);
      }
      return folder;
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadSaved() async {
    final folder = await _recordingsFolder();
    if (folder == null || !folder.existsSync()) return;
    final files = folder
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.m4a'))
        .toList();
    files.sort(
      (a, b) => b.statSync().modified.compareTo(a.statSync().modified),
    );
    if (!mounted) return;
    setState(() => _saved = files);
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
          _message =
              'التطبيق محتاج إذن الميكروفون. افتح إعدادات الجهاز واسمح للتطبيق بالميكروفون.';
        });
        return;
      }
      final folder = await _recordingsFolder(create: true);
      if (folder == null) {
        setState(() {
          _busy = false;
          _message = 'مش قادر أوصل لمكان حفظ التسجيلات على الجهاز.';
        });
        return;
      }
      final path = p.join(
        folder.path,
        'tilawa_${DateTime.now().millisecondsSinceEpoch}.m4a',
      );
      await _player.stop();
      await _recorder.start(const RecordConfig(), path: path);
      _ticker?.cancel();
      _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        setState(() => _elapsedSeconds += 1);
        if (_elapsedSeconds >= _maxSeconds) {
          timer.cancel();
          _stop();
        }
      });
      _pulse.repeat(reverse: true);
      setState(() {
        _busy = false;
        _recording = true;
        _clipPath = null;
        _playingPath = null;
        _clipLength = Duration.zero;
        _elapsedSeconds = 0;
        _message = 'بنسجّل دلوقتي... اتلُ الآية وبعدين اضغط «وقّف التسجيل».';
      });
    } catch (e) {
      _ticker?.cancel();
      _pulse.stop();
      _pulse.value = 1;
      setState(() {
        _busy = false;
        _recording = false;
        _message = 'مش قادر أبدأ التسجيل على الجهاز ده.';
      });
    }
  }

  Future<void> _stop() async {
    _ticker?.cancel();
    _ticker = null;
    _pulse.stop();
    _pulse.value = 1;
    setState(() => _busy = true);
    try {
      final path = await _recorder.stop();
      if (path != null) {
        await _player.setFilePath(path);
        final length = _player.duration ?? Duration.zero;
        if (mounted) {
          setState(() {
            _clipPath = path;
            _clipLength = length;
            _message = 'تم التسجيل. اسمع نفسك وقارن بالمنشاوي المعلّم.';
          });
        }
        await _loadSaved();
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

  Future<void> _togglePlay(String path) async {
    if (_busy || _recording) return;
    try {
      if (_playingPath == path && _player.playing) {
        await _player.pause();
        if (mounted) setState(() {});
        return;
      }
      if (_playingPath != path) {
        await _player.setFilePath(path);
      } else if (_player.processingState == ProcessingState.completed) {
        await _player.seek(Duration.zero);
      }
      await _player.play();
      if (mounted) {
        setState(() {
          _playingPath = path;
          if (_clipPath == null) _clipPath = path;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _message = 'مش قادر أشغّل التسجيل ده.');
      }
    }
  }

  Future<void> _delete(String path) async {
    if (_playingPath == path) {
      await _player.stop();
      _playingPath = null;
    }
    try {
      final file = File(path);
      if (file.existsSync()) file.deleteSync();
      if (_clipPath == path) _clipPath = null;
      setState(() => _message = 'اتمسح التسجيل.');
      await _loadSaved();
    } catch (e) {
      setState(() => _message = 'مش قادر أمسح التسجيل ده.');
    }
  }

  String _clock(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _label(File file) {
    final stamp = file.statSync().modified;
    final d = stamp.day.toString().padLeft(2, '0');
    final mo = stamp.month.toString().padLeft(2, '0');
    final h = stamp.hour.toString().padLeft(2, '0');
    final mi = stamp.minute.toString().padLeft(2, '0');
    return '$d/$mo — $h:$mi';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasClip = _clipPath != null;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: SingleChildScrollView(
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
              ScaleTransition(
                scale: _pulse,
                child: Container(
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
              ),
              const SizedBox(height: 10),
              Text(
                _recording
                    ? '${_clock(_elapsedSeconds)} / ${_clock(_maxSeconds)}'
                    : (hasClip && _clipLength != Duration.zero
                        ? 'مدة التسجيل: ${_clipLength.inSeconds} ثانية'
                        : ''),
                style: theme.textTheme.titleMedium?.copyWith(
                  color: _recording
                      ? theme.colorScheme.error
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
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
                      onPressed: hasClip && !_busy && !_recording
                          ? () => _togglePlay(_clipPath!)
                          : null,
                      icon: Icon(
                        _playingPath == _clipPath && _player.playing
                            ? Icons.pause_rounded
                            : Icons.play_arrow,
                      ),
                      label: const Text('اسمع نفسك'),
                    ),
                  ),
                ],
              ),
              if (_saved.isNotEmpty) ...[
                const SizedBox(height: 18),
                Row(
                  children: [
                    Icon(
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';

/// One shared voice-recording sheet for the kids garden and the adult home.
///
/// It records the learner's own recitation with the device microphone, keeps
/// the clip in the app's documents directory and plays it back next to the
/// teacher's recitation so the learner can compare. Older clips stay in the
/// same folder and can be replayed or deleted from the "تسجيلاتي" list.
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

class _VoiceRecordingSheetState extends State<VoiceRecordingSheet>
    with SingleTickerProviderStateMixin {
  static const int _maxSeconds = 60;

  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();

  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    lowerBound: 0.92,
    upperBound: 1.08,
  );

  StreamSubscription<PlayerState>? _playerSub;
  Timer? _ticker;

  bool _recording = false;
  bool _busy = false;
  int _elapsedSeconds = 0;
  String? _clipPath;
  String? _playingPath;
  String? _message;
  Duration _clipLength = Duration.zero;
  List<File> _saved = const <File>[];

  @override
  void initState() {
    super.initState();
    _message = widget.hint ??
        'اضغط «ابدأ التسجيل» واتلُ الآية، وبعدها قارن تلاوتك بالشيخ.';
    _pulse.value = 1;
    _playerSub = _player.playerStateStream.listen((_) {
      if (mounted) setState(() {});
    });
    _loadSaved();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _playerSub?.cancel();
    _pulse.dispose();
    if (_recording) {
      // Closing the sheet mid-recording must not leave the mic running.
      unawaited(_recorder.stop());
    }
    _recorder.dispose();
    _player.dispose();
    super.dispose();
  }

  Future<Directory?> _recordingsFolder({bool create = false}) async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final folder = Directory(p.join(dir.path, 'recordings'));
      if (create && !folder.existsSync()) {
        folder.createSync(recursive: true);
      }
      return folder;
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadSaved() async {
    final folder = await _recordingsFolder();
    if (folder == null || !folder.existsSync()) return;
    final files = folder
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.m4a'))
        .toList();
    files.sort(
      (a, b) => b.statSync().modified.compareTo(a.statSync().modified),
    );
    if (!mounted) return;
    setState(() => _saved = files);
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
          _message =
              'التطبيق محتاج إذن الميكروفون. افتح إعدادات الجهاز واسمح للتطبيق بالميكروفون.';
        });
        return;
      }
      final folder = await _recordingsFolder(create: true);
      if (folder == null) {
        setState(() {
          _busy = false;
          _message = 'مش قادر أوصل لمكان حفظ التسجيلات على الجهاز.';
        });
        return;
      }
      final path = p.join(
        folder.path,
        'tilawa_${DateTime.now().millisecondsSinceEpoch}.m4a',
      );
      await _player.stop();
      await _recorder.start(const RecordConfig(), path: path);
      _ticker?.cancel();
      _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (!mounted) {
          timer.cancel();
          return;
        }
        setState(() => _elapsedSeconds += 1);
        if (_elapsedSeconds >= _maxSeconds) {
          timer.cancel();
          _stop();
        }
      });
      _pulse.repeat(reverse: true);
      setState(() {
        _busy = false;
        _recording = true;
        _clipPath = null;
        _playingPath = null;
        _clipLength = Duration.zero;
        _elapsedSeconds = 0;
        _message = 'بنسجّل دلوقتي... اتلُ الآية وبعدين اضغط «وقّف التسجيل».';
      });
    } catch (e) {
      _ticker?.cancel();
      _pulse.stop();
      _pulse.value = 1;
      setState(() {
        _busy = false;
        _recording = false;
        _message = 'مش قادر أبدأ التسجيل على الجهاز ده.';
      });
    }
  }

  Future<void> _stop() async {
    _ticker?.cancel();
    _ticker = null;
    _pulse.stop();
    _pulse.value = 1;
    setState(() => _busy = true);
    try {
      final path = await _recorder.stop();
      if (path != null) {
        await _player.setFilePath(path);
        final length = _player.duration ?? Duration.zero;
        if (mounted) {
          setState(() {
            _clipPath = path;
            _clipLength = length;
            _message = 'تم التسجيل. اسمع نفسك وقارن بالمنشاوي المعلّم.';
          });
        }
        await _loadSaved();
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

  Future<void> _togglePlay(String path) async {
    if (_busy || _recording) return;
    try {
      if (_playingPath == path && _player.playing) {
        await _player.pause();
        if (mounted) setState(() {});
        return;
      }
      if (_playingPath != path) {
        await _player.setFilePath(path);
      } else if (_player.processingState == ProcessingState.completed) {
        await _player.seek(Duration.zero);
      }
      await _player.play();
      if (mounted) {
        setState(() {
          _playingPath = path;
          if (_clipPath == null) _clipPath = path;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _message = 'مش قادر أشغّل التسجيل ده.');
      }
    }
  }

  Future<void> _delete(String path) async {
    if (_playingPath == path) {
      await _player.stop();
      _playingPath = null;
    }
    try {
      final file = File(path);
      if (file.existsSync()) file.deleteSync();
      if (_clipPath == path) _clipPath = null;
      if (!mounted) return;
      setState(() => _message = 'اتمسح التسجيل.');
      await _loadSaved();
    } catch (e) {
      if (mounted) setState(() => _message = 'مش قادر أمسح التسجيل ده.');
    }
  }

  String _clock(int seconds) {
    final m = (seconds ~/ 60).toString().padLeft(2, '0');
    final s = (seconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  String _label(File file) {
    final stamp = file.statSync().modified;
    final d = stamp.day.toString().padLeft(2, '0');
    final mo = stamp.month.toString().padLeft(2, '0');
    final h = stamp.hour.toString().padLeft(2, '0');
    final mi = stamp.minute.toString().padLeft(2, '0');
    return '$d/$mo — $h:$mi';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasClip = _clipPath != null;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: SingleChildScrollView(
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
              ScaleTransition(
                scale: _pulse,
                child: Container(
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
              ),
              const SizedBox(height: 10),
              Text(
                _recording
                    ? '${_clock(_elapsedSeconds)} / ${_clock(_maxSeconds)}'
                    : (hasClip && _clipLength != Duration.zero
                        ? 'مدة التسجيل: ${_clipLength.inSeconds} ثانية'
                        : ''),
                style: theme.textTheme.titleMedium?.copyWith(
                  color: _recording
                      ? theme.colorScheme.error
                      : theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 10),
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
                      onPressed: hasClip && !_busy && !_recording
                          ? () => _togglePlay(_clipPath!)
                          : null,
                      icon: Icon(
                        _playingPath == _clipPath && _player.playing
                            ? Icons.pause_rounded
                            : Icons.play_arrow,
                      ),
                      label: const Text('اسمع نفسك'),
                    ),
                  ),
                ],
              ),
              if (_saved.isNotEmpty) ...[
                const SizedBox(height: 18),
                Row(
                  children: [
                    Icon(
                      Icons.library_music_outlined,
                      size: 18,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'تسجيلاتي (${_saved.length})',
                      style: theme.textTheme.titleSmall,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 180),
                  child: ListView.builder(
                    shrinkWrap: true,
                    itemCount: _saved.length,
                    itemBuilder: (context, index) {
                      final file = _saved[index];
                      final playing =
                          _playingPath == file.path && _player.playing;
                      return ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: IconButton(
                          icon: Icon(
                            playing
                                ? Icons.pause_circle_filled
                                : Icons.play_circle_fill,
                          ),
                          color: theme.colorScheme.primary,
                          onPressed: _busy || _recording
                              ? null
                              : () => _togglePlay(file.path),
                        ),
                        title: Text(
                          _label(file),
                          style: theme.textTheme.bodyMedium,
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline),
                          onPressed: _recording
                              ? null
                              : () => _delete(file.path),
                        ),
                      );
                    },
                  ),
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
      ),
    );
  }
    }
