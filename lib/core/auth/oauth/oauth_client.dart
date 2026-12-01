// 인증 서버(Hydra)의 OAuth 2.0 엔드포인트 클라이언트 (인가 코드 Flow + PKCE, 공개 클라이언트)
//
// 계약은 auth/docs/integrate/client.md를 따른다.

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:momeet/core/auth/oauth/oauth_tokens.dart';
import 'package:momeet/core/config/app_config.dart';
import 'package:momeet/core/providers/browser_provider.dart';

/// [authUrl] 아래로 form 본문을 보내는 Dio.
///
/// AuthInterceptor는 붙이지 않는다. 토큰 요청에는 토큰을 담지 않고, 이 요청의 실패로 토큰을 갱신하지 않는다.
Dio createOAuthDio(String authUrl) => Dio(
  BaseOptions(
    baseUrl: authUrl,
    connectTimeout: AppConfig.connectTimeout,
    receiveTimeout: AppConfig.receiveTimeout,
    contentType: Headers.formUrlEncodedContentType,
    headers: {'Accept': 'application/json'},
    // 실패는 본문의 error 코드로 나누므로 상태 코드로 예외를 만들지 않는다
    validateStatus: (_) => true,
  ),
);

final oauthClientProvider = Provider<OAuthClient>(
  (ref) => OAuthClient(
    createOAuthDio(AppConfig.authUrl),
    clientId: AppConfig.oauthClientId,
    audience: AppConfig.oauthAudience,
  ),
);

/// 로그인을 마친 브라우저가 돌아올 redirect_uri. 인증 서버에 등록한 주소와 같아야 한다.
///
/// 웹은 앱 origin의 `/oauth/callback`이다. redirect_uri에는 `#` 조각을 둘 수 없어 해시 라우트가 아닌 경로를 쓴다.
/// 네이티브 앱은 앱 전용 scheme 주소로 덮어쓴다.
final oauthRedirectUriProvider = Provider<Uri>(
  (ref) =>
      Uri.parse(ref.watch(appOriginProvider)).replace(path: '/oauth/callback'),
);

/// 토큰 요청(코드 교환·갱신)의 결과
sealed class OAuthTokenResult {
  const OAuthTokenResult();
}

/// 새 토큰 한 벌을 받았다
final class OAuthTokensIssued extends OAuthTokenResult {
  const OAuthTokensIssued(this.tokens);

  final OAuthTokens tokens;
}

/// 인증 서버가 거절했다. 갱신이면 보관한 토큰을 지우고, 코드 교환이면 로그인을 처음부터 다시 한다
final class OAuthTokensRejected extends OAuthTokenResult {
  const OAuthTokensRejected(this.reason);

  final OAuthRejection reason;
}

enum OAuthRejection {
  /// 400 `invalid_grant`. 토큰(또는 코드)이 만료되었거나 이미 쓰였다
  invalidGrant,

  /// `access_denied`. 계정이 삭제되었거나 비활성화되었다
  accessDenied,
}

/// 일시적 실패. 보관한 리프레시 토큰을 그대로 두고 나중에 다시 시도한다.
///
/// 5xx, 시간 초과, 네트워크 오류, 그리고 거절 코드가 아닌 그 밖의 응답(다른 4xx, 읽을 수 없는 본문)이 여기에 든다.
/// 서버가 invalid_grant나 access_denied라고 답한 경우에만 토큰을 지운다.
final class OAuthTemporaryFailure extends OAuthTokenResult {
  const OAuthTemporaryFailure();
}

class OAuthClient {
  OAuthClient(this._dio, {required this.clientId, required this.audience});

  final Dio _dio;
  final String clientId;

  /// 액세스 토큰의 aud. 빠지면 aud가 비어 backend가 토큰을 거부한다
  final String audience;

  /// 브라우저로 열 인가 요청 주소.
  ///
  /// [extraParameters]는 로그인 화면이 읽을 값(예: `guest_meeting`)이다. 계약의 매개변수와 이름이 같으면 계약의 값을 쓴다.
  Uri authorizationUri({
    required Uri redirectUri,
    required String state,
    required String codeChallenge,
    Map<String, String> extraParameters = const {},
  }) => Uri.parse('${_dio.options.baseUrl}/oauth2/auth').replace(
    queryParameters: {
      ...extraParameters,
      'client_id': clientId,
      'response_type': 'code',
      'redirect_uri': redirectUri.toString(),
      'scope': 'openid offline_access',
      'audience': audience,
      'state': state,
      'code_challenge': codeChallenge,
      'code_challenge_method': 'S256',
    },
  );

  /// 콜백으로 받은 [code]를 토큰으로 바꾼다
  Future<OAuthTokenResult> exchangeCode({
    required String code,
    required String codeVerifier,
    required Uri redirectUri,
  }) => _token({
    'grant_type': 'authorization_code',
    'client_id': clientId,
    'redirect_uri': redirectUri.toString(),
    'code': code,
    'code_verifier': codeVerifier,
  });

  /// [refreshToken]으로 새 토큰 한 벌을 받는다.
  ///
  /// 리프레시 토큰은 한 번만 쓸 수 있고, 같은 토큰으로 동시에 두 번 요청하면 그 토큰에서 이어진 토큰이 모두 무효가 된다.
  /// 부르는 쪽이 갱신을 한 번에 하나만 보낸다.
  Future<OAuthTokenResult> refresh(String refreshToken) => _token({
    'grant_type': 'refresh_token',
    'client_id': clientId,
    'refresh_token': refreshToken,
  });

  /// [refreshToken]을 폐기한다. 실패해도 예외를 던지지 않는다(로그아웃은 보관한 토큰을 지우는 것으로 끝난다)
  Future<void> revoke(String refreshToken) async {
    try {
      await _dio.post<Object?>(
        '/oauth2/revoke',
        data: {'client_id': clientId, 'token': refreshToken},
      );
    } on DioException catch (_) {}
  }

  Future<OAuthTokenResult> _token(Map<String, String> form) async {
    final Response<Object?> response;
    try {
      response = await _dio.post<Object?>('/oauth2/token', data: form);
    } on DioException catch (_) {
      return const OAuthTemporaryFailure();
    }
    final status = response.statusCode ?? 0;
    final body = response.data;
    if (status == 200) {
      final tokens = OAuthTokens.fromJson(body);
      return tokens == null
          ? const OAuthTemporaryFailure()
          : OAuthTokensIssued(tokens);
    }
    if (status >= 400 && status < 500 && body is Map) {
      switch (body['error']) {
        case 'invalid_grant':
          return const OAuthTokensRejected(OAuthRejection.invalidGrant);
        case 'access_denied':
          return const OAuthTokensRejected(OAuthRejection.accessDenied);
      }
    }
    return const OAuthTemporaryFailure();
  }
}
