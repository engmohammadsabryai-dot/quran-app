import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/constants/app_constants.dart';
import '../../blocs/audio/audio_cubit.dart';

class RiwayahListeningCard extends StatelessWidget {
  final int surahNumber;
  const RiwayahListeningCard({super.key, required this.surahNumber});
  @override
  Widget build(BuildContext context) {
    final state = context.watch<AudioCubit>().state;
    final riwayah = AppConstants.getRiwayah(state.reciter.riwayahId);
    return Card(
      margin: const EdgeInsets.all(16),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.headphones, size: 38),
            Text(
              'سورة ${AppConstants.getSurah(surahNumber).nameArabic}',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(
              '${riwayah.nameArabic}\n${state.reciter.nameArabic}',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            if (state.notice != null)
              Text(
                state.notice!,
                key: const ValueKey('riwayah-notice'),
                textAlign: TextAlign.center,
              )
            else if (state.totalAyahs > 1)
              const Text(
                'التلاوة آية بآية من الآية المختارة، مع تظليل الآية أثناء السماع.',
                key: ValueKey('riwayah-per-ayah'),
                textAlign: TextAlign.center,
              )
            else
              const Text(
                'التلاوة هنا للسورة كاملة بالرواية المختارة. افتح حفص لحفظ نطاق الآيات مع المصحف والتظليل المتزامن.',
                key: ValueKey('riwayah-whole-surah'),
                textAlign: TextAlign.center,
              ),
            const SizedBox(height: 8),
            Center(
              child: ElevatedButton.icon(
                onPressed: () {
                  final audio = context.read<AudioCubit>();
                  if (state.currentItem == null ||
                      state.currentItem!.surahNumber != surahNumber) {
                    final surah = AppConstants.getSurah(surahNumber);
                    audio.playAyahRange(
                      surahNumber: surahNumber,
                      surahArabicName: surah.nameArabic,
                      fromAyah: 1,
                      toAyah: surah.totalAyahs,
                    );
                  } else {
                    audio.togglePlayPause();
                  }
                },
                icon: Icon(
                  state.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                ),
                label: Text(state.isPlaying ? 'إيقاف مؤقت' : 'تشغيل السورة'),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => context.read<AudioCubit>().setRepetitionSettings(
                reciter: AppConstants.availableReciters.firstWhere(
                  (r) => r.id == 'husary_murattal',
                ),
              ),
              child: const Text('العودة لحفظ الآيات · حفص'),
            ),
          ],
        ),
      ),
    );
  }
}
