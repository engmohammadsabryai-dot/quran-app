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
import 'quran_audio_handler.dart';
import 'audio_player_port.dart';
import 'repetition_cursor.dart';

/// How the app plays the Quran. [hifz] repeats a verse range with the echo
/// delay; [tilawa] reads continuously, verse after verse and surah after
/// surah, with no repetition settings at all.
enum PlaybackMode { hifz, tilawa }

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

  /// The verse whose recitation is the current one. The service sets it when a
  /// source actually starts, so buffering gaps and silent repeats never clear
  /// it and the mushaf highlight stops flickering between verses.
  final int? activeAyah;

  /// A user-facing explanation when the chosen reading cannot follow the Hafs
  /// verse numbering and is therefore played as a whole surah.
  final String? notice;

  /// The listening mode the user picked: memorisation or recitation.
  final PlaybackMode mode;

  int? get highlightedAyah => activeAyah;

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
    this.activeAyah,
    this.notice,
    this.mode = PlaybackMode.hifz,
  });

  PlaybackProgressState copyWith({
    AyahPlaybackItem? currentItem,
    bool clearCurrentItem = false,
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
    int? activeAyah,
    bool clearActive = false,
    String? notice,
    bool clearNotice = false,
    PlaybackMode? mode,
  }) {
    return PlaybackProgressState(
      currentItem: clearCurrentItem ? null : (currentItem ?? this.currentItem),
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
      activeAyah: clearActive ? null : (activeAyah ?? this.activeAyah),
      notice: clearNotice ? null : (notice ?? this.notice),
      mode: mode ?? this.mode,
    );
  }
}

typedef TimingsLoader =
    Future<List<dynamic>> Function(ReciterInfo reader, int surah);

class HybridAudioPlayerService {
  final AudioPlayerPort _player;
  final NetworkClient _networkClient;
  final Future<AudioSource> Function(ReciterInfo, AyahPlaybackItem)?
  sourceResolver;

  /// Injectable mp3quran verse-timings source (tests use a local fake).
  final TimingsLoader? timingsLoader;
  final RepetitionCursor _cursor = RepetitionCursor();
  QuranAudioHandler? _audioHandler;
  ReciterInfo _currentReciter = AppConstants.availableReciters.firstWhere(
    (r) => r.id == 'husary_murattal',
  );
  int _intervalDelaySeconds = 2;
  PlaybackMode _playbackMode = PlaybackMode.hifz;
  int _hifzRepeats = 3;
  int _hifzCycles = 1;
  int _hifzDelaySeconds = 2;
  bool _advancingToNextSurah = false;

  /// Builds the queue of the surah after [surahNumber], so continuous
  /// recitation keeps going past the end of the current surah. The
  /// presentation layer wires it, because it owns the text and surah table.
  Future<List<AyahPlaybackItem>> Function(int surahNumber)? tilawaQueueBuilder;
  bool _autoDownloadEnabled = false;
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
  final Map<String, bool> _verseMapVerified = {};
  final Map<String, AudioSource> _prefetched = {};
  Map<String, dynamic>? _azzawiSourceOffsets;

  AudioPlayer get player => (_player as JustAudioPort).player;
  Stream<PlaybackProgressState> get progressStream => _progressSubject.stream;
  PlaybackProgressState get currentState => _progressSubject.value;
  String get _currentKey => '${_currentReciter.id}:${_queue[_cursor.index].id}';

  HybridAudioPlayerService({
    AudioPlayer? player,
    AudioPlayerPort? backend,
    NetworkClient? networkClient,
    this.sourceResolver,
    this.timingsLoader,
    bool configureSession = true,
  }) : _player = backend ?? JustAudioPort(player ?? AudioPlayer()),
       _networkClient = networkClient ?? NetworkClient() {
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

  PlaybackMode get playbackMode => _playbackMode;

  /// Switches between the memorisation mode and the recitation mode.
  /// Recitation has no repetition at all; the memorisation values are
  /// remembered so switching back restores exactly what the user had.
  void setPlaybackMode(PlaybackMode mode) {
    if (mode == _playbackMode) return;
    if (mode == PlaybackMode.tilawa) {
      _hifzRepeats = _cursor.repeats;
      _hifzCycles = _cursor.cycles;
      _hifzDelaySeconds = _intervalDelaySeconds;
      _cursor.repeats = 1;
      _cursor.cycles = 1;
      _intervalDelaySeconds = 0;
      _delayTimer?.cancel();
      _remainingDelay = 0;
    } else {
      _cursor.repeats = _hifzRepeats;
      _cursor.cycles = _hifzCycles;
      _intervalDelaySeconds = _hifzDelaySeconds;
    }
    _playbackMode = mode;
    _cursor.repeat = 1;
    _cursor.cycle = 1;
    _emit(
      currentState.copyWith(
        mode: mode,
        targetAyahRepeats: _cursor.repeats,
        targetPortionCycles: _cursor.cycles,
        intervalDelaySeconds: _intervalDelaySeconds,
        isInIntervalDelay: false,
        intervalSecondsRemaining: 0,
      ),
    );
  }

  void setRepetitionSettings({
    int? ayahRepeats,
    int? portionCycles,
    int? intervalDelay,
    ReciterInfo? reciter,
    bool? autoDownload,
  }) {
    final tilawa = _playbackMode == PlaybackMode.tilawa;
    if (ayahRepeats != null) {
      if (tilawa) {
        _hifzRepeats = ayahRepeats.clamp(1, 50);
      } else {
        _cursor.repeats = ayahRepeats.clamp(1, 50);
      }
    }
    if (portionCycles != null) {
      if (tilawa) {
        _hifzCycles = portionCycles.clamp(1, 30);
      } else {
        _cursor.cycles = portionCycles.clamp(1, 30);
      }
    }
    if (intervalDelay != null) {
      if (tilawa) {
        _hifzDelaySeconds = intervalDelay.clamp(0, 15);
      } else {
        _intervalDelaySeconds = intervalDelay.clamp(0, 15);
      }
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
      _prefetched.clear();
      if (_wantsPlaying) {
        unawaited(_playCurrent());
      } else {
        unawaited(_player.stop());
      }
      if (_currentReciter.riwayahId != 'hafs') {
        unawaited(_revalidateForReciter());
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
    _prefetched.clear();
    await _verifyVerseNumbering(items, _currentReciter);
    if (_isDisposed || token != _generation) return;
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
        clearActive: true,
        notice: _noticeForQueue(),
        clearNotice: _noticeForQueue() == null,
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
    // Non-Hafs readings only follow the app's verse numbering in the surahs
    // whose timings were verified against it. Everywhere else the surah is
    // played whole instead of highlighting the wrong verse.
    final result = <AyahPlaybackItem>[];
    final wholeSurahs = <int>{};
    for (final item in requested) {
      final verified =
          _verseMapVerified['${_currentReciter.id}:${item.surahNumber}'] ??
          false;
      if (verified && !item.isWholeSurah) {
        result.add(item);
      } else if (wholeSurahs.add(item.surahNumber)) {
        result.add(
          AyahPlaybackItem(
            surahNumber: item.surahNumber,
            ayahNumber: 0,
            surahArabicName: item.surahArabicName,
            isWholeSurah: true,
          ),
        );
      }
    }
    return List.unmodifiable(result);
  }

  /// True when the reading's verse timings line up exactly with the Hafs
  /// numbering the app's text and mushaf use, so per-ayah clipping is exact.
  Future<bool> _verseNumberingMatches(int surah, ReciterInfo reader) async {
    final key = '${reader.id}:$surah';
    final cached = _verseMapVerified[key];
    if (cached != null) return cached;
    if (reader.timingReadId == null) return _verseMapVerified[key] = false;
    try {
      final rows = await _timingsFor(surah, reader);
      final expected = AppConstants.getSurah(surah).totalAyahs;
      var ok = rows.length == expected;
      final byAyah = <int, dynamic>{};
      if (ok) {
        for (final raw in rows) {
          if (raw is! Map) {
            ok = false;
            break;
          }
          final ayah = raw['ayah'];
          final start = (raw['start_time'] as num?)?.toDouble();
          final end = (raw['end_time'] as num?)?.toDouble();
          if (ayah is! int ||
              ayah < 1 ||
              ayah > expected ||
              byAyah.containsKey(ayah) ||
              start == null ||
              end == null ||
              end <= start) {
            ok = false;
            break;
          }
          byAyah[ayah] = raw;
        }
      }
      if (ok) {
        var previousEnd = -1.0;
        for (var ayah = 1; ayah <= expected; ayah++) {
          final row = byAyah[ayah]! as Map;
          final start = (row['start_time'] as num).toDouble();
          if (start < previousEnd - 500) {
            ok = false;
            break;
          }
          previousEnd = (row['end_time'] as num).toDouble();
        }
      }
      return _verseMapVerified[key] = ok;
    } catch (e) {
      debugPrint('Verse numbering check failed (${reader.id} $surah): $e');
      return _verseMapVerified[key] = false;
    }
  }

  Future<void> _verifyVerseNumbering(
    List<AyahPlaybackItem> items,
    ReciterInfo reader,
  ) async {
    if (reader.riwayahId == 'hafs') return;
    final surahs = <int>{for (final item in items) item.surahNumber};
    for (final surah in surahs) {
      await _verseNumberingMatches(surah, reader);
      if (_isDisposed || reader.id != _currentReciter.id) return;
    }
  }

  String? _noticeForQueue() {
    if (_currentReciter.riwayahId == 'hafs') return null;
    if (_queue.every((item) => !item.isWholeSurah)) return null;
    final riwayah = AppConstants.getRiwayah(_currentReciter.riwayahId);
    if (_currentReciter.timingReadId == null) {
      return 'رواية ${riwayah.nameArabic}: لا يتوفر مصدر توقيتات موثق لهذا القارئ، '
          'فتُسمع السورة كاملة بدون تظليل آية.';
    }
    return 'رواية ${riwayah.nameArabic}: ترقيم الآيات في هذه السورة يختلف عن ترقيم '
        'المصحف، فتُسمع السورة كاملة بدون تظليل آية.';
  }

  /// Rebuilds the queue once the reading's verse numbering has been checked.
  Future<void> _revalidateForReciter() async {
    if (_isDisposed || _requestedQueue.isEmpty) return;
    final reader = _currentReciter;
    if (reader.riwayahId == 'hafs') return;
    final token = ++_generation;
    await _verifyVerseNumbering(_requestedQueue, reader);
    if (_isDisposed || token != _generation) return;
    if (reader.id != _currentReciter.id) return;
    final previous = currentState.currentItem;
    final queue = _playbackItems(_requestedQueue);
    final unchanged =
        queue.length == _queue.length &&
        List.generate(
          queue.length,
          (i) => queue[i].id == _queue[i].id,
        ).every((v) => v);
    if (unchanged) return;
    _queue = queue;
    _loadedKey = null;
    _prefetched.clear();
    final initial = _queue.indexWhere(
      (a) => a.surahNumber == previous?.surahNumber,
    );
    _cursor.reset(
      length: _queue.length,
      startIndex: initial < 0 ? 0 : initial,
    );
    final notice = _noticeForQueue();
    _emit(
      currentState.copyWith(
        currentItem: _queue[_cursor.index],
        currentAyahIndex: _cursor.index,
        totalAyahs: _queue.length,
        currentAyahRepeatCount: _cursor.repeat,
        currentPortionCycle: _cursor.cycle,
        notice: notice,
        clearNotice: notice == null,
        clearActive: true,
      ),
    );
    if (_wantsPlaying) await _playCurrent();
  }

  /// Resolves the next verse's source while the current one plays, so the next
  /// verse starts without a fresh round trip (and without a silent gap).
  void _prefetchNext() {
    if (_isDisposed) return;
    final nextIndex = _cursor.index + 1;
    if (nextIndex < 0 || nextIndex >= _queue.length) return;
    final item = _queue[nextIndex];
    if (item.isWholeSurah) return;
    final reader = _currentReciter;
    final key = '${reader.id}:${item.id}';
    if (_prefetched.containsKey(key)) return;
    unawaited(() async {
      try {
        final source = await _source(item, reader);
        if (_isDisposed || reader.id != _currentReciter.id) return;
        _prefetched[key] = source;
      } catch (e) {
        debugPrint('Prefetch skipped for $key: $e');
      }
    }());
  }

  Future<List<dynamic>> _timingsFor(int surah, ReciterInfo reader) async {
    final key = '${reader.id}:$surah';
    final cached = _timings[key];
    if (cached != null) return cached;
    List<dynamic> rows;
    if (timingsLoader != null) {
      rows = await timingsLoader!(reader, surah);
    } else if (reader.timingReadId == 258 && surah == 1) {
      rows =
          jsonDecode(
                await rootBundle.loadString(
                  'assets/data/soufi-fatiha-timing.json',
                ),
              )
              as List;
    } else {
      final response = await _networkClient.dio.get<List<dynamic>>(
        'https://www.mp3quran.net/api/v3/ayat_timing',
        queryParameters: {'surah': surah, 'read': reader.timingReadId},
      );
      rows = response.data ?? [];
    }
    return _timings[key] = rows;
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
      final timings = await _timingsFor(item.surahNumber, reader);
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
          currentState.copyWith(
            isBuffering: false,
            position: Duration.zero,
            activeAyah: item.isWholeSurah ? null : item.ayahNumber,
            clearActive: item.isWholeSurah,
          ),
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
      final source = _prefetched.remove(key) ?? await _source(item, reader);
      if (_isDisposed || token != _generation) return;
      await _loadWithFallback(source, item, reader, token);
      if (_isDisposed || token != _generation) return;
      _loadedKey = key;
      _preparingSource = false;
      _emit(
        currentState.copyWith(
          isBuffering: false,
          activeAyah: item.isWholeSurah ? null : item.ayahNumber,
          clearActive: item.isWholeSurah,
        ),
      );
      _prefetchNext();
      unawaited(
        _player.play().catchError((Object e) {
          if (token == _generation) _fail(e);
        }),
      );
    } catch (e) {
      if (token == _generation) _fail(e);
    }
  }

  Future<void> _loadWithFallback(
    AudioSource primary,
    AyahPlaybackItem item,
    ReciterInfo reader,
    int token,
  ) async {
    try {
      await _player.load(primary);
      return;
    } catch (primaryError) {
      if (sourceResolver != null ||
          primaryError is StateError ||
          _isDisposed ||
          token != _generation) {
        rethrow;
      }
      final fallbacks = _fallbackSources(primary, item, reader);
      if (fallbacks.isEmpty) rethrow;
      Object lastError = primaryError;
      for (final fallback in fallbacks) {
        if (_isDisposed || token != _generation) return;
        try {
          await _player.load(fallback);
          return;
        } catch (e) {
          lastError = e;
        }
      }
      throw lastError;
    }
  }

  List<AudioSource> _fallbackSources(
    AudioSource primary,
    AyahPlaybackItem item,
    ReciterInfo reader,
  ) {
    final uri = primary is ClippingAudioSource
        ? primary.child.uri
        : (primary is UriAudioSource ? primary.uri : null);
    if (uri == null || uri.scheme != 'https') return const [];
    final candidates = <String>[];
    if (item.isWholeSurah ||
        reader.sourceType == 'surah' ||
        reader.sourceType == 'azzawi-timed' ||
        reader.timingReadId != null) {
      final fb = reader.getSurahFallbackUrl(item.surahNumber);
      if (fb != null && fb != uri.toString()) candidates.add(fb);
    } else if (reader.sourceType == 'everyayah' &&
        reader.cdnSubfolder.isNotEmpty) {
      for (final mirror in reader.getAyahAudioMirrors(
        item.surahNumber,
        item.ayahNumber,
      )) {
        if (mirror != uri.toString()) candidates.add(mirror);
      }
    }
    return candidates.map((url) {
      final uriSource = AudioSource.uri(Uri.parse(url));
      if (primary is ClippingAudioSource) {
        return ClippingAudioSource(
          child: uriSource,
          start: primary.start,
          end: primary.end,
        );
      }
      return uriSource;
    }).toList();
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
        clearActive: true,
        errorMessage: error is StateError
            ? error.message
            : 'تعذر تشغيل التلاوة. تحقق من الاتصال أو اختر قارئًا آخر ثم أعد المحاولة.',
      ),
    );
  }

  void _onCompleted() {
    final prevIndex = _cursor.index;
    if (!_cursor.advance()) {
      if (_playbackMode == PlaybackMode.tilawa) {
        unawaited(_advanceToNextSurah());
        return;
      }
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

  /// Continuous recitation never stops at the end of a surah: it loads the
  /// next one and keeps playing. Without a builder, or after An-Nas, it ends
  /// the way the memorisation mode does.
  Future<void> _advanceToNextSurah() async {
    final builder = tilawaQueueBuilder;
    final lastSurah = _queue.isEmpty ? null : _queue.last.surahNumber;
    if (builder == null ||
        lastSurah == null ||
        lastSurah >= AppConstants.quranSurahs.length ||
        _advancingToNextSurah) {
      _wantsPlaying = false;
      unawaited(_player.stop());
      _emit(currentState.copyWith(isPlaying: false, isInIntervalDelay: false));
      return;
    }
    _advancingToNextSurah = true;
    try {
      final items = await builder(lastSurah + 1);
      if (_isDisposed || _playbackMode != PlaybackMode.tilawa) return;
      if (items.isEmpty) {
        _wantsPlaying = false;
        unawaited(_player.stop());
        _emit(currentState.copyWith(isPlaying: false));
        return;
      }
      await loadAyahPortion(items, autoPlay: true);
    } catch (error) {
      debugPrint("Tilawa auto-advance stopped: $error");
      _wantsPlaying = false;
      unawaited(_player.stop());
      _emit(
        currentState.copyWith(
          isPlaying: false,
          isBuffering: false,
          errorMessage:
              "\u062a\u0639\u0630\u0631 \u0628\u062f\u0621 \u0627\u0644\u0633\u0648\u0631\u0629 \u0627\u0644\u062a\u0627\u0644\u064a\u0629 \u062a\u0644\u0642\u0627\u0626\u064a\u064b\u0627. \u0627\u062e\u062a\u0631 \u0627\u0644\u0633\u0648\u0631\u0629 \u064a\u062f\u0648\u064a\u064b\u0627 \u0623\u0648 \u062a\u062d\u0642\u0642 \u0645\u0646 \u0627\u0644\u0627\u062a\u0635\u0627\u0644.",
        ),
      );
    } finally {
      _advancingToNextSurah = false;
    }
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
      final item = _queue[_cursor.index];
      _emit(
        currentState.copyWith(
          isPlaying: true,
          clearError: true,
          activeAyah: item.isWholeSurah ? null : item.ayahNumber,
          clearActive: item.isWholeSurah,
        ),
      );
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
    _emit(
      currentState.copyWith(
        isPlaying: false,
        isBuffering: false,
        clearActive: true,
      ),
    );
  }

  Future<void> stop({bool clearQueue = false}) async {
    _completionArmed = false;
    _preparingSource = false;
    _generation++;
    _wantsPlaying = false;
    _delayTimer?.cancel();
    _remainingDelay = 0;
    _loadedKey = null;
    if (clearQueue) {
      _queue = [];
      _requestedQueue = [];
      _cursor.reset(length: 0);
    } else {
      _cursor.reset();
    }
    await _player.stop();
    await _player.seek(Duration.zero);
    _emit(
      currentState.copyWith(
        currentItem: clearQueue ? null : _queue.firstOrNull,
        clearCurrentItem: clearQueue,
        currentAyahIndex: 0,
        totalAyahs: clearQueue ? 0 : _queue.length,
        currentAyahRepeatCount: 1,
        currentPortionCycle: 1,
        position: Duration.zero,
        duration: clearQueue ? Duration.zero : null,
        isPlaying: false,
        isBuffering: false,
        isInIntervalDelay: false,
        intervalSecondsRemaining: 0,
        clearError: true,
        clearActive: true,
      ),
    );
  }

  Future<void> togglePlayPause() => _wantsPlaying ? pause() : play();
  Future<void> skipNext() => seekToAyahIndex(_cursor.index + 1);
  Future<void> skipPrevious() async {
    if (!currentState.isInIntervalDelay &&
        _player.processingState != ProcessingState.completed &&
        _player.position.inSeconds > 2) {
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
      return _bundledClip('assets/audio/fatiha_${reciterId}_$ayah');
    }
    if (reciterId == 'husary_murattal' && surah == 15 && ayah == 9) {
      return _bundledClip('assets/audio/husary_15_9');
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
    return prefix == null
        ? null
        : _bundledClip('assets/audio/$prefix${surah}_$ayah');
  }

  /// Resolves the on-disk extension of a bundled clip. The project ships some
  /// clips as `.wav` and newer conversions as `.mp3`; prefer the file that is
  /// actually present and default to `.mp3` when running from the APK bundle,
  /// where assets are not visible as files.
  String _bundledClip(String base) {
    final wav = '$base.wav';
    return File(wav).existsSync() ? wav : '$base.mp3';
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
    try {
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
    } catch (_) {}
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
    final remoteUrl = reader.getAyahAudioUrl(surah, ayah);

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
