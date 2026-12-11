import 'dart:io';

import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Keeps a reciter's whole recitation on the device.
///
/// The audio is not shipped inside the app: the reader taps one button, sees
/// how big it is, and the surahs arrive one after another. What already
/// arrived stays, so a download that is stopped or cut off continues from the
/// next surah instead of starting over. Files land where the player already
/// looks for them (`audio/<reciter>/surah_XXX.mp3`), so playback turns offline
/// with no other change.
class ReciterAudioStore {
  ReciterAudioStore._();
  static final ReciterAudioStore instance = ReciterAudioStore._();

  static const int surahCount = 114;

  Directory? _base;

  Future<Directory> _dirFor(String reciterId) async {
    _base ??= await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(_base!.path, 'audio', reciterId));
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  File _file(Directory dir, int surah) =>
      File(p.join(dir.path, 'surah_${surah.toString().padLeft(3, '0')}.mp3'));

  /// Surahs already stored on the device for this reciter.
  Future<int> downloadedSurahs(String reciterId) async {
    final dir = await _dirFor(reciterId);
    var count = 0;
    for (var surah = 1; surah <= surahCount; surah++) {
      final file = _file(dir, surah);
      if (file.existsSync() && file.lengthSync() > 20000) count++;
    }
    return count;
  }

  /// Bytes already stored for this reciter.
  Future<int> storedBytes(String reciterId) async {
    final dir = await _dirFor(reciterId);
    var bytes = 0;
    for (var surah = 1; surah <= surahCount; surah++) {
      final file = _file(dir, surah);
      if (file.existsSync()) bytes += file.lengthSync();
    }
    return bytes;
  }

  Future<void> deleteAll(String reciterId) async {
    final dir = await _dirFor(reciterId);
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  /// The exact size of the recitation, measured from the server with one small
  /// request per surah, so the button can say the real number.
  Future<int> measure({
    required String Function(int surah) urlFor,
    void Function(int done, int total)? onProgress,
    bool Function()? isCancelled,
  }) async {
    final dio = Dio();
    var total = 0;
    for (var surah = 1; surah <= surahCount; surah++) {
      if (isCancelled?.call() ?? false) break;
      try {
        final response = await dio.head<int>(urlFor(surah));
        final length = response.headers.value(Headers.contentLengthHeader);
        total += int.tryParse(length ?? '') ?? 0;
      } catch (_) {
        // A missing answer only makes the number slightly short.
      }
      onProgress?.call(surah, surahCount);
    }
    return total;
  }

  /// Downloads every missing surah. Returns the number of surahs on disk.
  Future<int> download({
    required String reciterId,
    required String Function(int surah) urlFor,
    void Function(int surahsDone, int receivedBytes, int totalBytes)?
    onProgress,
    int totalBytes = 0,
    bool Function()? isCancelled,
  }) async {
    final dir = await _dirFor(reciterId);
    final dio = Dio();
    var done = await downloadedSurahs(reciterId);
    var received = await storedBytes(reciterId);
    onProgress?.call(done, received, totalBytes);
    for (var surah = 1; surah <= surahCount; surah++) {
      if (isCancelled?.call() ?? false) break;
      final file = _file(dir, surah);
      if (file.existsSync() && file.lengthSync() > 20000) continue;
      final part = File('${file.path}.part');
      try {
        await dio.download(
          urlFor(surah),
          part.path,
          deleteOnError: false,
          onReceiveProgress: (count, _) =>
              onProgress?.call(done, received + count, totalBytes),
        );
        if (await part.exists() && part.lengthSync() > 20000) {
          await part.rename(file.path);
          received += file.lengthSync();
          done++;
          onProgress?.call(done, received, totalBytes);
        } else {
          if (await part.exists()) await part.delete();
        }
      } catch (_) {
        // Keep going: one failing surah must not stop the whole recitation.
        if (await part.exists()) await part.delete();
      }
    }
    return downloadedSurahs(reciterId);
  }
}
