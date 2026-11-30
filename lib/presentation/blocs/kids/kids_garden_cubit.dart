import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../data/datasources/local/database.dart';
import '../../../data/datasources/local/quran_text_data.dart';
import '../../../domain/models/daily_task.dart';
import '../../../domain/models/user_profile.dart';

enum MascotEmotion { happy, excited, proud, thinking, celebrating }

class BubbleQuizQuestion extends Equatable {
  final String prompt, missingWord, fullAyah, surahName;
  final List<String> bubbleOptions, orderedWords;
  const BubbleQuizQuestion({
    required this.prompt,
    required this.missingWord,
    required this.bubbleOptions,
    required this.fullAyah,
    required this.surahName,
    this.orderedWords = const [],
  });
  @override
  List<Object?> get props => [fullAyah, bubbleOptions];
}

class KidsGardenState extends Equatable {
  final int gardenStage,
      waterDropsEarned,
      starsCollected,
      quizScore,
      currentQuestionIndex,
      currentWordIndex;
  final String mascotName, mascotSpeechText;
  final MascotEmotion mascotEmotion;
  final List<BubbleQuizQuestion> questions;
  final List<int> usedBubbleIndices;
  final bool isQuizActive;
  const KidsGardenState({
    this.gardenStage = 1,
    this.waterDropsEarned = 0,
    this.starsCollected = 0,
    this.mascotName = 'بطل القرآن',
    this.mascotEmotion = MascotEmotion.happy,
    this.mascotSpeechText = 'أهلًا بك في بستان القرآن 🌱',
    this.quizScore = 0,
    this.currentQuestionIndex = 0,
    this.currentWordIndex = 0,
    this.questions = const [],
    this.usedBubbleIndices = const [],
    this.isQuizActive = false,
  });
  String get stageTitle => [
    'بذرة القرآن 🌱',
    'البرعم الصغير 🌿',
    'شجرة تنمو 🪴',
    'الشجرة المزهرة 🌸',
    'شجرة مثمرة 🌳',
  ][gardenStage - 1];
  KidsGardenState copyWith({
    int? gardenStage,
    int? waterDropsEarned,
    int? starsCollected,
    int? quizScore,
    int? currentQuestionIndex,
    int? currentWordIndex,
    String? mascotName,
    String? mascotSpeechText,
    MascotEmotion? mascotEmotion,
    List<BubbleQuizQuestion>? questions,
    List<int>? usedBubbleIndices,
    bool? isQuizActive,
  }) => KidsGardenState(
    gardenStage: gardenStage ?? this.gardenStage,
    waterDropsEarned: waterDropsEarned ?? this.waterDropsEarned,
    starsCollected: starsCollected ?? this.starsCollected,
    quizScore: quizScore ?? this.quizScore,
    currentQuestionIndex: currentQuestionIndex ?? this.currentQuestionIndex,
    currentWordIndex: currentWordIndex ?? this.currentWordIndex,
    mascotName: mascotName ?? this.mascotName,
    mascotSpeechText: mascotSpeechText ?? this.mascotSpeechText,
    mascotEmotion: mascotEmotion ?? this.mascotEmotion,
    questions: questions ?? this.questions,
    usedBubbleIndices: usedBubbleIndices ?? this.usedBubbleIndices,
    isQuizActive: isQuizActive ?? this.isQuizActive,
  );
  @override
  List<Object?> get props => [
    gardenStage,
    waterDropsEarned,
    starsCollected,
    mascotName,
    mascotSpeechText,
    mascotEmotion,
    quizScore,
    currentQuestionIndex,
    currentWordIndex,
    usedBubbleIndices,
    isQuizActive,
  ];
}

class KidsGardenCubit extends Cubit<KidsGardenState> {
  final AppDatabase _db;
  String? _userId;
  final Set<String> _earnedTaskIds = {};
  bool _female = false;
  KidsGardenCubit({AppDatabase? db})
    : _db = db ?? AppDatabase.instance,
      super(const KidsGardenState());
  void bindProfile(UserProfile profile) {
    if (_userId == profile.userId) {
      setMascotName(profile.name);
      return;
    }
    _userId = profile.userId;
    _female = profile.gender == 'female';
    final saved = _db.gameProgressFor(profile.userId) ?? {};
    _earnedTaskIds
      ..clear()
      ..addAll((saved['earnedTaskIds'] as List? ?? []).cast<String>());
    emit(
      KidsGardenState(
        gardenStage: (saved['gardenStage'] as int? ?? 1).clamp(1, 5),
        starsCollected: saved['starsCollected'] as int? ?? 0,
        waterDropsEarned: saved['waterDropsEarned'] as int? ?? 0,
        mascotName: profile.name,
      ),
    );
    setMascotName(profile.name);
  }

  void _save(KidsGardenState next) {
    if (_userId != null) {
      _db.saveGameProgress(_userId!, {
        'starsCollected': next.starsCollected,
        'waterDropsEarned': next.waterDropsEarned,
        'gardenStage': next.gardenStage,
        'earnedTaskIds': _earnedTaskIds.toList(),
      });
    }
    emit(next);
  }

  void setMascotName(String name) {
    final clean = name.trim().isEmpty ? 'بطل القرآن' : name.trim();
    emit(
      state.copyWith(
        mascotName: clean,
        mascotSpeechText:
            'أهلًا ${_female ? 'بكِ' : 'بك'} يا $clean! كل ورد تحفظه ينمّي بستانك 🌱',
      ),
    );
  }

  void syncTasks(List<DailyTask> tasks) {
    final completed = tasks
        .where((t) => t.userId == _userId && t.isCompleted && !t.isFridayReview)
        .toList();
    var newCount = 0;
    for (final task in completed) {
      if (_earnedTaskIds.add(task.taskId)) newCount++;
    }
    final count = completed.length;
    final stage = count >= 15
        ? 5
        : count >= 10
        ? 4
        : count >= 6
        ? 3
        : count >= 3
        ? 2
        : 1;
    _save(
      state.copyWith(
        gardenStage: stage,
        starsCollected: state.starsCollected + newCount * 10,
        waterDropsEarned: state.waterDropsEarned + newCount,
        mascotEmotion: newCount > 0
            ? MascotEmotion.celebrating
            : state.mascotEmotion,
        mascotSpeechText: newCount > 0
            ? 'أحسنت يا ${state.mascotName}! حفظك أنمى بستانك وأكسبك نجومًا 🌟'
            : state.mascotSpeechText,
      ),
    );
  }

  void updateStageFromCompletedCount(int count) {
    final stage = count >= 15
        ? 5
        : count >= 10
        ? 4
        : count >= 6
        ? 3
        : count >= 3
        ? 2
        : 1;
    _save(state.copyWith(gardenStage: stage));
  }

  void waterTree() {
    if (state.waterDropsEarned == 0) {
      emit(
        state.copyWith(
          mascotSpeechText: 'أكمل وردك لتحصل على قطرة تسقي بها شجرتك 💧',
        ),
      );
      return;
    }
    _save(
      state.copyWith(
        waterDropsEarned: state.waterDropsEarned - 1,
        mascotEmotion: MascotEmotion.excited,
        mascotSpeechText: 'شكرًا يا ${state.mascotName}! ارتوت شجرتك 💧',
      ),
    );
  }

  void onTaskCompletedCheer(String portion) {
    // Stars are awarded only by syncTasks after the task was actually saved.
    emit(
      state.copyWith(
        mascotSpeechText: 'بارك الله في حفظك يا ${state.mascotName} 🌟',
      ),
    );
  }

  void startQuiz() {
    final questions = <BubbleQuizQuestion>[];
    for (final verse in [(112, 1), (113, 1), (114, 1)]) {
      final text = QuranTextData.getAyahText(verse.$1, verse.$2);
      final words = text
          .split(RegExp(r'\s+'))
          .where((w) => w.isNotEmpty)
          .toList();
      final options = [...words.reversed];
      questions.add(
        BubbleQuizQuestion(
          prompt: 'رتّب كلمات الآية',
          missingWord: words.first,
          bubbleOptions: options,
          orderedWords: words,
          fullAyah: text,
          surahName: verse.$1 == 112
              ? 'الإخلاص'
              : verse.$1 == 113
              ? 'الفلق'
              : 'الناس',
        ),
      );
    }
    emit(
      state.copyWith(
        questions: questions,
        isQuizActive: true,
        quizScore: 0,
        currentQuestionIndex: 0,
        currentWordIndex: 0,
        usedBubbleIndices: [],
        mascotEmotion: MascotEmotion.thinking,
      ),
    );
  }

  bool answerBubbleQuestion(String word, {int? optionIndex}) {
    if (!state.isQuizActive) return false;
    final question = state.questions[state.currentQuestionIndex];
    final index =
        optionIndex ??
        question.bubbleOptions
            .asMap()
            .entries
            .where(
              (e) =>
                  e.value == word && !state.usedBubbleIndices.contains(e.key),
            )
            .firstOrNull
            ?.key;
    if (index == null ||
        state.usedBubbleIndices.contains(index) ||
        word != question.orderedWords[state.currentWordIndex]) {
      emit(
        state.copyWith(
          mascotSpeechText: 'حاول مرة أخرى يا ${state.mascotName} 💪',
        ),
      );
      return false;
    }
    final wordDone = state.currentWordIndex + 1 == question.orderedWords.length;
    final finished =
        wordDone && state.currentQuestionIndex + 1 == state.questions.length;
    final next = state.copyWith(
      quizScore: state.quizScore + 1,
      currentQuestionIndex: wordDone && !finished
          ? state.currentQuestionIndex + 1
          : state.currentQuestionIndex,
      currentWordIndex: wordDone ? 0 : state.currentWordIndex + 1,
      usedBubbleIndices: wordDone ? [] : [...state.usedBubbleIndices, index],
      isQuizActive: !finished,
      starsCollected: state.starsCollected + (finished ? 5 : 0),
      mascotEmotion: finished
          ? MascotEmotion.celebrating
          : MascotEmotion.excited,
      mascotSpeechText: finished
          ? 'أحسنت ترتيب الآيات يا ${state.mascotName}! كسبت 5 نجوم ⭐'
          : 'ترتيب صحيح! أكمل الآية 🌟',
    );
    _save(next);
    return true;
  }

  void closeQuiz() => emit(state.copyWith(isQuizActive: false));
}
