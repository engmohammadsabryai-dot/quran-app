import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/audio/hybrid_audio_player_service.dart';
import '../../../core/constants/app_constants.dart';
import '../../../data/datasources/local/quran_text_data.dart';
import '../../../domain/models/daily_task.dart';

class AudioCubit extends Cubit<PlaybackProgressState> {
  final HybridAudioPlayerService _audioService;
  StreamSubscription? _progressSubscription;

  AudioCubit({required HybridAudioPlayerService audioService})
    : _audioService = audioService,
      super(audioService.currentState) {
    _progressSubscription = _audioService.progressStream.listen((state) {
      emit(state);
    });
    _audioService.tilawaQueueBuilder = _surahQueue;
  }

  Future<void> playTask(DailyTask task) async {
    final List<AyahPlaybackItem> items = [];
    for (int a = task.fromAyah; a <= task.toAyah; a++) {
      items.add(
        AyahPlaybackItem(
          surahNumber: task.surahNumber,
          ayahNumber: a,
          surahArabicName: task.surahArabicName,
          textArabic: QuranTextData.getAyahText(
            task.surahNumber,
            a,
            task.surahArabicName,
          ),
        ),
      );
    }
    await _audioService.loadAyahPortion(items, autoPlay: true);
  }

  Future<void> playAyahRange({
    required int surahNumber,
    required String surahArabicName,
    required int fromAyah,
    required int toAyah,
    int? startAyah,
    bool autoPlay = true,
  }) async {
    final List<AyahPlaybackItem> items = [];
    int initialIndex = 0;
    for (int a = fromAyah; a <= toAyah; a++) {
      if (startAyah != null && a == startAyah) {
        initialIndex = items.length;
      }
      items.add(
        AyahPlaybackItem(
          surahNumber: surahNumber,
          ayahNumber: a,
          surahArabicName: surahArabicName,
          textArabic: QuranTextData.getAyahText(
            surahNumber,
            a,
            surahArabicName,
          ),
        ),
      );
    }
    await _audioService.loadAyahPortion(
      items,
      startIndex: initialIndex,
      autoPlay: autoPlay,
    );
  }

  Future<void> togglePlayPause() => _audioService.togglePlayPause();
  Future<void> playSegments(
    List<MadaniPageInfo> segments, {
    int? startSurah,
    int? startAyah,
  }) {
    final items = _segmentItems(segments);
    final initial = startSurah == null
        ? 0
        : items.indexWhere(
            (a) => a.surahNumber == startSurah && a.ayahNumber == startAyah,
          );
    return _audioService.loadAyahPortion(
      items,
      startIndex: initial < 0 ? 0 : initial,
    );
  }

  Future<void> applySegments(List<MadaniPageInfo> segments) =>
      _audioService.applyPortion(_segmentItems(segments));
  List<AyahPlaybackItem> _segmentItems(List<MadaniPageInfo> segments) => [
    for (final part in segments)
      for (var ayah = part.startAyah; ayah <= part.endAyah; ayah++)
        AyahPlaybackItem(
          surahNumber: part.surahNumber,
          ayahNumber: ayah,
          surahArabicName: part.surahArabicName,
          textArabic: QuranTextData.getAyahText(part.surahNumber, ayah),
        ),
  ];
  Future<void> applyAyahRange({
    required int surahNumber,
    required int fromAyah,
    required int toAyah,
  }) {
    final surah = AppConstants.getSurah(surahNumber);
    return _audioService.applyPortion(
      List.generate(
        toAyah - fromAyah + 1,
        (index) => AyahPlaybackItem(
          surahNumber: surahNumber,
          ayahNumber: fromAyah + index,
          surahArabicName: surah.nameArabic,
          textArabic: QuranTextData.getAyahText(surahNumber, fromAyah + index),
        ),
      ),
    );
  }

  Future<void> play() => _audioService.play();
  Future<void> pause() => _audioService.pause();
  Future<void> stop({bool clearQueue = false}) =>
      _audioService.stop(clearQueue: clearQueue);
  Future<void> skipNext() => _audioService.skipNext();
  Future<void> skipPrevious() => _audioService.skipPrevious();
  Future<void> seekToAyahIndex(int index) =>
      _audioService.seekToAyahIndex(index);

  void setRepetitionSettings({
    int? ayahRepeats,
    int? portionCycles,
    int? intervalDelay,
    ReciterInfo? reciter,
    bool? autoDownload,
  }) {
    _audioService.setRepetitionSettings(
      ayahRepeats: ayahRepeats,
      portionCycles: portionCycles,
      intervalDelay: intervalDelay,
      reciter: reciter,
      autoDownload: autoDownload,
    );
    // Selection callbacks may immediately apply a range. They must see the
    // newly selected riwayah rather than the previous asynchronous stream value.
    if (!isClosed) emit(_audioService.currentState);
  }

  /// Switches between the memorisation mode and the recitation mode.
  void setPlaybackMode(PlaybackMode mode) {
    _audioService.setPlaybackMode(mode);
    if (!isClosed) emit(_audioService.currentState);
  }

  /// Starts continuous recitation of a whole surah; the engine then keeps
  /// going into the next surah until the user stops it.
  Future<void> playSurahContinuously(int surahNumber) async {
    setPlaybackMode(PlaybackMode.tilawa);
    await _audioService.loadAyahPortion(await _surahQueue(surahNumber));
  }

  /// Builds the queue of a whole surah. The audio engine calls it when
  /// continuous recitation reaches the end of the current surah.
  Future<List<AyahPlaybackItem>> _surahQueue(int surahNumber) async {
    final surah = AppConstants.getSurah(surahNumber);
    return List.generate(
      surah.totalAyahs,
      (index) => AyahPlaybackItem(
        surahNumber: surahNumber,
        ayahNumber: index + 1,
        surahArabicName: surah.nameArabic,
        textArabic: QuranTextData.getAyahText(
          surahNumber,
          index + 1,
          surah.nameArabic,
        ),
      ),
    );
  }

  @override
  Future<void> close() {
    _progressSubscription?.cancel();
    return super.close();
  }
}
