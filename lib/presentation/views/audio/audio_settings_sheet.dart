import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/audio/hybrid_audio_player_service.dart';
import '../../../core/constants/app_constants.dart';
import '../../blocs/audio/audio_cubit.dart';
import 'audio_sources_dialog.dart';
import 'reciter_audio_download_screen.dart';

class AudioSettingsSheet extends StatelessWidget {
  const AudioSettingsSheet({super.key});
  static Future<void> show(BuildContext context) => showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => const AudioSettingsSheet(),
  );
  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<AudioCubit, PlaybackProgressState>(
    builder: (context, state) {
      final audio = context.read<AudioCubit>();
      Widget setting(
        String title,
        int value,
        int min,
        int max,
        void Function(int) change,
      ) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('$title: $value'),
          Slider(
            value: value.toDouble(),
            min: min.toDouble(),
            max: max.toDouble(),
            divisions: max - min,
            label: '$value',
            onChanged: (v) => change(v.round()),
          ),
        ],
      );
      return SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'إعدادات التلاوة · ${AppConstants.getRiwayah(state.reciter.riwayahId).nameArabic}',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              key: ValueKey('settings-riwayah-${state.reciter.riwayahId}'),
              initialValue: state.reciter.riwayahId,
              decoration: const InputDecoration(labelText: 'الرواية'),
              isExpanded: true,
              items: AppConstants.availableRiwayat
                  .map(
                    (r) => DropdownMenuItem(
                      value: r.id,
                      child: Text(r.nameArabic),
                    ),
                  )
                  .toList(),
              onChanged: (id) {
                if (id != null) {
                  audio.setRepetitionSettings(
                    reciter: AppConstants.getRecitersForRiwayah(id).first,
                  );
                }
              },
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              key: ValueKey(state.reciter.id),
              initialValue: state.reciter.id,
              isExpanded: true,
              items: AppConstants.availableReciters
                  .where((r) => r.riwayahId == state.reciter.riwayahId)
                  .map(
                    (r) => DropdownMenuItem(
                      value: r.id,
                      child: Text(
                        r.nameArabic,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (id) {
                if (id != null) {
                  audio.setRepetitionSettings(
                    reciter: AppConstants.availableReciters.firstWhere(
                      (r) => r.id == id,
                    ),
                  );
                }
              },
            ),
            const SizedBox(height: 20),
            setting(
              state.reciter.riwayahId == 'hafs'
                  ? 'تكرار الآية'
                  : 'تكرار السورة',
              state.targetAyahRepeats,
              1,
              50,
              (v) => audio.setRepetitionSettings(ayahRepeats: v),
            ),
            setting(
              'تكرار المقطع',
              state.targetPortionCycles,
              1,
              30,
              (v) => audio.setRepetitionSettings(portionCycles: v),
            ),
            setting(
              'الفاصل بالثواني',
              state.intervalDelaySeconds,
              0,
              15,
              (v) => audio.setRepetitionSettings(intervalDelay: v),
            ),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('حفظ التلاوات التي أستمع إليها'),
              subtitle: const Text(
                'يستخدم مساحة الجهاز والإنترنت. بعض القراء يُحفظ لهم تسجيل السورة كاملًا.',
              ),
              value: state.autoDownload,
              onChanged: (value) =>
                  audio.setRepetitionSettings(autoDownload: value),
            ),
            ListTile(
              key: const ValueKey('download-reciter-audio'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.download_for_offline_outlined),
              title: Text('نزّل صوت ${state.reciter.nameArabic}'),
              subtitle: const Text(
                'التلاوة كاملة على جهازك، بتشتغل من غير إنترنت',
              ),
              onTap: () {
                final navigator = Navigator.of(context);
                navigator.pop();
                navigator.push(
                  MaterialPageRoute<void>(
                    builder: (_) =>
                        ReciterAudioDownloadScreen(reciter: state.reciter),
                  ),
                );
              },
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                onPressed: () => AudioSourcesDialog.show(context),
                icon: const Icon(Icons.library_music_outlined, size: 18),
                label: const Text('مصادر التلاوات'),
              ),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('تم'),
            ),
          ],
        ),
      );
    },
  );
}
