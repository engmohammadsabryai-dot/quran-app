import 'dart:io';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/constants/app_constants.dart';
import '../../../data/datasources/local/kids_garden_data.dart';

class KidsJourneyState extends Equatable {
  final bool loading;
  final KidsGardenData data;
  final int? celebratedSurah;
  const KidsJourneyState({
    this.loading = true,
    this.data = const KidsGardenData(),
    this.celebratedSurah,
  });

  ChildProfile? get child => data.activeChild;
  bool get needsSetup => !loading && data.children.isEmpty;
  int get stars => data.totalStars;
  int get availableStars => data.availableStars;
  int get streak => data.streakDays;
  int get weekStars => data.weekStars;

  SurahProgress progressFor(int surah) =>
      data.progress[surah] ?? const SurahProgress();

  /// The surah the child should continue from: the first one in the open
  /// journeys that is not finished yet.
  int get currentSurah {
    for (final gate in KidsJourney.gates) {
      for (var surah = gate.fromSurah; surah <= gate.toSurah; surah++) {
        if (progressFor(surah).stars == 0) return surah;
      }
    }
    return KidsJourney.gates.last.toSurah;
  }

  bool isGateUnlocked(JourneyGate gate) {
    final index = KidsJourney.gates.indexOf(gate);
    if (index <= 0) return true;
    final previous = KidsJourney.gates[index - 1];
    var done = 0;
    for (var surah = previous.fromSurah; surah <= previous.toSurah; surah++) {
      if (progressFor(surah).stars > 0) done += 1;
    }
    return done >= 3;
  }

  int starsInGate(JourneyGate gate) {
    var total = 0;
    for (var surah = gate.fromSurah; surah <= gate.toSurah; surah++) {
      total += progressFor(surah).stars;
    }
    return total;
  }

  KidsJourneyState copyWith({
    bool? loading,
    KidsGardenData? data,
    int? celebratedSurah,
    bool clearCelebration = false,
  }) => KidsJourneyState(
    loading: loading ?? this.loading,
    data: data ?? this.data,
    celebratedSurah: clearCelebration
        ? null
        : (celebratedSurah ?? this.celebratedSurah),
  );

  @override
  List<Object?> get props => [loading, data, celebratedSurah];
}

/// Owns the kids garden: the children, the journey progress, the garden items
/// and the saved words. Everything is kept on the device.
class KidsJourneyCubit extends Cubit<KidsJourneyState> {
  final KidsGardenRepository repository;
  String? _profileId;
  KidsJourneyCubit({KidsGardenRepository? repository})
    : repository = repository ?? KidsGardenRepository(),
      super(const KidsJourneyState());

  void bindProfile(String profileId) {
    if (_profileId == profileId) return;
    _profileId = profileId;
    emit(
      KidsJourneyState(loading: false, data: repository.load(profileId)),
    );
  }

  void _commit(KidsGardenData next, {int? celebratedSurah}) {
    final id = _profileId;
    if (id != null) repository.save(id, next);
    emit(
      KidsJourneyState(
        loading: false,
        data: next,
        celebratedSurah: celebratedSurah,
      ),
    );
  }

  void clearCelebration() {
    emit(state.copyWith(clearCelebration: true));
  }

  void addChild(String name, {String avatar = 'boy', String? photoPath}) {
    final id = 'child-${DateTime.now().microsecondsSinceEpoch}';
    final child = ChildProfile(
      id: id,
      name: name.trim().isEmpty ? 'بطل' : name.trim(),
      avatar: avatar,
      photoPath: photoPath,
    );
    _commit(
      state.data.copyWith(
        children: [...state.data.children, child],
        activeChildId: id,
      ),
    );
  }

  void selectChild(String id) {
    _commit(state.data.copyWith(activeChildId: id));
  }

  void updateChild(ChildProfile child) {
    _commit(
      state.data.copyWith(
        children: state.data.children
            .map((c) => c.id == child.id ? child : c)
            .toList(),
      ),
    );
  }

  Map<int, SurahProgress> _bump(
    Map<int, SurahProgress> progress,
    int surah,
    SurahProgress Function(SurahProgress) change,
  ) {
    final current = progress[surah] ?? const SurahProgress();
    return {...progress, surah: change(current)};
  }

  void markListened(int surah, int ayah) {
    final current = state.progressFor(surah);
    if (current.listened.contains(ayah)) return;
    final listened = {...current.listened, ayah};
    final next = _bump(
      state.data.progress,
      surah,
      (p) => p.copyWith(
        listened: listened,
        points: p.points + 1,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    _commit(
      state.data.copyWith(
        progress: next,
        activity: _addActivity(state.data.activity, 1),
      ),
    );
  }

  void markMemorized(int surah, int ayah) {
    final current = state.progressFor(surah);
    if (current.memorized.contains(ayah)) return;
    final memorized = {...current.memorized, ayah};
    final next = _bump(
      state.data.progress,
      surah,
      (p) => p.copyWith(
        memorized: memorized,
        points: p.points + 1,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    _commit(
      state.data.copyWith(
        progress: next,
        activity: _addActivity(state.data.activity, 1),
      ),
    );
  }

  /// Called when the child reaches the end of a surah. Returns true when the
  /// surah became complete for the first time (star + gift).
  bool finishSurah(int surah) {
    final total = AppConstants.getSurah(surah).totalAyahs;
    final current = state.progressFor(surah);
    if (current.stars > 0) return false;
    final gift = KidsGardenCatalog.giftForSurah(surah);
    final unlocked = {...state.data.unlockedItems};
    unlocked.putIfAbsent(gift.id, () => DateTime.now().millisecondsSinceEpoch);
    final next = _bump(
      state.data.progress,
      surah,
      (p) => p.copyWith(
        stars: 1,
        points: p.points + 5,
        updatedAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    _commit(
      state.data.copyWith(
        progress: next,
        unlockedItems: unlocked,
        activity: _addActivity(state.data.activity, 5),
      ),
      celebratedSurah: surah,
    );
    return total > 0;
  }

  bool unlockItem(String itemId) {
    final item = KidsGardenCatalog.byId(itemId);
    if (item == null || item.isGift) return false;
    if (state.data.unlockedItems.containsKey(itemId)) return false;
    if (state.data.availableStars < item.starCost) return false;
    _commit(
      state.data.copyWith(
        unlockedItems: {
          ...state.data.unlockedItems,
          itemId: DateTime.now().millisecondsSinceEpoch,
        },
      ),
    );
    return true;
  }

  void saveWord(SavedWord word) {
    final exists = state.data.words.any(
      (w) => w.surah == word.surah && w.ayah == word.ayah && w.word == word.word,
    );
    if (exists) return;
    _commit(state.data.copyWith(words: [...state.data.words, word]));
  }

  void removeWord(SavedWord word) {
    _commit(
      state.data.copyWith(
        words: state.data.words
            .where(
              (w) =>
                  !(w.surah == word.surah &&
                      w.ayah == word.ayah &&
                      w.word == word.word),
            )
            .toList(),
      ),
    );
  }

  Future<File?> exportBackup() async {
    try {
      return await repository.exportBackup(state.data);
    } catch (_) {
      return null;
    }
  }

  Future<bool> importBackup(File file) async {
    try {
      final imported = await repository.importBackup(file);
      _commit(imported);
      return true;
    } catch (_) {
      return false;
    }
  }

  Map<String, int> _addActivity(Map<String, int> activity, int points) {
    final now = DateTime.now();
    final key =
        '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
    return {...activity, key: (activity[key] ?? 0) + points};
  }
}
