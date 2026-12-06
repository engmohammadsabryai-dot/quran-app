import 'package:flutter/material.dart';
import '../../../../core/audio/hybrid_audio_player_service.dart';
import '../../../../core/constants/app_constants.dart';

class RepetitionControllerCard extends StatelessWidget {
  final PlaybackProgressState audioState;
  final int surahNumber, fromAyah, toAyah;
  final String surahArabicName;
  final VoidCallback onPlayRange, onTogglePlayPause, onSkipNext, onSkipPrevious;
  final void Function(int) onSetAyahRepeats,
      onSetPortionCycles,
      onSetIntervalDelay;
  final void Function(ReciterInfo) onReciterChanged;
  const RepetitionControllerCard({
    super.key,
    required this.audioState,
    required this.surahNumber,
    required this.surahArabicName,
    required this.fromAyah,
    required this.toAyah,
    required this.onPlayRange,
    required this.onTogglePlayPause,
    required this.onSkipNext,
    required this.onSkipPrevious,
    required this.onSetAyahRepeats,
    required this.onSetPortionCycles,
    required this.onSetIntervalDelay,
    required this.onReciterChanged,
  });

  Widget _setting(
    String title,
    int value,
    int minimum,
    int maximum,
    void Function(int) changed,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        '$title: $value',
        style: const TextStyle(fontWeight: FontWeight.bold),
      ),
      Slider(
        value: value.clamp(minimum, maximum).toDouble(),
        min: minimum.toDouble(),
        max: maximum.toDouble(),
        divisions: maximum - minimum,
        label: '$value',
        onChanged: (v) => changed(v.round()),
      ),
    ],
  );
  @override
  Widget build(BuildContext context) {
    if (audioState.mode == PlaybackMode.tilawa) return _tilawaCard(context);
    return Card(
    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'التكرار والتثبيت',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            audioState.reciter.riwayahId == 'hafs'
                ? '${audioState.reciter.nameArabic}\nسورة $surahArabicName · الآيات $fromAyah–$toAyah'
                : '${audioState.reciter.nameArabic}\nسورة $surahArabicName كاملة · ${AppConstants.getRiwayah(audioState.reciter.riwayahId).nameArabic}',
          ),
          const SizedBox(height: 12),
          if (audioState.isInIntervalDelay)
            Text(
              'فرصة الترديد: ${audioState.intervalSecondsRemaining} ثانية${audioState.isPlaying ? '' : ' · متوقف مؤقتًا'}',
            ),
          if (audioState.currentItem != null)
            Text(
              '${audioState.currentItem!.isWholeSurah ? 'السورة كاملة' : 'الآية ${audioState.currentItem!.ayahNumber}'} · التكرار ${audioState.currentAyahRepeatCount}/${audioState.targetAyahRepeats} · الدورة ${audioState.currentPortionCycle}/${audioState.targetPortionCycles}',
            ),
          const SizedBox(height: 12),
          _setting(
            audioState.reciter.riwayahId == 'hafs'
                ? 'تكرار الآية N'
                : 'تكرار السورة N',
            audioState.targetAyahRepeats,
            1,
            50,
            onSetAyahRepeats,
          ),
          _setting(
            'تكرار المقطع M',
            audioState.targetPortionCycles,
            1,
            30,
            onSetPortionCycles,
          ),
          _setting(
            'الفاصل الصامت T بالثواني',
            audioState.intervalDelaySeconds,
            0,
            15,
            onSetIntervalDelay,
          ),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              IconButton(
                tooltip: 'الآية السابقة',
                onPressed: onSkipPrevious,
                icon: const Icon(Icons.skip_next),
              ),
              FilledButton.icon(
                onPressed: audioState.currentItem == null
                    ? onPlayRange
                    : onTogglePlayPause,
                icon: Icon(
                  audioState.isPlaying ? Icons.pause : Icons.play_arrow,
                ),
                label: Text(audioState.isPlaying ? 'مؤقت' : 'تشغيل / استئناف'),
              ),
              IconButton(
                tooltip: 'الآية التالية',
                onPressed: onSkipNext,
                icon: const Icon(Icons.skip_previous),
              ),
            ],
          ),
        ],
      ),
    ),
    );
  }

  /// Recitation mode shows only what a continuous reading needs: no repeat
  /// count, no echo delay, no cycle counter.
  Widget _tilawaCard(BuildContext context) => Card(
    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'وضع التلاوة',
            style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            '${audioState.reciter.nameArabic}\n'
            'سورة ${audioState.currentItem?.surahArabicName ?? surahArabicName} · '
            '${AppConstants.getRiwayah(audioState.reciter.riwayahId).nameArabic}',
          ),
          const SizedBox(height: 8),
          const Text(
            'قراءة متصلة: السورة تُقرأ كاملة ثم تنتقل للسورة التالية تلقائيًا، '
            'بدون تكرار ولا ترديد.',
          ),
          if (audioState.isBuffering)
            const Padding(
              padding: EdgeInsets.only(top: 8),
              child: LinearProgressIndicator(),
            ),
          if (audioState.errorMessage != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                audioState.errorMessage!,
                style: const TextStyle(color: Colors.red, fontSize: 12),
              ),
            ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              IconButton(
                tooltip: 'السابق',
                onPressed: onSkipPrevious,
                icon: const Icon(Icons.skip_next),
              ),
              FilledButton.icon(
                onPressed: audioState.currentItem == null
                    ? onPlayRange
                    : onTogglePlayPause,
                icon: Icon(
                  audioState.isPlaying ? Icons.pause : Icons.play_arrow,
                ),
                label: Text(
                  audioState.isPlaying ? 'إيقاف مؤقت' : 'تشغيل التلاوة',
                ),
              ),
              IconButton(
                tooltip: 'التالي',
                onPressed: onSkipNext,
                icon: const Icon(Icons.skip_previous),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
