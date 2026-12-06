import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/audio/hybrid_audio_player_service.dart';
import '../../../core/constants/app_constants.dart';
import '../../blocs/audio/audio_cubit.dart';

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
              'إعدادات ${state.mode == PlaybackMode.tilawa ? 'التلاوة' : 'الحفظ'} · ${AppConstants.getRiwayah(state.reciter.riwayahId).nameArabic}',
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
            if (state.mode == PlaybackMode.hifz) ...[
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
            ] else
              const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text(
                  'وضع التلاوة يقرأ السورة كاملة ثم ينتقل للتالية تلقائيًا. '
                  'إعدادات التكرار والترديد تظهر في وضع الحفظ.',
                ),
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
