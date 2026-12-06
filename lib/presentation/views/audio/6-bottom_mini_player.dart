import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/audio/hybrid_audio_player_service.dart';
import '../../../core/constants/app_constants.dart';
import '../../blocs/audio/audio_cubit.dart';
import 'audio_settings_sheet.dart';

class BottomMiniPlayer extends StatelessWidget {
  final bool isKidsTheme;
  const BottomMiniPlayer({super.key, this.isKidsTheme = false});
  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<AudioCubit, PlaybackProgressState>(
    builder: (context, state) {
      if (state.currentItem == null && state.errorMessage == null) {
        return const SizedBox.shrink();
      }
      final audio = context.read<AudioCubit>();
      return Material(
        elevation: 6,
        color: Theme.of(context).colorScheme.surface,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              LinearProgressIndicator(
                value: state.duration.inMilliseconds == 0
                    ? 0
                    : (state.position.inMilliseconds /
                              state.duration.inMilliseconds)
                          .clamp(0, 1),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  if (state.isBuffering)
                    const Padding(
                      padding: EdgeInsets.all(6),
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  Expanded(
                    child: Text(
                      '${state.currentItem?.surahArabicName ?? ''} · ${state.currentItem?.isWholeSurah == true ? AppConstants.getRiwayah(state.reciter.riwayahId).nameArabic : 'الآية ${state.currentItem?.ayahNumber ?? ''}'} · ${state.reciter.nameArabic}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ],
              ),
              if (state.isInIntervalDelay)
                Text(
                  'الترديد: ${state.intervalSecondsRemaining} ثانية${state.isPlaying ? '' : ' · مؤقت'}',
                  style: const TextStyle(fontSize: 12),
                ),
              if (state.reciter.sourceType == 'azzawi-timed')
                const Text(
                  'توقيت الآيات مولّد آليًا',
                  style: TextStyle(fontSize: 10),
                ),
              if (state.errorMessage != null)
                Text(
                  state.errorMessage!,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.red, fontSize: 12),
                ),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 4,
                children: [
                  IconButton(
                    tooltip: 'السابق',
                    onPressed: audio.skipPrevious,
                    icon: const Icon(Icons.skip_next),
                  ),
                  IconButton(
                    tooltip: state.isPlaying ? 'إيقاف مؤقت' : 'استئناف',
                    onPressed: audio.togglePlayPause,
                    icon: Icon(
                      state.isPlaying ? Icons.pause_circle : Icons.play_circle,
                    ),
                    iconSize: 34,
                  ),
                  IconButton(
                    tooltip: 'التالي',
                    onPressed: audio.skipNext,
                    icon: const Icon(Icons.skip_previous),
                  ),
                  IconButton(
                    tooltip: 'إيقاف وإعادة المؤشر',
                    onPressed: audio.stop,
                    icon: const Icon(Icons.stop),
                  ),
                  IconButton(
                    tooltip: state.mode == PlaybackMode.tilawa
                        ? 'إعدادات الصوت'
                        : 'إعدادات التكرار',
                    onPressed: () => AudioSettingsSheet.show(context),
                    icon: const Icon(Icons.tune),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}
