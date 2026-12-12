import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// A tiny JSON file of reader choices (which tafsir book, for now).
class ReaderPrefs {
  ReaderPrefs._();
  static final ReaderPrefs instance = ReaderPrefs._();

  final Map<String, String> _values = <String, String>{};
  File? _file;
  bool _loaded = false;

  Future<void> init() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final base = await getApplicationDocumentsDirectory();
      _file = File(p.join(base.path, 'reader_prefs.json'));
      if (await _file!.exists()) {
        final raw = jsonDecode(await _file!.readAsString());
        if (raw is Map) {
          raw.forEach((key, value) => _values['$key'] = '$value');
        }
      }
    } on Exception {
      // No writable folder: choices stay in memory for this session.
    }
  }

  String? get(String key) => _values[key];

  Future<void> set(String key, String value) async {
    _values[key] = value;
    final file = _file;
    if (file == null) return;
    try {
      await file.parent.create(recursive: true);
      await file.writeAsString(jsonEncode(_values));
    } on FileSystemException {
      // The value stays in memory; the next change retries the write.
    }
  }
}
