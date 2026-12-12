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
    _progressSubscription = _audioService.progressStream.listen((next) {
      final previous = state;
      emit(next);
      _maybeChainContinuous(previous, next);
    });
  }

  /// «تلاوة متتالية»: when the surah's last ayah finishes, carry on with the
  /// next surah, and start over from Al-Fatihah after An-Nas.
  bool _continuous = false;
  bool get continuous => _continuous;
  int _intervalBeforeContinuous = 2;

  /// وضع التلاوة المتتالية بيقرأ من غير وقفة بين الآيات، ويرجّع الوقفة
  /// اللي كان عليها المستخدم أول ما يقفل الوضع.
  void setContinuous(bool value) {
    if (_continuous == value) return;
    if (value) {
      _intervalBeforeContinuous = state.intervalDelaySeconds;
      _audioService.setRepetitionSettings(intervalDelay: 0);
    } else {
      _audioService.setRepetitionSettings(
        intervalDelay: _intervalBeforeContinuous,
      );
    }
    _continuous = value;
  }

  Future<void> _maybeChainContinuous(
    PlaybackProgressState previous,
    PlaybackProgressState next,
  ) async {
    if (!_continuous || next.isPlaying || next.isBuffering) return;
    if (!previous.isPlaying) return;
    final item = previous.currentItem;
    if (item == null || item.isWholeSurah) return;
    final total = AppConstants.getSurah(item.surahNumber).totalAyahs;
    if (item.ayahNumber < total) return;
    final following = item.surahNumber >= 114 ? 1 : item.surahNumber + 1;
    final info = AppConstants.getSurah(following);
    await playAyahRange(
      surahNumber: following,
      surahArabicName: info.nameArabic,
      fromAyah: 1,
      toAyah: info.totalAyahs,
      startAyah: 1,
    );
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
    // وضع التلاوة المتتالية: بعد آخر آية في الصفحة نكمّل لآخر السورة،
    // فالصوت مايقفش عند حدود الصفحة والصفحة تتقلب لوحدها.
    if (_continuous && items.isNotEmpty) {
      final last = items.last;
      final total = AppConstants.getSurah(last.surahNumber).totalAyahs;
      for (int a = last.ayahNumber + 1; a <= total; a++) {
        items.add(
          AyahPlaybackItem(
            surahNumber: last.surahNumber,
            ayahNumber: a,
            surahArabicName: last.surahArabicName,
            textArabic: QuranTextData.getAyahText(
              last.surahNumber,
              a,
              last.surahArabicName,
            ),
          ),
        );
      }
    }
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
  Future<void> stop() => _audioService.stop();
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

  @override
  Future<void> close() {
    _progressSubscription?.cancel();
    return super.close();
  }
}
