import 'dart:async';
import 'dart:io';
import 'dart:convert';
import 'package:flutter/services.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:rxdart/rxdart.dart';

import '../constants/app_constants.dart';
import '../network/dio_client.dart';
import 'quran_foundation_audio.dart';
import 'quran_audio_handler.dart';
import 'audio_player_port.dart';
import 'repetition_cursor.dart';

class AyahPlaybackItem {
  final int surahNumber;
  final int ayahNumber;
  final String surahArabicName;
  final String textArabic;
  final bool isWholeSurah;

  const AyahPlaybackItem({
    required this.surahNumber,
    required this.ayahNumber,
    required this.surahArabicName,
    this.textArabic = '',
    this.isWholeSurah = false,
  });

  String get id =>
      isWholeSurah ? '${surahNumber}_surah' : '${surahNumber}_$ayahNumber';
}

class PlaybackProgressState {
  final AyahPlaybackItem? currentItem;
  final int currentAyahIndex;
  final int totalAyahs;
  final int currentAyahRepeatCount; // 1 to N
  final int targetAyahRepeats; // N
  final int currentPortionCycle; // 1 to M
  final int targetPortionCycles; // M
  final int intervalDelaySeconds; // T
  final bool isInIntervalDelay;
  final int intervalSecondsRemaining;
  final bool isPlaying;
  final bool isBuffering;
  final Duration position;
  final Duration duration;
  final ReciterInfo reciter;
  final bool autoDownload;
  final String? errorMessage;
  int? get highlightedAyah =>
      isPlaying &&
          !isBuffering &&
          !isInIntervalDelay &&
          currentItem?.isWholeSurah != true
      ? currentItem?.ayahNumber
      : null;

  const PlaybackProgressState({
    this.currentItem,
    this.currentAyahIndex = 0,
    this.totalAyahs = 0,
    this.currentAyahRepeatCount = 1,
    this.targetAyahRepeats = 3,
    this.currentPortionCycle = 1,
    this.targetPortionCycles = 1,
    this.intervalDelaySeconds = 2,
    this.isInIntervalDelay = false,
    this.intervalSecondsRemaining = 0,
    this.isPlaying = false,
    this.isBuffering = false,
    this.position = Duration.zero,
    this.duration = Duration.zero,
    required this.reciter,
    this.autoDownload = false,
    this.errorMessage,
  });

  PlaybackProgressState copyWith({
    AyahPlaybackItem? currentItem,
    int? currentAyahIndex,
    int? totalAyahs,
    int? currentAyahRepeatCount,
    int? targetAyahRepeats,
    int? currentPortionCycle,
    int? targetPortionCycles,
    int? intervalDelaySeconds,
    bool? isInIntervalDelay,
    int? intervalSecondsRemaining,
    bool? isPlaying,
    bool? isBuffering,
    Duration? position,
    Duration? duration,
    ReciterInfo? reciter,
    bool? autoDownload,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PlaybackProgressState(
      currentItem: currentItem ?? this.currentItem,
      currentAyahIndex: currentAyahIndex ?? this.currentAyahIndex,
      totalAyahs: totalAyahs ?? this.totalAyahs,
      currentAyahRepeatCount:
          currentAyahRepeatCount ?? this.currentAyahRepeatCount,
      targetAyahRepeats: targetAyahRepeats ?? this.targetAyahRepeats,
      currentPortionCycle: currentPortionCycle ?? this.currentPortionCycle,
      targetPortionCycles: targetPortionCycles ?? this.targetPortionCycles,
      intervalDelaySeconds: intervalDelaySeconds ?? this.intervalDelaySeconds,
      isInIntervalDelay: isInIntervalDelay ?? this.isInIntervalDelay,
      intervalSecondsRemaining:
          intervalSecondsRemaining ?? this.intervalSecondsRemaining,
      isPlaying: isPlaying ?? this.isPlaying,
      isBuffering: isBuffering ?? this.isBuffering,
      position: position ?? this.position,
      duration: duration ?? this.duration,
      reciter: reciter ?? this.reciter,
      autoDownload: autoDownload ?? this.autoDownload,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class HybridAudioPlayerService {
  final AudioPlayerPort _player;
  final NetworkClient _networkClient;
  final QuranFoundationAudio _foundationAudio;
  final Future<AudioSource> Function(ReciterInfo, AyahPlaybackItem)?
  sourceResolver;
  final RepetitionCursor _cursor = RepetitionCursor();
  QuranAudioHandler? _audioHandler;
  ReciterInfo _currentReciter = AppConstants.availableReciters.firstWhere(
    (r) => r.id == 'husary_murattal',
  );
  int _intervalDelaySeconds = 2;
  // Cache every ayah that plays so the app works offline afterwards.
  bool _autoDownloadEnabled = true;
  List<AyahPlaybackItem> _queue = [];
  List<AyahPlaybackItem> _requestedQueue = [];
  final BehaviorSubject<PlaybackProgressState> _progressSubject =
      BehaviorSubject();
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  Timer? _delayTimer;
  int _remainingDelay = 0;
  int _generation = 0;
  int _completedGeneration = -1;
  String? _loadedKey;
  bool _wantsPlaying = false;
  bool _isDisposed = false;
  bool _resumeAfterInterruption = false;
  bool _completionArmed = false;
  bool _preparingSource = false;
  final Map<String, List<dynamic>> _timings = {};
  Map<String, dynamic>? _azzawiSourceOffsets;

  AudioPlayer get player => (_player as JustAudioPort).player;
  Stream<PlaybackProgressState> get progressStream => _progressSubject.stream;
  PlaybackProgressState get currentState => _progressSubject.value;
  String get _currentKey => '${_currentReciter.id}:${_queue[_cursor.index].id}';

  HybridAudioPlayerService({
    AudioPlayer? player,
    AudioPlayerPort? backend,
    NetworkClient? networkClient,
    QuranFoundationAudio? foundationAudio,
    this.sourceResolver,
    bool configureSession = true,
  }) : _player = backend ?? JustAudioPort(player ?? AudioPlayer()),
       _networkClient = networkClient ?? NetworkClient(),
       _foundationAudio = foundationAudio ?? QuranFoundationAudio() {
    _progressSubject.add(PlaybackProgressState(reciter: _currentReciter));
    _subscriptions.add(
      _player.playerStateStream.listen((state) {
        if (_isDisposed) return;
        _emit(
          currentState.copyWith(
            isPlaying: _wantsPlaying,
            isBuffering:
                _preparingSource ||
                state.processingState == ProcessingState.loading ||
                state.processingState == ProcessingState.buffering,
          ),
        );
        // stop() retains the old source's completed processing state. Only a
        // source that actually entered playback may advance the verse cursor.
        if (_wantsPlaying &&
            _loadedKey != null &&
            state.playing &&
            state.processingState == ProcessingState.ready) {
          _completionArmed = true;
        }
        if (_wantsPlaying &&
            _completionArmed &&
            _loadedKey != null &&
            state.playing &&
            state.processingState == ProcessingState.completed &&
            _completedGeneration != _generation) {
          _completionArmed = false;
          _completedGeneration = _generation;
          final completedToken = _generation;
          scheduleMicrotask(() {
            if (!_isDisposed &&
                _wantsPlaying &&
                completedToken == _generation) {
              _onCompleted();
            }
          });
        }
      }),
    );
    _subscriptions.add(
      _player.positionStream.listen((p) {
        if (!_isDisposed && !_preparingSource && _loadedKey != null) {
          _emit(currentState.copyWith(position: p));
        }
      }),
    );
    _subscriptions.add(
      _player.durationStream.listen((d) {
        if (!_isDisposed) {
          _audioHandler?.updateDuration(d);
          _emit(currentState.copyWith(duration: d ?? Duration.zero));
        }
      }),
    );
    if (configureSession) unawaited(_configureSession());
  }

  Future<void> _configureSession() async {
    try {
      final session = await AudioSession.instance;
      await session.configure(const AudioSessionConfiguration.speech());
      if (_isDisposed) return;
      _subscriptions.add(
        session.interruptionEventStream.listen((event) {
          if (event.begin) {
            _resumeAfterInterruption = _wantsPlaying;
            unawaited(pause());
          } else if (_resumeAfterInterruption &&
              event.type != AudioInterruptionType.unknown) {
            _resumeAfterInterruption = false;
            unawaited(play());
          }
        }),
      );
      _subscriptions.add(
        session.becomingNoisyEventStream.listen((_) {
          _resumeAfterInterruption = false;
          unawaited(pause());
        }),
      );
    } catch (e) {
      debugPrint('Audio session: $e');
    }
  }

  void attachAudioHandler(QuranAudioHandler handler) {
    _audioHandler = handler;
    handler.onSkipNext = skipNext;
    handler.onSkipPrevious = skipPrevious;
    handler.onPlay = play;
    handler.onPause = pause;
    handler.onStop = stop;
  }

  void _emit(PlaybackProgressState value) {
    if (!_isDisposed) {
      _progressSubject.add(value);
      _audioHandler?.updateEnginePlayback(
        value.isPlaying,
        value.isInIntervalDelay,
      );
    }
  }

  void setRepetitionSettings({
    int? ayahRepeats,
    int? portionCycles,
    int? intervalDelay,
    ReciterInfo? reciter,
    bool? autoDownload,
  }) {
    if (ayahRepeats != null) _cursor.repeats = ayahRepeats.clamp(1, 50);
    if (portionCycles != null) _cursor.cycles = portionCycles.clamp(1, 30);
    if (intervalDelay != null) {
      _intervalDelaySeconds = intervalDelay.clamp(0, 15);
    }
    if (autoDownload != null) _autoDownloadEnabled = autoDownload;
    final changed = reciter != null && reciter.id != _currentReciter.id;
    final previousItem = currentState.currentItem;
    if (reciter != null) _currentReciter = reciter;
    if (changed) {
      _generation++;
      _completionArmed = false;
      _loadedKey = null;
      _delayTimer?.cancel();
      _remainingDelay = 0;
      _queue = _playbackItems(_requestedQueue);
      final initial = _queue.indexWhere(
        (a) =>
            a.surahNumber == previousItem?.surahNumber &&
            (a.isWholeSurah ||
                previousItem?.isWholeSurah == true ||
                a.ayahNumber == previousItem?.ayahNumber),
      );
      _cursor.reset(
        length: _queue.length,
        startIndex: initial < 0 ? 0 : initial,
      );
    }
    _emit(
      currentState.copyWith(
        reciter: _currentReciter,
        targetAyahRepeats: _cursor.repeats,
        targetPortionCycles: _cursor.cycles,
        intervalDelaySeconds: _intervalDelaySeconds,
        autoDownload: _autoDownloadEnabled,
        clearError: true,
        currentItem: _queue.isEmpty ? null : _queue[_cursor.index],
        totalAyahs: _queue.length,
        currentAyahIndex: _cursor.index,
        isInIntervalDelay: changed ? false : null,
        currentAyahRepeatCount: _cursor.repeat,
        currentPortionCycle: _cursor.cycle,
        position: changed ? Duration.zero : null,
        duration: changed ? Duration.zero : null,
        isBuffering: changed ? false : null,
      ),
    );
    if (changed) {
      _loadedKey = null;
      if (_wantsPlaying) {
        unawaited(_playCurrent());
      } else {
        unawaited(_player.stop());
      }
    }
  }

  Future<void> loadAyahPortion(
    List<AyahPlaybackItem> items, {
    int startIndex = 0,
    bool autoPlay = true,
  }) async {
    if (items.isEmpty || _isDisposed) return;
    final token = ++_generation;
    _wantsPlaying = false;
    _completionArmed = false;
    _preparingSource = false;
    _delayTimer?.cancel();
    _remainingDelay = 0;
    await _player.stop();
    if (_isDisposed || token != _generation) return;
    _requestedQueue = List.unmodifiable(items);
    _queue = _playbackItems(items);
    final requested = items[startIndex.clamp(0, items.length - 1)];
    final initial = _queue.indexWhere(
      (a) =>
          a.surahNumber == requested.surahNumber &&
          (a.isWholeSurah || a.ayahNumber == requested.ayahNumber),
    );
    _cursor.reset(length: _queue.length, startIndex: initial < 0 ? 0 : initial);
    _loadedKey = null;
    _emit(
      currentState.copyWith(
        currentItem: _queue[_cursor.index],
        currentAyahIndex: _cursor.index,
        totalAyahs: _queue.length,
        currentAyahRepeatCount: 1,
        currentPortionCycle: 1,
        position: Duration.zero,
        duration: Duration.zero,
        isInIntervalDelay: false,
        intervalSecondsRemaining: 0,
        isPlaying: false,
        clearError: true,
      ),
    );
    if (autoPlay) await _playCurrent();
  }

  Future<void> applyPortion(List<AyahPlaybackItem> items) async {
    final same =
        items.length == _requestedQueue.length &&
        List.generate(
          items.length,
          (i) => items[i].id == _requestedQueue[i].id,
        ).every((v) => v);
    if (same) return;
    final resume = _wantsPlaying;
    await loadAyahPortion(items, autoPlay: resume);
  }

  List<AyahPlaybackItem> _playbackItems(List<AyahPlaybackItem> requested) {
    if (_currentReciter.riwayahId == 'hafs') {
      return List.unmodifiable(requested);
    }
    final surahs = <int, AyahPlaybackItem>{};
    for (final item in requested) {
      surahs.putIfAbsent(
        item.surahNumber,
        () => AyahPlaybackItem(
          surahNumber: item.surahNumber,
          ayahNumber: 0,
          surahArabicName: item.surahArabicName,
          isWholeSurah: true,
        ),
      );
    }
    return surahs.values.toList(growable: false);
  }

  Future<AudioSource> _source(AyahPlaybackItem item, ReciterInfo reader) async {
    if (sourceResolver != null) return sourceResolver!(reader, item);
    if (item.isWholeSurah) {
      return _fullSurahSource(item.surahNumber, reciter: reader);
    }
    if (reader.sourceType == 'azzawi-timed') {
      final key = 'azzawi:${item.surahNumber}';
      final rows = _timings[key] ??=
          (jsonDecode(
                    await rootBundle.loadString(
                      'assets/data/azzawi-timings/${item.surahNumber.toString().padLeft(3, '0')}.json',
                    ),
                  )['ayahs']
                  as List)
              .cast<dynamic>();
      final matches = rows.where((r) => r['ayah'] == item.ayahNumber);
      if (matches.isEmpty) {
        throw StateError(
          'التسجيل المتاح للعزاوي ينتهي عند الآية ٢٣ من سورة نوح. اختر قارئًا آخر للآيات ٢٤–٢٨.',
        );
      }
      final row = matches.first;
      _azzawiSourceOffsets ??=
          jsonDecode(
                await rootBundle.loadString(
                  'assets/data/azzawi-timings/source-offsets.json',
                ),
              )
              as Map<String, dynamic>;
      final source =
          _azzawiSourceOffsets!['${item.surahNumber}'] as Map<String, dynamic>;
      const bundled = {1, 72, 108, 109, 110, 111, 112, 113, 114};
      final localAsset = bundled.contains(item.surahNumber);
      if (!localAsset && source['verified'] != true) {
        throw StateError(
          'لم يكتمل تحقق تطابق تسجيل هذه السورة بعد. اختر قارئًا آخر لهذا المقدار.',
        );
      }
      final offset = localAsset ? 0.0 : (source['offset_ms'] as num).toDouble();
      final audio = localAsset
          ? AudioSource.asset(
              'assets/audio/azzawi_surah_${item.surahNumber.toString().padLeft(3, '0')}.mp3',
            )
          : await _fullSurahSource(item.surahNumber, reciter: reader);
      return ClippingAudioSource(
        child: audio,
        start: Duration(
          milliseconds: ((row['start_time'] as num) + offset).round().clamp(
            0,
            1 << 31,
          ),
        ),
        end: Duration(
          milliseconds: ((row['end_time'] as num) + offset).round(),
        ),
      );
    }
    if (reader.timingReadId != null) {
      final key = '${reader.id}:${item.surahNumber}';
      var timings = _timings[key];
      if (timings == null) {
        if (reader.timingReadId == 258 && item.surahNumber == 1) {
          timings =
              jsonDecode(
                    await rootBundle.loadString(
                      'assets/data/soufi-fatiha-timing.json',
                    ),
                  )
                  as List;
        } else {
          final response = await _networkClient.dio.get<List<dynamic>>(
            'https://www.mp3quran.net/api/v3/ayat_timing',
            queryParameters: {
              'surah': item.surahNumber,
              'read': reader.timingReadId,
            },
          );
          timings = response.data ?? [];
        }
        _timings[key] = timings;
      }
      final rows = timings.where((r) => r['ayah'] == item.ayahNumber);
      if (rows.isEmpty) {
        throw StateError('لا يتوفر توقيت موثق لهذه الآية عند القارئ المختار.');
      }
      final row = rows.first;
      return ClippingAudioSource(
        child: await _fullSurahSource(item.surahNumber, reciter: reader),
        start: Duration(milliseconds: (row['start_time'] as num).round()),
        end: Duration(milliseconds: (row['end_time'] as num).round()),
      );
    }
    if (reader.sourceType == 'bundled') {
      if (!((item.surahNumber == 2 && item.ayahNumber <= 5) ||
          item.surahNumber == 112)) {
        throw StateError(
          'المتاح محليًا لهذا القارئ: البقرة ١–٥ والإخلاص. اختر قارئًا آخر لبقية الآيات.',
        );
      }
      return AudioSource.asset(
        'assets/audio/azzawi_${item.surahNumber}_${item.ayahNumber}.wav',
      );
    }
    return _resolveAudioSource(
      item.surahNumber,
      item.ayahNumber,
      reciter: reader,
    );
  }

  Future<void> _playCurrent() async {
    if (_isDisposed || _queue.isEmpty) return;
    final token = ++_generation;
    _completionArmed = false;
    _preparingSource = true;
    _remainingDelay = 0;
    _delayTimer?.cancel();
    _wantsPlaying = true;
    final item = _queue[_cursor.index];
    final key = _currentKey;
    final reader = _currentReciter;
    final isSameSource = _loadedKey == key;
    if (!isSameSource) {
      _loadedKey = null;
    }
    _emit(
      currentState.copyWith(
        currentItem: item,
        currentAyahIndex: _cursor.index,
        currentAyahRepeatCount: _cursor.repeat,
        currentPortionCycle: _cursor.cycle,
        isPlaying: true,
        isBuffering: !isSameSource,
        isInIntervalDelay: false,
        intervalSecondsRemaining: 0,
        position: Duration.zero,
        duration: isSameSource ? currentState.duration : Duration.zero,
        clearError: true,
      ),
    );
    _audioHandler?.updateCurrentMediaItem(
      id: item.id,
      surahName: item.surahArabicName,
      ayahNumber: item.ayahNumber,
      reciterName: _currentReciter.nameArabic,
    );
    try {
      if (isSameSource) {
        await _player.pause();
        await _player.seek(Duration.zero);
        if (_isDisposed || token != _generation) return;
        _preparingSource = false;
        _emit(
          currentState.copyWith(isBuffering: false, position: Duration.zero),
        );
        unawaited(
          _player.play().catchError((Object e) {
            if (token == _generation) _fail(e);
          }),
        );
        return;
      }

      await _player.stop();
      if (_isDisposed || token != _generation) return;
      final source = await _source(item, reader);
      if (_isDisposed || token != _generation) return;
      await _player.load(source);
      if (_isDisposed || token != _generation) return;
      _loadedKey = key;
      _preparingSource = false;
      _emit(currentState.copyWith(isBuffering: false));
      unawaited(
        _player.play().catchError((Object e) {
          if (token == _generation) _fail(e);
        }),
      );
    } catch (e) {
      if (token == _generation) _fail(e);
    }
  }

  void _fail(Object error) {
    _completionArmed = false;
    _preparingSource = false;
    _wantsPlaying = false;
    _delayTimer?.cancel();
    _remainingDelay = 0;
    unawaited(_player.stop());
    _emit(
      currentState.copyWith(
        isPlaying: false,
        isBuffering: false,
        errorMessage: error is StateError
            ? error.message
            : 'تعذر تشغيل التلاوة. تحقق من الاتصال أو اختر قارئًا آخر ثم أعد المحاولة.',
      ),
    );
  }

  void _onCompleted() {
    final prevIndex = _cursor.index;
    if (!_cursor.advance()) {
      _wantsPlaying = false;
      unawaited(_player.stop());
      _emit(currentState.copyWith(isPlaying: false, isInIntervalDelay: false));
      return;
    }
    if (_cursor.index != prevIndex) {
      _loadedKey = null;
    }
    _remainingDelay = _intervalDelaySeconds;
    _resumeDelay();
  }

  void _resumeDelay() {
    _delayTimer?.cancel();
    if (_remainingDelay == 0) {
      unawaited(_playCurrent());
      return;
    }
    _emit(
      currentState.copyWith(
        isInIntervalDelay: true,
        intervalSecondsRemaining: _remainingDelay,
        isPlaying: _wantsPlaying,
      ),
    );
    _delayTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!_wantsPlaying) return;
      _remainingDelay--;
      if (_remainingDelay <= 0) {
        _delayTimer?.cancel();
        unawaited(_playCurrent());
      } else {
        _emit(currentState.copyWith(intervalSecondsRemaining: _remainingDelay));
      }
    });
  }

  Future<void> play() async {
    if (_queue.isEmpty || _isDisposed) return;
    _wantsPlaying = true;
    if (_remainingDelay > 0) {
      _resumeDelay();
      return;
    }
    if (_loadedKey == _currentKey &&
        _player.processingState == ProcessingState.ready) {
      _emit(currentState.copyWith(isPlaying: true, clearError: true));
      unawaited(_player.play().catchError((Object e) => _fail(e)));
    } else {
      await _playCurrent();
    }
  }

  Future<void> pause() async {
    _completionArmed = false;
    _preparingSource = false;
    _wantsPlaying = false;
    _generation++;
    _delayTimer?.cancel();
    await _player.pause();
    _emit(currentState.copyWith(isPlaying: false, isBuffering: false));
  }

  Future<void> stop() async {
    _completionArmed = false;
    _preparingSource = false;
    _generation++;
    _wantsPlaying = false;
    _delayTimer?.cancel();
    _remainingDelay = 0;
    _loadedKey = null;
    _cursor.reset();
    await _player.stop();
    await _player.seek(Duration.zero);
    _emit(
      currentState.copyWith(
        currentItem: _queue.firstOrNull,
        currentAyahIndex: 0,
        currentAyahRepeatCount: 1,
        currentPortionCycle: 1,
        position: Duration.zero,
        isPlaying: false,
        isBuffering: false,
        isInIntervalDelay: false,
        intervalSecondsRemaining: 0,
        clearError: true,
      ),
    );
  }

  Future<void> togglePlayPause() => _wantsPlaying ? pause() : play();
  Future<void> skipNext() => seekToAyahIndex(_cursor.index + 1);
  Future<void> skipPrevious() async {
    if (_player.position.inSeconds > 2) {
      await _player.seek(Duration.zero);
      return;
    }
    await seekToAyahIndex(
      (_cursor.index - 1).clamp(0, _queue.isNotEmpty ? _queue.length - 1 : 0),
    );
  }

  Future<void> seekToAyahIndex(int index) async {
    if (index < 0 || index >= _queue.length) return;
    _cursor.index = index;
    _cursor.repeat = 1;
    await _playCurrent();
  }

  Future<void> dispose() async {
    _isDisposed = true;
    _generation++;
    _delayTimer?.cancel();
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _player.dispose();
    unawaited(_progressSubject.close());
  }

  String? _resolveBundledAssetPath(String reciterId, int surah, int ayah) {
    if (surah == 1 &&
        ayah >= 1 &&
        ayah <= 7 &&
        AppConstants.availableReciters.any(
          (r) => r.id == reciterId && r.sourceType == 'everyayah',
        )) {
      return 'assets/audio/fatiha_${reciterId}_$ayah.mp3';
    }
    if (reciterId == 'husary_murattal' && surah == 15 && ayah == 9) {
      return 'assets/audio/husary_15_9.mp3';
    }
    if (!((surah == 2 && ayah >= 1 && ayah <= 5) ||
        (surah == 112 && ayah >= 1 && ayah <= 4))) {
      return null;
    }
    const prefixes = {
      'ghamadi': '',
      'husary_murattal': 'husary_',
      'minshawi_murattal': 'minshawi_',
      'minshawi_teacher_kids': 'minshawi_teacher_',
      'mahmoud_ali_banna': 'banna_',
      'ali_jaber': 'ali_jaber_',
      'ayman_sowaid': 'ayman_sowaid_',
      'hudhaify_hafs': 'hudhaifi_',
    };
    final prefix = prefixes[reciterId];
    return prefix == null ? null : 'assets/audio/$prefix${surah}_$ayah.wav';
  }

  Future<UriAudioSource> _fullSurahSource(
    int surah, {
    ReciterInfo? reciter,
  }) async {
    final reader = reciter ?? _currentReciter;
    if (reader.id == 'abdulrasheed_soufi' && surah == 1) {
      return AudioSource.asset('assets/audio/soufi_surah_001.mp3');
    }
    if (reader.riwayahId != 'hafs' && surah == 1) {
      return AudioSource.asset('assets/audio/riwayah_${reader.id}_001.mp3');
    }
    final url = reader.getSurahAudioUrl(surah);
    final directory = await getApplicationDocumentsDirectory();
    final file = File(
      p.join(
        directory.path,
        'audio',
        reader.id,
        'surah_${surah.toString().padLeft(3, '0')}.mp3',
      ),
    );
    if (await file.exists() && await file.length() > 0) {
      return AudioSource.file(file.path);
    }
    if (_autoDownloadEnabled) _triggerBackgroundDownload(url, file.path);
    return AudioSource.uri(Uri.parse(url));
  }

  /// Cache-First & CDN Resilient Audio Resolution
  Future<AudioSource> _resolveAudioSource(
    int surah,
    int ayah, {
    ReciterInfo? reciter,
  }) async {
    final reader = reciter ?? _currentReciter;
    // 1. Instant Offline Playback: Check bundled offline assets for verified reciters
    final bundledAsset = _resolveBundledAssetPath(reader.id, surah, ayah);
    if (bundledAsset != null) {
      debugPrint(
        '📦 Playing bundled offline asset for ${reader.id} ($surah:$ayah) -> $bundledAsset',
      );
      return AudioSource.asset(bundledAsset);
    }

    final surahPadded = surah.toString().padLeft(3, '0');
    final ayahPadded = ayah.toString().padLeft(3, '0');
    final remoteUrl = await _remoteAyahUrl(reader, surah, ayah);

    try {
      final docDir = await getApplicationDocumentsDirectory();
      final localFilePath = p.join(
        docDir.path,
        'audio',
        reader.id,
        '${surahPadded}_$ayahPadded.mp3',
      );
      final localFile = File(localFilePath);

      if (await localFile.exists() && (await localFile.length()) > 0) {
        // Cache-Hit: Stream directly from local storage
        debugPrint('🎧 Cache-Hit: Playing local file for $surah:$ayah');
        return AudioSource.file(localFile.path);
      }

      // Cache-Miss: Stream from EveryAyah CDN
      debugPrint('🌐 Streaming remote URL for $surah:$ayah -> $remoteUrl');

      if (_autoDownloadEnabled) {
        _triggerBackgroundDownload(remoteUrl, localFilePath);
      }

      return AudioSource.uri(Uri.parse(remoteUrl));
    } catch (e) {
      debugPrint(
        '⚠️ Error resolving audio source: $e, falling back to direct URI',
      );
      return AudioSource.uri(Uri.parse(remoteUrl));
    }
  }

  /// Teacher recitations resolved through the Quran Foundation API take
  /// precedence; the everyayah mirror stays as the fallback path.
  Future<String> _remoteAyahUrl(ReciterInfo reader, int surah, int ayah) async {
    if (reader.id == 'husary_muallim') {
      final resolved = await _foundationAudio.ayahUrl(surah, ayah);
      if (resolved != null && resolved.isNotEmpty) return resolved;
    }
    return reader.getAyahAudioUrl(surah, ayah);
  }

  void _triggerBackgroundDownload(String url, String destinationPath) {
    unawaited(() async {
      try {
        await _networkClient.downloadFile(
          url: url,
          destinationPath: destinationPath,
        );
        debugPrint('✅ Background download complete: $destinationPath');
      } catch (e) {
        debugPrint('⚠️ Background download failed for $url: $e');
      }
    }());
  }
}
