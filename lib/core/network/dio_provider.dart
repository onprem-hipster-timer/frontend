// Dio HTTP 클라이언트 프로바이더 with AuthInterceptor, TimezoneInterceptor, ServerClockInterceptor
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:momeet/core/auth/oauth/oauth_session.dart';
import 'package:momeet/core/config/app_config.dart';
import 'package:momeet/core/network/explicit_null_interceptor.dart';
import 'package:momeet/core/network/server_clock.dart';
import 'package:momeet/core/network/timezone_interceptor.dart';
import 'package:momeet/core/providers/auth_provider.dart';
import 'package:momeet/core/providers/my_profile_provider.dart';

/// 요청에 액세스 토큰을 붙이고, 401이면 토큰을 한 번 갱신해 재시도하는 Interceptor
///
/// - 토큰은 요청 직전에 만료가 가까우면 갱신한다 (AuthNotifier.freshAccessToken).
/// - 401은 서명 키 교체 등으로 토큰이 거부된 경우라 한 번만 갱신해 재시도한다.
///   갱신이 거절돼 세션이 끝났으면 AuthNotifier가 미인증으로 바꾸고 요청은 401로 끝난다.
///   인증 서버에 닿지 않으면 세션은 두고 요청은 401로 끝난다.
/// - 동시 갱신은 AuthNotifier가 한 번으로 합치므로 대기열(Queued) 방식을 쓰지 않는다.
///   대기열 방식에서 onError 안의 재시도가 다시 실패하면 onError끼리 기다리며 멈춘다.
/// - 회원 요청이 프로필 상태 때문에 거절([_profileStateStatuses])되면 프로필을 다시 받아
///   라우터가 그 상태의 화면(약관 동의, 탈퇴 대기)으로 보내게 한다.
/// - 게스트 요청이 거절(403·428)되면 AuthNotifier.guestRefused가 게스트 상태에 그 까닭을 적는다(403은 세션을
///   한 번 확인한다). 모임 화면은 그 상태를 보고 약관 동의·게스트를 받지 않음·지워진 게스트를 보인다.
class AuthInterceptor extends Interceptor {
  final Ref ref;

  /// 재시도에 쓰는 Dio (이 Interceptor가 붙은 인스턴스)
  final Dio dio;

  AuthInterceptor(this.ref, this.dio);

  static const _retriedKey = 'authRetried';

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final String? token;
    try {
      token = await ref.read(authProvider.notifier).freshAccessToken();
    } catch (e) {
      // 토큰을 갱신하지 못하면(인증 서버에 닿지 않음 등) 요청을 보내지 않는다. 세션은 남아 다시 시도할 수 있다
      return handler.reject(
        DioException(
          requestOptions: options,
          error: e,
          type: switch (e) {
            DioException(:final type) => type,
            OAuthRefreshUnavailable() => DioExceptionType.connectionError,
            _ => DioExceptionType.unknown,
          },
        ),
      );
    }

    // 요청이 직접 담은 JWT(아직 인증 상태가 되기 전의 세션)는 그대로 둔다
    if (token != null && options.headers['Authorization'] == null) {
      options.headers['Authorization'] = 'Bearer $token';
    }

    if (AppConfig.enableDebugLogging) {
      debugPrint('🚀 [HTTP] ${options.method} ${options.path}');
      if (token != null) {
        debugPrint('   ✓ Authorization Header Added');
      }
    }

    return handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    if (AppConfig.enableDebugLogging) {
      debugPrint(
        '✅ [HTTP] ${response.statusCode} ${response.requestOptions.path}',
      );
    }
    return handler.next(response);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    if (AppConfig.enableDebugLogging) {
      debugPrint('❌ [HTTP] Error: ${err.message}');
      debugPrint('   Status: ${err.response?.statusCode}');
    }

    final status = err.response?.statusCode;
    if ((status == 403 || status == 428) &&
        ref.read(authProvider) is AuthGuest) {
      try {
        await ref.read(authProvider.notifier).guestRefused(status!);
      } catch (_) {
        // 세션을 확인하지 못하면 거절을 그대로 넘긴다
      }
      return handler.next(err);
    }

    if (_isProfileStateError(err.response) &&
        ref.read(authProvider) is AuthAuthenticated) {
      unawaited(ref.read(myProfileProvider.notifier).reload());
      return handler.next(err);
    }

    final options = err.requestOptions;
    if (err.response?.statusCode != 401 || options.extra[_retriedKey] == true) {
      return handler.next(err);
    }

    try {
      final auth = ref.read(authProvider.notifier);
      // 이 요청을 보낸 뒤 다른 요청이 이미 갱신했으면 다시 갱신하지 않고 그 토큰으로 다시 보낸다
      final current = await auth.freshAccessToken();
      final token =
          current != null &&
              'Bearer $current' != options.headers['Authorization']
          ? current
          : await auth.refreshAccessToken();
      if (token == null) return handler.next(err); // 세션이 끝나 미인증이 됐다
      options.extra[_retriedKey] = true;
      options.headers['Authorization'] = 'Bearer $token';
      return handler.resolve(await dio.fetch<dynamic>(options));
    } on DioException catch (e) {
      return handler.next(e);
    } catch (_) {
      return handler.next(err);
    }
  }
}

/// 프로필을 다시 받으면 풀리는 거절 상태 코드 (428: 약관 동의 필요, 423: 탈퇴 대기)
const _profileStateStatuses = {428, 423};

bool _isProfileStateError(Response<dynamic>? response) =>
    _profileStateStatuses.contains(response?.statusCode);

/// Dio 클라이언트 프로바이더
///
/// 사용 예:
/// ```dart
/// final dio = ref.watch(dioClientProvider);
/// ```
final dioClientProvider = Provider<Dio>((ref) {
  final dio = Dio(
    BaseOptions(
      baseUrl: AppConfig.apiBaseUrl,
      connectTimeout: AppConfig.connectTimeout,
      receiveTimeout: AppConfig.receiveTimeout,
      contentType: 'application/json',
      headers: {'Accept': 'application/json'},
      // AuthInterceptor 추가 (JWT 토큰 자동 추가)
    ),
  );

  dio.interceptors.add(AuthInterceptor(ref, dio));
  dio.interceptors.add(TimezoneInterceptor());
  dio.interceptors.add(ExplicitNullInterceptor());
  dio.interceptors.add(ServerClockInterceptor(ref.watch(serverClockProvider)));

  return dio;
});
