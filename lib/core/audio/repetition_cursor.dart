/// The same cursor drives playback and deterministic N × M tests.
class RepetitionCursor {
  int length = 0;
  int index = 0;
  int repeat = 1;
  int cycle = 1;
  int repeats = 3;
  int cycles = 1;

  void reset({int? length, int startIndex = 0}) {
    this.length = length ?? this.length;
    index = this.length == 0 ? 0 : startIndex.clamp(0, this.length - 1);
    repeat = 1;
    cycle = 1;
  }

  bool advance() {
    if (length == 0) return false;
    if (repeat < repeats) {
      repeat++;
      return true;
    }
    if (index < length - 1) {
      index++;
      repeat = 1;
      return true;
    }
    if (cycle < cycles) {
      cycle++;
      index = 0;
      repeat = 1;
      return true;
    }
    return false;
  }
}
