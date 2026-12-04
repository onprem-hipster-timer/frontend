// 로그인 세션 테스트 도구. 보안 저장소는 mock 값으로, 인증 서버는 http MockClient로 흉내 낸다.

import 'dart:async';
import 'dart:convert';

import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:momeet/core/auth/auth_user.dart';
import 'package:momeet/core/auth/guest_user.dart';
import 'package:momeet/core/auth/oauth/cross_tab_lock.dart';
import 'package:momeet/core/auth/oauth/oauth_client.dart';
import 'package:momeet/core/auth/oauth/oauth_token_store.dart';
import 'package:momeet/core/auth/oauth/pending_authorization.dart';
import 'package:momeet/core/providers/browser_provider.dart';
import 'package:momeet/core/providers/shared_preferences_provider.dart';
import 'package:oauth2/oauth2.dart' as oauth2;
import 'package:shared_preferences/shared_preferences.dart';

/// 테스트용 회원
const testUser = AuthUser(
  id: 'test-uid',
  email: 'user@example.com',
  emailVerified: true,
);

/// 테스트용 게스트
const testGuest = GuestUser(id: 'guest-uid', name: '민수');

/// 테스트 인증 서버 주소
const testAuthUrl = 'https://auth.example.com';

final _tokenEndpoint = Uri.parse('$testAuthUrl/oauth2/token');

var _testJwtSeq = 0;

/// 테스트 액세스 토큰. 앱은 서명을 검증하지 않으므로 테스트 키로 서명한다.
/// 매번 jti가 달라서 같은 시각에 만들어도 서로 다른 토큰이 된다. 기본은 [testUser]의 것이다.
String testJwt({
  Duration expiresIn = const Duration(minutes: 10),
  String sub = 'test-uid',
  String schemaId = 'default',
  String? email = 'user@example.com',
  bool emailVerified = true,
  String? name,
}) => JWT({
  'sub': sub,
  'schema_id': schemaId,
  'email': ?email,
  'email_verified': emailVerified,
  'name': ?name,
  'jti': '${++_testJwtSeq}',
}).sign(SecretKey('test-only'), expiresIn: expiresIn);

/// [guest]의 액세스 토큰
String guestJwt(
  GuestUser guest, {
  Duration expiresIn = const Duration(minutes: 10),
}) => testJwt(
  sub: guest.id,
  schemaId: guestSchemaId,
  email: null,
  emailVerified: false,
  name: guest.name,
  expiresIn: expiresIn,
);

/// 로그인 때 받은 ID 토큰. 같은 값을 주면 같은 토큰이다. [sid]가 null이면 sid 클레임이 없다
String testIdToken({String sub = 'test-uid', Object? sid = 'sid-1'}) => JWT({
  'sub': sub,
  'sid': ?sid,
}).sign(SecretKey('test-only'), noIssueAt: true);

/// 토큰 한 벌
oauth2.Credentials testTokens(String accessToken, String refreshToken) =>
    oauth2.Credentials(
      accessToken,
      refreshToken: refreshToken,
      tokenEndpoint: _tokenEndpoint,
    );

/// 인증 서버가 토큰 요청(코드 교환·갱신)에 주는 응답
enum TokenReply {
  /// 새 토큰 한 벌
  issue,

  /// 400 invalid_grant
  invalidGrant,

  /// 403 access_denied
  accessDenied,

  /// 500 server_error
  unavailable,
}

/// 인증 서버 흉내
class FakeAuthServer {
  TokenReply reply = TokenReply.issue;

  /// 정하면 다음 토큰 요청에 이 액세스 토큰을 발급한다(한 번 쓰면 지운다). 없으면 [issueAccessToken]
  String? nextAccessToken;

  /// 정하지 않은 액세스 토큰을 만든다
  String Function() issueAccessToken = testJwt;

  /// 정하면 토큰 요청의 응답을 이 Future가 끝날 때까지 미룬다
  Future<void>? hold;

  /// /oauth2/token에 온 form
  final tokenForms = <Map<String, String>>[];

  /// /oauth2/revoke로 폐기한 토큰. [revokeFails]여도 보낸 토큰은 남는다
  final revoked = <String>[];

  /// 폐기 요청이 닿지 않는다
  bool revokeFails = false;

  var _issued = 0;

  Future<http.Response> handle(http.Request request) async {
    final form = request.bodyFields;
    if (request.url.path.endsWith('/oauth2/revoke')) {
      revoked.add(form['token']!);
      if (revokeFails) throw http.ClientException('unreachable', request.url);
      return _json(200, {});
    }
    tokenForms.add(form);
    if (hold != null) await hold;
    switch (reply) {
      case TokenReply.issue:
        final access = nextAccessToken ?? issueAccessToken();
        nextAccessToken = null;
        return _json(200, {
          'access_token': access,
          'refresh_token': 'issued-${++_issued}',
          'expires_in': 599,
          'token_type': 'bearer',
        });
      case TokenReply.invalidGrant:
        return _json(400, {'error': 'invalid_grant'});
      case TokenReply.accessDenied:
        return _json(403, {'error': 'access_denied'});
      case TokenReply.unavailable:
        return _json(500, {'error': 'server_error'});
    }
  }

  /// 쿠키를 함께 보내는 클라이언트로 온 요청의 경로. 인증 서버의 브라우저 로그인 세션을 끝낼 때 쓴다
  final browserPaths = <String>[];

  /// 브라우저에 끝낼 로그인 세션이 없다(401)
  bool browserSessionGone = false;

  /// 쿠키를 함께 보내는 요청이 닿지 않는다
  bool browserFails = false;

  Future<http.Response> handleBrowser(http.Request request) async {
    browserPaths.add(request.url.path);
    if (browserFails) throw http.ClientException('unreachable', request.url);
    if (browserSessionGone) return _json(401, {});
    if (request.url.path.endsWith('/logout/browser')) {
      return _json(200, {
        'logout_url': '$testAuthUrl/identity/self-service/logout?token=lt',
      });
    }
    return http.Response('', 204);
  }

  static http.Response _json(int status, Map<String, Object?> body) =>
      http.Response(
        jsonEncode(body),
        status,
        headers: {'content-type': 'application/json'},
      );
}

/// 보안 저장소의 토큰·SharedPreferences·인증 서버 흉내를 묶은 헬퍼.
///
/// ```dart
/// late AuthTestHarness harness;
///
/// setUp(() async => harness = await AuthTestHarness.create());
/// ```
class AuthTestHarness {
  late SharedPreferences prefs;
  late OAuthTokenStore tokenStore;
  final server = FakeAuthServer();

  /// 로그인 화면으로 보낸 주소
  final redirects = <Uri>[];

  /// 정하면 로그인 화면으로 보낼 때 [redirects]에 넣는 대신 이것을 부른다
  Future<void> Function(Uri url)? redirect;

  /// 탭의 sessionStorage 흉내
  final tab = InMemoryTabStorage();

  /// [authenticated]면 [testUser]의 토큰이 저장된 채로 시작한다
  static Future<AuthTestHarness> create({
    bool authenticated = true,
    Duration accessTokenExpiresIn = const Duration(minutes: 10),
  }) async {
    FlutterSecureStorage.setMockInitialValues({
      if (authenticated)
        oauthTokensKey: testTokens(
          testJwt(expiresIn: accessTokenExpiresIn),
          'rt-0',
        ).toJson(),
    });
    SharedPreferences.setMockInitialValues({});
    final harness = AuthTestHarness()
      ..prefs = await SharedPreferences.getInstance();
    await harness.restart();
    return harness;
  }

  /// 저장된 토큰을 [guest]의 게스트 토큰으로 바꾸고, 인증 서버도 그 게스트의 토큰을 발급하게 한다.
  /// 이 뒤에 만든 컨테이너가 게스트로 시작한다
  Future<void> stubGuestSession([GuestUser guest = testGuest]) async {
    server.issueAccessToken = () => guestJwt(guest);
    await tokenStore.save(testTokens(guestJwt(guest), 'rt-guest'));
  }

  /// 저장된 토큰 한 벌에 로그인 때 받은 ID 토큰 [idToken](없으면 [testIdToken])을 더한다. 이 뒤에 만든 컨테이너는
  /// 로그아웃할 때 브라우저를 인증 서버의 로그아웃 주소로 보낸다
  Future<void> addIdToken([String? idToken]) async {
    idToken ??= testIdToken();
    final tokens = tokenStore.tokens!;
    await tokenStore.save(
      oauth2.Credentials(
        tokens.accessToken,
        refreshToken: tokens.refreshToken,
        idToken: idToken,
        tokenEndpoint: tokens.tokenEndpoint,
      ),
    );
  }

  /// 지금 저장된 액세스 토큰. 없으면 null
  String? get accessToken => tokenStore.tokens?.accessToken;

  List<Override> get overrides => [
    sharedPreferencesProvider.overrideWithValue(prefs),
    oauthTokenStoreProvider.overrideWithValue(tokenStore),
    oauthClientProvider.overrideWithValue(
      OAuthClient(
        MockClient(server.handle),
        authUrl: testAuthUrl,
        clientId: 'app-web',
        audience: 'momeet-api',
        browserClient: MockClient(server.handleBrowser),
      ),
    ),
    pendingAuthorizationStoreProvider.overrideWithValue(
      PendingAuthorizationStore(tab),
    ),
    crossTabLockProvider.overrideWithValue(const NoCrossTabLock()),
    browserRedirectProvider.overrideWithValue(
      redirect ?? (url) async => redirects.add(url),
    ),
  ];

  /// 앱을 다시 시작한 것처럼 저장소에서 토큰을 새로 읽는다. 이후 [overrides]가 새 store를 쓴다.
  Future<void> restart() async {
    tokenStore = OAuthTokenStore(const FlutterSecureStorage());
    await tokenStore.load();
  }

  /// 보안 저장소에 저장된 토큰 한 벌
  Future<oauth2.Credentials?> storedTokens() async {
    final store = OAuthTokenStore(const FlutterSecureStorage());
    await store.load();
    return store.tokens;
  }
}
