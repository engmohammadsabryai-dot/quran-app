import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../blocs/kids/kids_garden_cubit.dart';

class BubblePopQuizDialog extends StatelessWidget {
  const BubblePopQuizDialog({super.key});
  static Future<void> show(BuildContext context) =>
      showDialog(context: context, builder: (_) => const BubblePopQuizDialog());
  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<KidsGardenCubit, KidsGardenState>(
    builder: (context, state) {
      final cubit = context.read<KidsGardenCubit>();
      if (!state.isQuizActive) {
        return AlertDialog(
          title: const Text('أحسنت! ⭐'),
          content: Text(
            '${state.mascotName}، أكملت ترتيب الآيات. نتيجتك ${state.quizScore} كلمة صحيحة.',
          ),
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('إلى البستان'),
            ),
          ],
        );
      }
      final question = state.questions[state.currentQuestionIndex];
      return AlertDialog(
        title: Text('ترتيب الآية · سورة ${question.surahName}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'اختر الكلمات بالترتيب (${state.currentQuestionIndex + 1}/${state.questions.length})',
              ),
              const SizedBox(height: 16),
              Text(
                question.orderedWords.take(state.currentWordIndex).join(' '),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Amiri',
                  fontSize: 25,
                  height: 1.7,
                ),
              ),
              const SizedBox(height: 20),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 10,
                runSpacing: 12,
                children: [
                  for (final entry in question.bubbleOptions.asMap().entries)
                    FilledButton.tonal(
                      key: ValueKey('bubble-${entry.key}'),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.all(18),
                        shape: const StadiumBorder(),
                      ),
                      onPressed: state.usedBubbleIndices.contains(entry.key)
                          ? null
                          : () => cubit.answerBubbleQuestion(
                              entry.value,
                              optionIndex: entry.key,
                            ),
                      child: Text(
                        entry.value,
                        style: const TextStyle(
                          fontFamily: 'Amiri',
                          fontSize: 22,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 18),
              Text(state.mascotSpeechText, textAlign: TextAlign.center),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              cubit.closeQuiz();
              Navigator.pop(context);
            },
            child: const Text('إغلاق'),
          ),
        ],
      );
    },
  );
}
