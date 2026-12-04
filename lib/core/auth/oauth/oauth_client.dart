// 인증 서버(Hydra)의 OAuth 2.0 엔드포인트 클라이언트 (인가 코드 Flow + PKCE, 공개 클라이언트)
//
// 인가 요청 주소, 코드 교환, 갱신과 토큰 응답·오류 해석은 oauth2 패키지가 한다. 폐기(RFC 7009)는 패키지에 없어 직접 보낸다.
// 로그아웃할 때 이 브라우저의 인증 서버 세션(Kratos)도 끝내고, 인증 서버(Hydra)가 기억한 로그인을 지우는 로그아웃 주소를 만든다(웹).
// 계약은 auth/docs/integrate/client.md를 따른다.

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:momeet/core/auth/oauth/browser_session_client_stub.dart'
    if (dart.library.js_interop) 'package:momeet/core/auth/oauth/browser_session_client_web.dart';
import 'package:momeet/core/config/app_config.dart';
import 'package:momeet/core/providers/browser_provider.dart';
import 'package:oauth2/oauth2.dart' as oauth2;

final oauthClientProvider = Provider<OAuthClient>(
  (ref) => OAuthClient(
    http.Client(),
    authUrl: AppConfig.authUrl,
    clientId: AppConfig.oauthClientId,
    audience: AppConfig.oauthAudience,
    browserClient: browserSessionClient(),
  ),
);

/// 웹 redirect_uri의 경로. redirect_uri에는 `#` 조각을 둘 수 없어 해시 라우트가 아닌 경로를 쓴다
const oauthCallbackPath = '/oauth/callback';

/// 로그인을 마친 브라우저가 돌아올 redirect_uri. 로그아웃을 마친 브라우저도 이 주소(post_logout_redirect_uri)로 돌아온다.
/// 인증 서버에 두 가지로 등록한 주소와 같아야 한다.
///
/// 웹은 앱 origin의 [oauthCallbackPath]다. 웹이 아니면 아직 로그인을 시작하지 않으므로 경로만 둔다.
final oauthRedirectUriProvider = Provider<Uri>(
  (ref) => ref.watch(isWebProvider)
      ? Uri.parse(ref.watch(appOriginProvider)).replace(path: oauthCallbackPath)
      : Uri(path: oauthCallbackPath),
);

/// 세션으로 쓸 수 있는 토큰인지. 액세스 토큰과, 갱신할 리프레시 토큰·토큰 엔드포인트가 있어야 한다
bool isUsableCredentials(oauth2.Credentials credentials) =>
    credentials.accessToken.isNotEmpty &&
    (credentials.refreshToken?.isNotEmpty ?? false) &&
    credentials.tokenEndpoint != null;

/// 토큰 요청(코드 교환·갱신)의 결과
sealed class OAuthTokenResult {
  const OAuthTokenResult();
}

/// 새 토큰 한 벌을 받았다. [credentials]는 [isUsableCredentials]를 만족한다
final class OAuthTokensIssued extends OAuthTokenResult {
  const OAuthTokensIssued(this.credentials);

  final oauth2.Credentials credentials;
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
/// 5xx, 시간 초과, 네트워크 오류, 그리고 거절 코드가 아닌 그 밖의 응답(다른 오류 코드, 읽을 수 없는 본문)이 여기에 든다.
/// 서버가 invalid_grant나 access_denied라고 답한 경우에만 토큰을 지운다.
final class OAuthTemporaryFailure extends OAuthTokenResult {
  const OAuthTemporaryFailure();
}

class OAuthClient {
  OAuthClient(
    http.Client client, {
    required String authUrl,
    required this.clientId,
    required this.audience,
    http.Client? browserClient,
  }) : _http = _ForbiddenAsOAuthError(client),
       _browser = browserClient,
       _authorizationEndpoint = Uri.parse('$authUrl/oauth2/auth'),
       _tokenEndpoint = Uri.parse('$authUrl/oauth2/token'),
       _revocationEndpoint = Uri.parse('$authUrl/oauth2/revoke'),
       _logoutEndpoint = Uri.parse('$authUrl/oauth2/sessions/logout'),
       _browserLogoutEndpoint = Uri.parse(
         '$authUrl/identity/self-service/logout/browser',
       );

  static const _scopes = ['openid', 'offline_access'];

  final http.Client _http;
  final Uri _authorizationEndpoint;
  final Uri _tokenEndpoint;
  final Uri _revocationEndpoint;
  final Uri _logoutEndpoint;
  final Uri _browserLogoutEndpoint;

  /// 이 브라우저의 쿠키를 함께 보내는 클라이언트. 웹이 아니면 null
  final http.Client? _browser;
  final String clientId;

  /// 액세스 토큰의 aud. 빠지면 aud가 비어 backend가 토큰을 거부한다
  final String audience;

  /// [codeVerifier]로 만든 grant. verifier는 페이지를 떠났다 돌아와도 같은 값을 써야 하므로 부르는 쪽이 만들어 보관한다
  oauth2.AuthorizationCodeGrant _grant(String codeVerifier) =>
      oauth2.AuthorizationCodeGrant(
        clientId,
        _authorizationEndpoint,
        _tokenEndpoint,
        httpClient: _http,
        codeVerifier: codeVerifier,
      );

  /// 브라우저로 열 인가 요청 주소.
  ///
  /// [extraParameters]는 로그인 화면이 읽을 값(예: `guest_meeting`)이다. 계약의 매개변수(`prompt=login` 포함)와 이름이
  /// 같으면 계약의 값을 쓴다.
  Uri authorizationUri({
    required Uri redirectUri,
    required String state,
    required String codeVerifier,
    Map<String, String> extraParameters = const {},
  }) {
    final uri = _grant(
      codeVerifier,
    ).getAuthorizationUrl(redirectUri, scopes: _scopes, state: state);
    return uri.replace(
      queryParameters: {
        ...extraParameters,
        'audience': audience,
        // 인증 서버가 기억한 로그인 대신 로그인 화면에서 계정을 정한다
        'prompt': 'login',
        ...uri.queryParameters,
      },
    );
  }

  /// 브라우저로 열 로그아웃 주소. 인증 서버는 이 브라우저에서 기억한 로그인을 지우고 [postLogoutRedirectUri]에 [state]를 붙여
  /// 돌려보낸다. [idToken]은 그 로그인에서 받은 ID 토큰이다(만료돼도 된다)
  Uri logoutUri({
    required String idToken,
    required Uri postLogoutRedirectUri,
    required String state,
  }) => _logoutEndpoint.replace(
    queryParameters: {
      'id_token_hint': idToken,
      'post_logout_redirect_uri': postLogoutRedirectUri.toString(),
      'state': state,
    },
  );

  /// 콜백으로 받은 [code]를 토큰으로 바꾼다. state는 부르는 쪽이 이미 맞춰 본 값이다
  Future<OAuthTokenResult> exchangeCode({
    required String code,
    required String codeVerifier,
    required Uri redirectUri,
  }) {
    final grant = _grant(codeVerifier);
    // 패키지는 주소를 만든 grant만 code를 받는다. 페이지가 새로 열려 grant를 다시 만들었으므로 주소를 한 번 만들어 둔다
    grant.getAuthorizationUrl(redirectUri, scopes: _scopes);
    return _token(
      () async => (await grant.handleAuthorizationCode(code)).credentials,
    );
  }

  /// [credentials]의 리프레시 토큰으로 새 토큰 한 벌을 받는다.
  ///
  /// 리프레시 토큰은 한 번만 쓸 수 있고, 같은 토큰으로 동시에 두 번 요청하면 그 토큰에서 이어진 토큰이 모두 무효가 된다.
  /// 부르는 쪽이 갱신을 한 번에 하나만 보낸다.
  Future<OAuthTokenResult> refresh(oauth2.Credentials credentials) => _token(
    () => credentials.refresh(identifier: clientId, httpClient: _http),
  );

  /// [refreshToken]을 폐기한다. 실패해도 예외를 던지지 않는다(로그아웃은 보관한 토큰을 지우는 것으로 끝난다)
  Future<void> revoke(String refreshToken) async {
    try {
      await _http
          .post(
            _revocationEndpoint,
            body: {'client_id': clientId, 'token': refreshToken},
          )
          .timeout(AppConfig.receiveTimeout);
    } on Exception catch (_) {}
  }

  /// 이 브라우저의 인증 서버 로그인 세션을 끝낸다. 웹이 아니면 하지 않는다.
  ///
  /// 끝낼 세션이 없거나(401) 실패해도 예외를 던지지 않는다.
  Future<void> endBrowserSession() async {
    final browser = _browser;
    if (browser == null) return;
    const headers = {'Accept': 'application/json'};
    try {
      final started = await browser
          .get(_browserLogoutEndpoint, headers: headers)
          .timeout(AppConfig.receiveTimeout);
      if (started.statusCode != 200) return;
      if (jsonDecode(started.body) case {'logout_url': final String url}) {
        await browser
            .get(Uri.parse(url), headers: headers)
            .timeout(AppConfig.receiveTimeout);
      }
    } on Exception catch (_) {}
  }

  Future<OAuthTokenResult> _token(
    Future<oauth2.Credentials> Function() request,
  ) async {
    try {
      // 응답이 오지 않아도 탭 사이 잠금을 오래 잡고 있지 않도록 시간을 둔다
      final credentials = await request().timeout(AppConfig.receiveTimeout);
      return isUsableCredentials(credentials)
          ? OAuthTokensIssued(credentials)
          : const OAuthTemporaryFailure();
    } on oauth2.AuthorizationException catch (e) {
      return switch (e.error) {
        'invalid_grant' => const OAuthTokensRejected(
          OAuthRejection.invalidGrant,
        ),
        'access_denied' => const OAuthTokensRejected(
          OAuthRejection.accessDenied,
        ),
        _ => const OAuthTemporaryFailure(),
      };
    } on Exception catch (_) {
      // 5xx·읽을 수 없는 본문(FormatException), 네트워크 오류(ClientException), 시간 초과
      return const OAuthTemporaryFailure();
    }
  }
}

/// 403 응답을 400으로 넘기는 클라이언트.
///
/// 인증 서버는 계정을 쓸 수 없으면 토큰 요청에 403 `access_denied`로 답하는데,
/// oauth2 패키지는 400·401 응답만 OAuth 오류 본문으로 읽는다. 403의 본문이 OAuth 오류가 아니면 그대로 일시적 실패가 된다.
class _ForbiddenAsOAuthError extends http.BaseClient {
  _ForbiddenAsOAuthError(this._inner);

  final http.Client _inner;

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    final response = await _inner.send(request);
    if (response.statusCode != 403) return response;
    return http.StreamedResponse(
      response.stream,
      400,
      contentLength: response.contentLength,
      request: response.request,
      headers: response.headers,
      reasonPhrase: response.reasonPhrase,
    );
  }

  @override
  void close() => _inner.close();
}
