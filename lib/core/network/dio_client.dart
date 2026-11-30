import 'dart:async';
import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../errors/failures.dart';

class RetryInterceptor extends Interceptor {
  final Dio dio;
  final int maxRetries;
  final Duration baseDelay;

  RetryInterceptor({
    required this.dio,
    this.maxRetries = 3,
    this.baseDelay = const Duration(seconds: 1),
  });

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final extra = err.requestOptions.extra;
    final retryCount = (extra['retry_count'] as int?) ?? 0;

    final method = err.requestOptions.method.toUpperCase();
    final shouldRetry =
        (method == 'GET' || method == 'HEAD') &&
        !CancelToken.isCancel(err) &&
        _shouldRetry(err) &&
        retryCount < maxRetries;

    if (shouldRetry) {
      final nextRetry = retryCount + 1;
      // Exponential backoff: 1s, 2s, 4s...
      final delay = baseDelay * (1 << (nextRetry - 1));
      await Future.delayed(delay);

      final retryOptions = err.requestOptions.copyWith(
        extra: {...err.requestOptions.extra, 'retry_count': nextRetry},
      );

      try {
        final response = await dio.fetch<dynamic>(retryOptions);
        return handler.resolve(response);
      } on DioException catch (e) {
        return super.onError(e, handler);
      } catch (e) {
        return super.onError(err, handler);
      }
    }

    return super.onError(err, handler);
  }

  bool _shouldRetry(DioException err) {
    return err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.sendTimeout ||
        err.type == DioExceptionType.receiveTimeout ||
        err.type == DioExceptionType.connectionError ||
        (err.response != null &&
            err.response!.statusCode != null &&
            err.response!.statusCode! >= 500);
  }
}

class NetworkClient {
  late final Dio dio;
  final Map<String, Future<File>> _downloads = {};

  NetworkClient({Dio? customDio}) {
    dio =
        customDio ??
        Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 15),
            receiveTimeout: const Duration(seconds: 30),
            sendTimeout: const Duration(seconds: 15),
            headers: {
              'User-Agent':
                  'QuranMemorizationEngine/1.0.0 (Flutter; Clean-Architecture)',
              'Accept': '*/*',
            },
          ),
        );

    dio.interceptors.add(
      RetryInterceptor(
        dio: dio,
        maxRetries: 3,
        baseDelay: const Duration(seconds: 1),
      ),
    );

    if (kDebugMode) {
      dio.interceptors.add(
        LogInterceptor(
          requestBody: false,
          responseBody: false,
          requestHeader: false,
          responseHeader: false,
          error: true,
        ),
      );
    }
  }

  /// Downloads a remote file to [destinationPath] with progress tracking and length validation
  Future<File> downloadFile({
    required String url,
    required String destinationPath,
    void Function(int received, int total)? onProgress,
    CancelToken? cancelToken,
  }) {
    return _downloads.putIfAbsent(
      destinationPath,
      () =>
          _downloadFile(
            url: url,
            destinationPath: destinationPath,
            onProgress: onProgress,
            cancelToken: cancelToken,
          ).whenComplete(() {
            _downloads.remove(destinationPath);
          }),
    );
  }

  Future<File> _downloadFile({
    required String url,
    required String destinationPath,
    void Function(int received, int total)? onProgress,
    CancelToken? cancelToken,
  }) async {
    final temporary = File(
      '$destinationPath.${DateTime.now().microsecondsSinceEpoch}.part',
    );
    try {
      if (Uri.tryParse(url)?.scheme != 'https') {
        throw const NetworkFailure('Audio downloads require HTTPS');
      }
      final file = File(destinationPath);
      // Ensure target directory exists
      if (!file.parent.existsSync()) {
        file.parent.createSync(recursive: true);
      }

      final response = await dio.download(
        url,
        temporary.path,
        onReceiveProgress: onProgress,
        cancelToken: cancelToken,
      );

      if (response.statusCode != 200) {
        throw NetworkFailure(
          'Download failed with status code: ${response.statusCode}',
        );
      }

      // Validate file exists and is not zero bytes
      final contentType = response.headers.value('content-type') ?? '';
      if (contentType.contains('text/') || contentType.contains('json')) {
        throw const ChecksumFailure(
          'Audio endpoint returned a non-audio response',
        );
      }
      if (!temporary.existsSync() || temporary.lengthSync() == 0) {
        throw const ChecksumFailure('Downloaded file is empty or corrupted');
      }
      final expected = int.tryParse(
        response.headers.value('content-length') ?? '',
      );
      if (expected != null && temporary.lengthSync() != expected) {
        throw const ChecksumFailure('Downloaded audio is incomplete');
      }
      await temporary.rename(destinationPath);
      return file;
    } on DioException catch (e) {
      throw NetworkFailure(e.message ?? 'Network failure during download', e);
    } catch (e) {
      if (e is Failure) rethrow;
      throw NetworkFailure('Unexpected download error', e);
    } finally {
      if (await temporary.exists()) await temporary.delete();
    }
  }
}
