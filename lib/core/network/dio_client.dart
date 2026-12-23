import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/api_endpoints.dart';
import '../location/user_location_service.dart';
import '../session/session_coordinator.dart';
import '../storage/secure_session_store.dart';
import 'failure.dart';

/// DioClient with:
/// 1. Global network loading state (`DioClient.isLoading`)
/// 2. Yellow ANSI color console logger for Request, Response, and Errors
class DioClient {
  late final Dio dio;
  static final Random _retryRandom = Random();

  /// Optional mock adapter for hermetic test execution (preventing live network calls)
  static HttpClientAdapter? mockAdapter;

  /// Global loading notifier for all active network requests
  static final ValueNotifier<bool> isLoading = ValueNotifier<bool>(false);
  static int _activeRequests = 0;

  static void _startLoading() {
    _activeRequests++;
    if (!isLoading.value) {
      isLoading.value = true;
    }
  }

  static void _stopLoading() {
    _activeRequests = (_activeRequests - 1).clamp(0, 9999);
    if (_activeRequests == 0 && isLoading.value) {
      isLoading.value = false;
    }
  }

  DioClient({Dio? customDio, String? baseUrl, bool enableDebugLogging = true}) {
    dio =
        customDio ??
        Dio(
          BaseOptions(
            baseUrl: baseUrl ?? ApiEndpoints.backendBaseUrl,
            connectTimeout: const Duration(
              milliseconds: ApiEndpoints.connectTimeout,
            ),
            receiveTimeout: const Duration(
              milliseconds: ApiEndpoints.receiveTimeout,
            ),
            headers: {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
          ),
        );

    if (mockAdapter != null) {
      dio.httpClientAdapter = mockAdapter!;
    }

    // Yellow Color Console Logging, Auth Interceptor & Loader Interceptor
    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          // Never attach the patient session or location to another origin.
          final trustedOrigin = _sameOrigin(
            options.uri,
            Uri.parse(dio.options.baseUrl),
          );
          // Auto-attach Bearer authorization header if not explicitly set
          if (trustedOrigin &&
              !options.headers.containsKey('Authorization') &&
              !options.headers.containsKey('authorization')) {
            try {
              final token = await SecureSessionStore().readToken();
              if (token != null && token.trim().isNotEmpty) {
                options.headers['Authorization'] = 'Bearer ${token.trim()}';
              }
            } catch (_) {}
          }

          // Attach user location headers (X-User-City, X-User-State) if resolved
          for (final entry
              in (trustedOrigin
                  ? UserLocationService.instance.headers.entries
                  : const <MapEntry<String, String>>[])) {
            options.headers.putIfAbsent(entry.key, () => entry.value);
          }

          if (options.extra['silent'] != true) {
            _startLoading();
          }
          if (enableDebugLogging) {
            _printYellow(
              '==================== [DIO REQUEST] ====================',
            );
            _printYellow(
              '🚀 METHOD: ${options.method} | URL: ${options.uri.replace(query: '')}',
            );
            if (options.headers.isNotEmpty) {
              final safeHeaders = Map<String, dynamic>.from(options.headers)
                ..removeWhere(
                  (key, _) =>
                      !['accept', 'content-type'].contains(key.toLowerCase()),
                );
              _printYellow('📋 HEADERS: $safeHeaders');
            }
            if (options.data != null) {
              _printYellow(
                '📦 PAYLOAD: ${_sensitiveFlow(options) ? '[redacted]' : _sanitizePayload(options.data)}',
              );
            }
            _printYellow(
              '=======================================================',
            );
          }
          return handler.next(options);
        },
        onResponse: (response, handler) {
          if (response.requestOptions.extra['silent'] != true) {
            _stopLoading();
          }
          if (enableDebugLogging) {
            _printYellow(
              '==================== [DIO RESPONSE] ===================',
            );
            _printYellow(
              '✅ STATUS: ${response.statusCode} | URL: ${response.requestOptions.uri.replace(query: '')}',
            );
            _printYellow(
              '📄 DATA: ${_sensitiveFlow(response.requestOptions) ? '[redacted]' : _sanitizePayload(response.data)}',
            );
            _printYellow(
              '=======================================================',
            );
          }
          return handler.next(response);
        },
        onError: (DioException err, handler) async {
          if (err.requestOptions.extra['silent'] != true) {
            _stopLoading();
          }

          final requestOptions = err.requestOptions;
          final retryCount = (requestOptions.extra['_retryCount'] as int?) ?? 0;
          final isIdempotentGet = requestOptions.method.toUpperCase() == 'GET';
          final retryDisabled = requestOptions.extra['disableRetry'] == true;
          final errStatus = err.response?.statusCode;
          final isTransientError =
              err.type == DioExceptionType.connectionTimeout ||
              err.type == DioExceptionType.receiveTimeout ||
              err.type == DioExceptionType.connectionError ||
              errStatus == 502 ||
              errStatus == 503 ||
              errStatus == 504 ||
              errStatus == 429;

          if (isIdempotentGet &&
              !retryDisabled &&
              retryCount < 1 &&
              isTransientError) {
            final retryHeaders = err.response?.headers['retry-after'];
            if ((retryHeaders?.length ?? 0) > 1) return handler.next(err);
            requestOptions.extra['_retryCount'] = retryCount + 1;
            final retryAfter = parseRetryAfterSeconds(retryHeaders);
            // Long server backoffs should be surfaced to the caller instead of
            // holding a loading screen open.
            if (retryAfter != null && (retryAfter < 0 || retryAfter > 2)) {
              return handler.next(err);
            }
            if (errStatus == 429 && retryAfter == null) {
              return handler.next(err);
            }
            final delayMs = retryAfter != null
                ? retryAfter * 1000
                : 250 + _retryRandom.nextInt(251);
            await Future<void>.delayed(Duration(milliseconds: delayMs));
            final cancelled = requestOptions.cancelToken?.cancelError;
            if (cancelled != null) return handler.next(cancelled);
            try {
              final retriedResponse = await dio.fetch<dynamic>(requestOptions);
              return handler.resolve(retriedResponse);
            } on DioException catch (retryErr) {
              return handler.next(retryErr);
            } catch (_) {}
          }

          final statusCode = err.response?.statusCode;
          final dynamic errorData = err.response?.data;
          final errorCode = errorData is Map
              ? errorData['code']?.toString()
              : null;
          final errorMsg = errorData is Map
              ? errorData['message']?.toString()
              : null;

          if (statusCode == 401 &&
              (errorCode == 'ACCOUNT_DELETED' ||
                  (errorMsg != null &&
                      errorMsg.toLowerCase().contains(
                        'deleted by clinic administration',
                      )))) {
            SessionCoordinator.instance.handleAccountDeleted(message: errorMsg);
          } else if (statusCode == 403 &&
              (errorCode == 'ACCOUNT_BLOCKED' ||
                  (errorMsg != null &&
                      errorMsg.toLowerCase().contains(
                        'suspended by clinic administration',
                      )))) {
            final details = errorData is Map && errorData['details'] is Map
                ? errorData['details'] as Map
                : null;
            final supportPhone = details?['support_phone']?.toString();
            final supportEmail = details?['support_email']?.toString();
            SessionCoordinator.instance.showAccountBlockedDialog(
              message: errorMsg,
              supportPhone: supportPhone,
              supportEmail: supportEmail,
            );
          }

          if (enableDebugLogging) {
            _printYellow(
              '==================== [DIO ERROR] ======================',
            );
            _printYellow(
              '⚠️ STATUS: ${err.response?.statusCode ?? 'NETWORK/TIMEOUT'} | URL: ${err.requestOptions.uri.replace(query: '')}',
            );
            _printYellow(
              '❌ MESSAGE: ${_sensitiveFlow(err.requestOptions) ? '[redacted]' : err.message}',
            );
            final requestId = err.response?.headers.value('x-request-id');
            if (requestId != null && requestId.isNotEmpty) {
              _printYellow('🧾 REQUEST ID: $requestId');
            }
            if (err.response?.data != null) {
              _printYellow(
                '📄 ERROR DATA: ${_sensitiveFlow(err.requestOptions) ? '[redacted]' : _sanitizePayload(err.response?.data)}',
              );
            }
            _printYellow(
              '=======================================================',
            );
          }
          return handler.next(err);
        },
      ),
    );
  }

  static bool _sameOrigin(Uri target, Uri base) =>
      ['http', 'https'].contains(base.scheme) &&
      target.scheme == base.scheme &&
      target.host == base.host &&
      target.port == base.port;

  static bool _sensitiveFlow(RequestOptions options) {
    return RegExp(
      r'/(payment|payments|checkout|commerce|wallet|appointments)(/|$)',
      caseSensitive: false,
    ).hasMatch(options.uri.path);
  }

  static dynamic _sanitizePayload(dynamic data) {
    if (data is Map) {
      return data.map<dynamic, dynamic>((key, value) {
        final keyLower = key.toString().toLowerCase().replaceAll(
          RegExp(r'[^a-z0-9]'),
          '',
        );
        const sensitiveKeys = {
          'password',
          'newpassword',
          'refreshtoken',
          'token',
          'accesstoken',
          'idtoken',
          'providertoken',
          'providerid',
          'authorization',
          'otp',
          'phone',
          'mobile',
          'email',
          'name',
          'sessionid',
          'deviceid',
        };
        final isSensitive =
            sensitiveKeys.contains(keyLower) ||
            keyLower.contains('token') ||
            keyLower.contains('password') ||
            keyLower.contains('secret') ||
            keyLower.contains('authorization') ||
            keyLower.contains('session') ||
            keyLower.contains('signature') ||
            keyLower.contains('card') ||
            keyLower.contains('address') ||
            keyLower.contains('upi');
        return MapEntry(key, isSensitive ? '***' : _sanitizePayload(value));
      });
    }
    if (data is List) return data.map(_sanitizePayload).toList(growable: false);
    return data;
  }

  /// Prints to debug console in Bright Yellow ANSI color (\x1B[33m...\x1B[0m)
  static void _printYellow(String message) {
    if (kDebugMode) {
      debugPrint('\x1B[33m$message\x1B[0m');
    }
  }

  static Failure handleError(dynamic error) {
    if (error is DioException) {
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
          return const NetworkFailure(message: 'Connection timed out');
        case DioExceptionType.badResponse:
          final statusCode = error.response?.statusCode;
          final data = error.response?.data;
          final msg = (data is Map && data['message'] != null)
              ? data['message'].toString()
              : 'Server responded with status $statusCode';
          return ServerFailure(message: msg, statusCode: statusCode);
        case DioExceptionType.cancel:
          return const Failure(message: 'Request was cancelled');
        case DioExceptionType.connectionError:
          return const NetworkFailure(message: 'No internet connection');
        default:
          return Failure(message: error.message ?? 'Unexpected error occurred');
      }
    }
    return Failure(message: error.toString());
  }
}

/// Optional reusable Widget that automatically displays a loading indicator overlay
/// when any Dio network request is in progress.
class GlobalDioLoadingOverlay extends StatelessWidget {
  final Widget child;

  const GlobalDioLoadingOverlay({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        child,
        ValueListenableBuilder<bool>(
          valueListenable: DioClient.isLoading,
          builder: (context, loading, _) {
            if (!loading) return const SizedBox.shrink();
            return Container(
              color: Colors.black26,
              child: const Center(
                child: Card(
                  elevation: 6,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.all(Radius.circular(16)),
                  ),
                  child: Padding(
                    padding: EdgeInsets.all(20.0),
                    child: CircularProgressIndicator(),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

// Duplicate values are ambiguous and must not interrupt error handling.
int? parseRetryAfterSeconds(List<String>? values) {
  if (values == null || values.length != 1) return null;
  return int.tryParse(values.single.trim());
}
