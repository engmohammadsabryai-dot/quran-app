import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/painting.dart';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:quran_memorization_engine/core/network/dio_client.dart';
import 'package:quran_memorization_engine/data/datasources/secure/secure_storage_service.dart';

class _Adapter implements HttpClientAdapter {
  int calls = 0;
  String contentType = 'audio/mpeg';
  int failures = 0;
  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? stream,
    Future<void>? cancelFuture,
  ) async {
    calls++;
    if (calls <= failures) {
      throw DioException(
        requestOptions: options,
        type: DioExceptionType.connectionError,
      );
    }
    return ResponseBody.fromBytes(
      [73, 68, 51, 1],
      200,
      headers: {
        'content-type': [contentType],
        'content-length': ['4'],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test(
    'Arabic fonts load from bundled assets without network fetching',
    () async {
      GoogleFonts.config.allowRuntimeFetching = false;
      await GoogleFonts.pendingFonts([
        GoogleFonts.cairo(),
        GoogleFonts.cairo(fontWeight: FontWeight.w700),
        GoogleFonts.amiri(),
        GoogleFonts.amiri(fontWeight: FontWeight.w700),
      ]);
    },
  );

  test('A legacy PIN does not count as device-verified enrollment', () async {
    FlutterSecureStorage.setMockInitialValues({'parental_gate_pin': '9486'});
    final storage = SecureStorageService();
    expect(await storage.getParentalPin(), isNull);
    expect(await storage.verifyParentalPin('9486'), isFalse);
  });

  test('No default parental PIN can unlock the gate', () async {
    final storage = SecureStorageService();
    expect(await storage.verifyParentalPin('1234'), isFalse);
    await expectLater(storage.saveParentalPin('abc'), throwsArgumentError);
    await storage.saveParentalPin('9486');
    expect(await storage.verifyParentalPin('9486'), isTrue);
  });

  test(
    'Five incorrect PIN attempts lock the gate across service instances',
    () async {
      final storage = SecureStorageService();
      await storage.saveParentalPin('9486');
      for (var i = 0; i < 5; i++) {
        expect(await storage.verifyParentalPin('0000'), isFalse);
      }
      expect(await SecureStorageService().verifyParentalPin('9486'), isFalse);
    },
  );

  test('Download is committed only after a complete audio response', () async {
    final dir = Directory.systemTemp.createTempSync('audio-download-');
    final dio = Dio()..httpClientAdapter = _Adapter();
    final client = NetworkClient(customDio: dio);
    try {
      final destination = '${dir.path}/verse.mp3';
      final file = await client.downloadFile(
        url: 'https://example.test/verse',
        destinationPath: destination,
      );
      expect(file.readAsBytesSync(), [73, 68, 51, 1]);
      expect(dir.listSync().length, 1);
    } finally {
      dio.close();
      dir.deleteSync(recursive: true);
    }
  });

  test('HTTP and HTML responses cannot enter the audio cache', () async {
    final dir = Directory.systemTemp.createTempSync('audio-invalid-');
    final dio = Dio()
      ..httpClientAdapter = (_Adapter()..contentType = 'text/html');
    final client = NetworkClient(customDio: dio);
    try {
      for (final scheme in ['http', 'https']) {
        await expectLater(
          client.downloadFile(
            url: '$scheme://example.test/verse',
            destinationPath: '${dir.path}/verse.mp3',
          ),
          throwsA(anything),
        );
        expect(dir.listSync(), isEmpty);
      }
    } finally {
      dio.close();
      dir.deleteSync(recursive: true);
    }
  });

  test('Retry preserves request options and never retries POST', () async {
    final adapter = _Adapter()..failures = 2;
    final dio = Dio()..httpClientAdapter = adapter;
    dio.interceptors.add(RetryInterceptor(dio: dio, baseDelay: Duration.zero));
    try {
      final response = await dio.get<List<int>>(
        'https://example.test',
        options: Options(responseType: ResponseType.bytes),
      );
      expect(response.data, [73, 68, 51, 1]);
      expect(adapter.calls, 3);
      adapter.calls = 0;
      await expectLater(
        dio.post<dynamic>('https://example.test'),
        throwsA(isA<DioException>()),
      );
      expect(adapter.calls, 1);
    } finally {
      dio.close();
    }
  });
}
