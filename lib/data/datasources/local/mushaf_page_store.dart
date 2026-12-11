import 'dart:async';
import 'dart:io';

import 'package:archive/archive_io.dart';
import 'package:dio/dio.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Keeps the 604 Madani mushaf pages on the device.
///
/// The light build ships without the page artwork: the pages arrive as one
/// compressed archive that is downloaded on demand, kept in the app's
/// documents folder, and reused offline afterwards. A download that is cut
/// short keeps its partial file and continues from where it stopped.
class MushafPageStore {
  MushafPageStore._();
  static final MushafPageStore instance = MushafPageStore._();

  static const String pagesZipUrl =
      'https://github.com/engmohammadsabryai-dot/quran-app/releases/download/'
      'apk-preview/mushaf-pages.zip';
  static const int pageCount = 604;
  static const int approxBytes = 64000000;

  Directory? _dir;
  bool _ready = false;

  bool get isReady => _ready;

  Future<void> init() async {
    if (_ready) return;
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'mushaf_pages'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    _dir = dir;
    _ready = true;
  }

  File? fileFor(int page) {
    final dir = _dir;
    if (dir == null) return null;
    return File(p.join(dir.path, '${page.toString().padLeft(3, '0')}.webp'));
  }

  bool has(int page) {
    final file = fileFor(page);
    if (file == null || !file.existsSync()) return false;
    return file.lengthSync() > 20000;
  }

  int get downloadedPages {
    if (_dir == null) return 0;
    var count = 0;
    for (var page = 1; page <= pageCount; page++) {
      if (has(page)) count++;
    }
    return count;
  }

  bool get isComplete => downloadedPages >= pageCount;

  Future<File> _partFile(Directory dir) async =>
      File(p.join(dir.path, 'pages.zip.part'));

  /// Bytes already on disk for an unfinished download.
  Future<int> pendingBytes() async {
    await init();
    final part = await _partFile(_dir!);
    return part.existsSync() ? part.lengthSync() : 0;
  }

  /// Downloads and unpacks the pages. [onProgress] reports (received, total).
  /// Returns true when the pages are complete on disk.
  Future<bool> download({
    required void Function(int received, int total) onProgress,
    bool Function()? isCancelled,
  }) async {
    await init();
    final dir = _dir!;
    final part = await _partFile(dir);
    var received = part.existsSync() ? part.lengthSync() : 0;
    var total = received + approxBytes;

    final dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(minutes: 15),
      ),
    );
    Response<ResponseBody>? response;
    try {
      response = await dio.get<ResponseBody>(
        pagesZipUrl,
        options: Options(
          responseType: ResponseType.stream,
          followRedirects: true,
          headers: received > 0
              ? <String, String>{'Range': 'bytes=$received-'}
              : null,
          validateStatus: (status) => status != null && status < 400,
        ),
      );
    } on DioException catch (e) {
      // 416 يعني إن الملف الجزئي اللي على الجهاز مكتمل أصلاً، فبنفك
      // الضغط على طول بدل ما نعتبره فشل.
      if (e.response?.statusCode != 416) rethrow;
      response = null;
    }

    if (response != null) {
      final lengthHeader = response.headers.value(Headers.contentLengthHeader);
      final chunk = int.tryParse(lengthHeader ?? '') ?? 0;
      if (chunk > 0) total = received + chunk;

      final sink = part.openWrite(mode: FileMode.append);
      try {
        await for (final data in response.data!.stream) {
          sink.add(data);
          received += data.length;
          onProgress(received, total);
          if (isCancelled?.call() ?? false) {
            await sink.flush();
            await sink.close();
            return false;
          }
        }
      } finally {
        await sink.flush();
        await sink.close();
      }
    }

    final archive = ZipDecoder().decodeBuffer(InputFileStream(part.path));
    await _extractPages(archive, dir);
    if (part.existsSync()) await part.delete();
    onProgress(total, total);
    return isComplete;
  }

  /// بيفك صفحات الـwebp من الأرشيف باسم الملف بس، سواء الأرشيف جواه مجلد
  /// واحد أو ملفات مباشرة. كمان بيمنع أي مسار غريب يكتب بره مجلد التطبيق.
  Future<void> _extractPages(Archive archive, Directory dir) async {
    for (final entry in archive) {
      if (!entry.isFile) continue;
      final name = p.basename(entry.name);
      if (!name.toLowerCase().endsWith('.webp')) continue;
      final target = File(p.join(dir.path, name));
      await target.writeAsBytes(entry.content as List<int>, flush: false);
    }
  }

  /// Removes a partial archive so the next attempt starts clean.
  Future<void> discardPartial() async {
    await init();
    final part = await _partFile(_dir!);
    if (part.existsSync()) await part.delete();
  }

  /// Frees the downloaded pages.
  Future<void> clear() async {
    await init();
    final dir = _dir!;
    await for (final entity in dir.list()) {
      if (entity is File) await entity.delete();
    }
  }
}
