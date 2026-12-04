// 로그인 세션 테스트. 인증 서버는 http MockClient로 흉내 내고, 리프레시 토큰은 한 번만 받아 준다.

import 'dart:async';
import 'dart:convert';

import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:momeet/core/auth/oauth/cross_tab_lock.dart';
import 'package:momeet/core/auth/oauth/oauth_client.dart';
import 'package:momeet/core/auth/oauth/oauth_session.dart';
import 'package:momeet/core/auth/oauth/oauth_token_store.dart';
import 'package:momeet/core/auth/oauth/pending_authorization.dart';
import 'package:oauth2/oauth2.dart' as oauth2;

final _redirect = Uri.parse('https://app.example.com/oauth/callback');
final _tokenEndpoint = Uri.parse('https://auth.example.com/oauth2/token');

OAuthClient _client(http.Client http, {http.Client? browser}) => OAuthClient(
  http,
  authUrl: 'https://auth.example.com',
  clientId: 'app-web',
  audience: 'momeet-api',
  browserClient: browser,
);

/// [verifier]로 만든 인가 요청의 code_challenge
String _challengeOf(String verifier) =>
    _client(MockClient((_) async => http.Response('', 500)))
        .authorizationUri(
          redirectUri: _redirect,
          state: 's',
          codeVerifier: verifier,
        )
        .queryParameters['code_challenge']!;

/// 앱은 서명을 검증하지 않으므로 테스트 키로 서명한다
String _jwt(DateTime expiresAt, {String sub = 'member-1'}) => JWT({
  'sub': sub,
  'schema_id': 'default',
  'exp': expiresAt.millisecondsSinceEpoch ~/ 1000,
}).sign(SecretKey('test-only'), noIssueAt: true);

/// sid가 있는 ID 토큰
final _idToken = JWT({
  'sub': 'member-1',
  'sid': 'sid-1',
}).sign(SecretKey('test-only'), noIssueAt: true);

/// 인증 서버 흉내. 코드와 리프레시 토큰은 한 번만 받아 주고, 다시 오면 invalid_grant다
class _FakeAuthServer {
  _FakeAuthServer(this._now);

  final DateTime Function() _now;

  /// 쿠키 없이 온 요청의 경로
  final paths = <String>[];

  /// /oauth2/token에 온 form
  final tokenForms = <Map<String, String>>[];

  /// /oauth2/revoke에 온 form
  final revokeForms = <Map<String, String>>[];

  /// 정하면 토큰 요청에 이 응답을 준다. null이면 새 토큰을 발급한다
  http.Response Function()? respond;

  /// 정하면 토큰 요청의 응답을 이 Future가 끝날 때까지 미룬다
  Future<void>? hold;

  /// 토큰 요청이 도착할 때마다 부른다
  void Function()? onTokenRequest;

  bool revokeFails = false;

  final _used = <String>{};
  var _issued = 0;
  oauth2.Credentials? lastIssued;

  Future<http.Response> handle(http.Request request) async {
    paths.add(request.url.path);
    final form = request.bodyFields;
    if (request.url.path.endsWith('/oauth2/revoke')) {
      revokeForms.add(form);
      if (revokeFails) throw http.ClientException('unreachable', request.url);
      return _json(200, {});
    }
    tokenForms.add(form);
    onTokenRequest?.call();
    if (hold != null) await hold;
    final respond = this.respond;
    if (respond != null) return respond();
    final grant = form['refresh_token'] ?? form['code']!;
    if (!_used.add(grant)) return _oauthError(400, 'invalid_grant');
    _issued++;
    final tokens = oauth2.Credentials(
      _jwt(_now().add(const Duration(seconds: 600)), sub: 'member-$_issued'),
      refreshToken: 'issued-$_issued',
    );
    lastIssued = tokens;
    return _json(200, {
      'access_token': tokens.accessToken,
      'refresh_token': tokens.refreshToken,
      'expires_in': 599,
      'scope': 'openid offline_access',
      'token_type': 'bearer',
    });
  }
}

/// 인증 서버의 브라우저 로그인 세션. 쿠키를 함께 보내는 클라이언트로 온 요청만 받는다
class _BrowserSession {
  /// 받은 요청(메서드, 주소, Accept)
  final requests = <String>[];

  /// 로그인 세션이 있는지. 없으면 로그아웃 시작에 401로 답한다
  bool active = true;

  /// 요청이 닿지 않는다
  bool unreachable = false;

  Future<http.Response> handle(http.Request request) async {
    requests.add(
      '${request.method} ${request.url} ${request.headers['Accept']}',
    );
    if (unreachable) throw http.ClientException('unreachable', request.url);
    if (request.url.path.endsWith('/logout/browser')) {
      return active
          ? _json(200, {
              'logout_url':
                  'https://auth.example.com/identity/self-service/logout?token=lt',
            })
          : _json(401, {
              'error': {'id': 'session_inactive'},
            });
    }
    active = false;
    return http.Response('', 204);
  }
}

http.Response _json(int status, Map<String, Object?> body) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json;charset=UTF-8'},
);

http.Response _oauthError(int status, String error) =>
    _json(status, {'error': error, 'error_description': 'desc'});

/// 보안 저장소. 쓰기를 실패하게 하거나 쓸 때를 알 수 있다
class _SecureStorage extends FlutterSecureStorage {
  bool failWrites = false;
  void Function()? onWrite;

  @override
  Future<void> write({
    required String key,
    required String? value,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    onWrite?.call();
    if (failWrites) throw PlatformException(code: 'write_failed');
    await super.write(key: key, value: value);
  }
}

/// 잠금 안에서 실행 중인지 알 수 있는 잠금
class _RecordingLock implements CrossTabLock {
  var held = false;
  var runs = 0;

  @override
  Future<T> run<T>(Future<T> Function() action) async {
    runs++;
    held = true;
    try {
      return await action();
    } finally {
      held = false;
    }
  }
}

class _BlockedTabStorage implements TabStorage {
  @override
  String? read(String key) => throw StateError('blocked');

  @override
  void write(String key, String value) => throw StateError('blocked');

  @override
  void delete(String key) => throw StateError('blocked');
}

/// 같은 브라우저의 다른 탭이 보안 저장소에 쓴다
Future<void> _otherTabSaves(oauth2.Credentials tokens) =>
    OAuthTokenStore(const FlutterSecureStorage()).save(tokens);

/// 보안 저장소에 지금 남은 토큰
Future<oauth2.Credentials?> _stored() async {
  final store = OAuthTokenStore(const FlutterSecureStorage());
  await store.load();
  return store.tokens;
}

Future<void> _settle() async {
  for (var i = 0; i < 20; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  var now = DateTime.utc(2030);
  late _FakeAuthServer server;
  late _SecureStorage storage;
  late InMemoryTabStorage tab;
  late List<Uri> redirects;

  setUp(() {
    now = DateTime.utc(2030);
    FlutterSecureStorage.setMockInitialValues({});
    server = _FakeAuthServer(() => now);
    storage = _SecureStorage();
    tab = InMemoryTabStorage();
    redirects = [];
  });

  /// 만료까지 [left] 남은 토큰 한 벌. [id]는 함께 받은 ID 토큰이다
  oauth2.Credentials tokens(
    Duration left, {
    String refresh = 'rt-1',
    String? id,
  }) => oauth2.Credentials(
    _jwt(now.add(left)),
    refreshToken: refresh,
    idToken: id,
    tokenEndpoint: _tokenEndpoint,
  );

  /// 보안 저장소에 [stored]가 있는 채로 앱을 시작한다
  Future<OAuthSession> start({
    oauth2.Credentials? stored,
    CrossTabLock lock = const NoCrossTabLock(),
    TabStorage? tabStorage,
    Future<void> Function(Uri url)? redirect,
    _BrowserSession? browser,
  }) async {
    if (stored != null) {
      FlutterSecureStorage.setMockInitialValues({
        oauthTokensKey: stored.toJson(),
      });
    }
    final store = OAuthTokenStore(storage);
    await store.load();
    return OAuthSession(
      client: _client(
        MockClient(server.handle),
        browser: browser == null ? null : MockClient(browser.handle),
      ),
      tokenStore: store,
      pendingStore: PendingAuthorizationStore(tabStorage ?? tab),
      redirectUri: _redirect,
      redirect: redirect ?? (url) async => redirects.add(url),
      lock: lock,
      now: () => now,
    );
  }

  /// 탭에 남은 로그인 요청(JSON)
  Map<String, dynamic> pending() =>
      jsonDecode(tab.read(pendingAuthorizationKey)!) as Map<String, dynamic>;

  group('로그인 시작', () {
    test('로그인을 시작하면 로그인 요청을 남긴 뒤 브라우저를 인가 요청 주소로 보낸다', () async {
      String? pendingAtRedirect;
      final session = await start(
        redirect: (url) async {
          pendingAtRedirect = tab.read(pendingAuthorizationKey);
          redirects.add(url);
        },
      );

      await session.beginSignIn(returnTo: '/meetings/abc');

      expect(pendingAtRedirect, isNotNull);
      final uri = redirects.single;
      expect(uri.host, 'auth.example.com');
      expect(uri.path, '/oauth2/auth');
      expect(uri.queryParameters['state'], pending()['state']);
      expect(
        uri.queryParameters['code_challenge'],
        _challengeOf(pending()['code_verifier'] as String),
      );
      expect(uri.queryParameters['code_challenge_method'], 'S256');
      expect(uri.queryParameters['redirect_uri'], _redirect.toString());
      expect(pending()['return_to'], '/meetings/abc');
    });

    test('로그인을 두 번 시작하면 state와 verifier가 매번 새 값이다', () async {
      final session = await start();

      await session.beginSignIn(returnTo: '/');
      final first = pending();
      await session.beginSignIn(returnTo: '/');

      expect(pending()['state'], isNot(first['state']));
      expect(pending()['code_verifier'], isNot(first['code_verifier']));
    });

    test('로그인을 시작하면 덧붙일 매개변수가 있든 없든 인가 요청에 prompt=login이 하나만 붙는다', () async {
      final session = await start();

      await session.beginSignIn(returnTo: '/');
      await session.beginSignIn(
        returnTo: '/meetings/abc',
        extraParameters: {'guest_meeting': 'abc'},
      );

      expect(redirects.map((u) => u.queryParametersAll['prompt']), [
        ['login'],
        ['login'],
      ]);
    });

    test('덧붙일 매개변수에 prompt를 주어도 인가 요청의 prompt는 login이다', () async {
      final session = await start();

      await session.beginSignIn(
        returnTo: '/',
        extraParameters: {'prompt': 'none'},
      );

      expect(redirects.single.queryParametersAll['prompt'], ['login']);
    });

    test('덧붙일 매개변수는 주소에 담기고 계약의 매개변수를 바꾸지 못한다', () async {
      final session = await start();

      await session.beginSignIn(
        returnTo: '/',
        extraParameters: {
          'guest_meeting': 'abc',
          'state': 'other-state',
          'client_id': 'other',
          'code_challenge': 'other-challenge',
        },
      );

      final query = redirects.single.queryParameters;
      expect(query['guest_meeting'], 'abc');
      expect(query['state'], pending()['state']);
      expect(query['client_id'], 'app-web');
      expect(
        query['code_challenge'],
        _challengeOf(pending()['code_verifier'] as String),
      );
    });

    test('앱 안 경로는 돌아갈 위치로 그대로 남는다', () async {
      final session = await start();

      await session.beginSignIn(returnTo: '/meetings/abc?tab=members');

      expect(pending()['return_to'], '/meetings/abc?tab=members');
    });

    for (final returnTo in [
      '//evil.example',
      'https://x.example',
      r'\\x.example',
      r'/\x.example',
      '',
      'javascript:alert(1)',
      'meetings/abc',
      '/meetings\nabc',
      '/meetings\tabc',
    ]) {
      test(
        '돌아갈 위치가 앱 안 경로가 아니면(${jsonEncode(returnTo)}) 첫 화면으로 돌아간다',
        () async {
          final session = await start();

          await session.beginSignIn(returnTo: returnTo);

          expect(pending()['return_to'], '/');
        },
      );
    }

    test('로그인 요청을 남기지 못하면 브라우저를 보내지 않고 시작 실패를 던진다', () async {
      final session = await start(tabStorage: _BlockedTabStorage());

      await expectLater(
        session.beginSignIn(returnTo: '/'),
        throwsA(isA<OAuthSignInStartFailed>()),
      );

      expect(redirects, isEmpty);
    });
  });

  group('로그인 완료', () {
    /// 로그인을 시작하고 그 state를 돌려준다
    Future<String> begin(OAuthSession session) async {
      await session.beginSignIn(returnTo: '/meetings/abc');
      return redirects.last.queryParameters['state']!;
    }

    Uri callback(Map<String, String> query) =>
        _redirect.replace(queryParameters: query);

    test('state가 맞는 code를 받으면 토큰으로 바꿔 저장하고 돌아갈 위치를 알려 준다', () async {
      final session = await start();
      final state = await begin(session);
      final verifier = pending()['code_verifier'];

      final result = await session.completeSignIn(
        callback({'code': 'code-1', 'state': state}),
      );

      expect(result, isA<OAuthSignedIn>());
      expect(result.returnTo, '/meetings/abc');
      expect(server.tokenForms.single['code'], 'code-1');
      expect(server.tokenForms.single['code_verifier'], verifier);
      expect(session.hasSession, isTrue);
      expect(session.claims?.sub, 'member-1');
      expect((await _stored())?.refreshToken, server.lastIssued!.refreshToken);
    });

    test('앞 세션이 있는 채로 다시 로그인하면 앞 세션의 리프레시 토큰을 폐기하고 새 토큰을 쓴다', () async {
      final session = await start(stored: tokens(const Duration(minutes: 5)));
      final state = await begin(session);

      await session.completeSignIn(
        callback({'code': 'code-1', 'state': state}),
      );

      expect(server.revokeForms.map((f) => f['token']), ['rt-1']);
      expect((await _stored())?.refreshToken, server.lastIssued!.refreshToken);
    });

    test('토큰을 꺼내 둔 뒤 다시 로그인하면 꺼낸 리프레시 토큰은 폐기하지 않는다', () async {
      final session = await start(stored: tokens(const Duration(minutes: 5)));
      await session.detach();
      final state = await begin(session);

      await session.completeSignIn(
        callback({'code': 'code-1', 'state': state}),
      );

      expect(server.revokeForms, isEmpty);
    });

    test('같은 콜백을 다시 읽으면 코드를 다시 보내지 않고 처음부터 다시 하게 한다', () async {
      final session = await start();
      final state = await begin(session);
      final uri = callback({'code': 'code-1', 'state': state});
      await session.completeSignIn(uri);

      final again = await session.completeSignIn(uri);

      expect(again, isA<OAuthSignInFailed>());
      expect((again as OAuthSignInFailed).reason, OAuthSignInFailure.restart);
      expect(server.tokenForms, hasLength(1));
    });

    test('state가 다르면 코드를 보내지 않고, 로그인 요청도 써 버려 맞는 콜백이 와도 다시 하게 한다', () async {
      final session = await start();
      final state = await begin(session);

      final mismatched = await session.completeSignIn(
        callback({'code': 'code-1', 'state': 'other'}),
      );
      final late = await session.completeSignIn(
        callback({'code': 'code-1', 'state': state}),
      );

      expect(
        (mismatched as OAuthSignInFailed).reason,
        OAuthSignInFailure.restart,
      );
      expect((late as OAuthSignInFailed).reason, OAuthSignInFailure.restart);
      expect(server.tokenForms, isEmpty);
      expect(session.hasSession, isFalse);
    });

    test('로그인을 시작하지 않은 탭에 콜백이 오면 첫 화면에서 다시 하게 한다', () async {
      final session = await start();

      final result = await session.completeSignIn(
        callback({'code': 'code-1', 'state': 's'}),
      );

      expect((result as OAuthSignInFailed).reason, OAuthSignInFailure.restart);
      expect(result.returnTo, '/');
      expect(server.tokenForms, isEmpty);
    });

    for (final (label, query, expected) in [
      (
        '거부(access_denied)',
        {'error': 'access_denied'},
        OAuthSignInFailure.declined,
      ),
      ('그 밖의 오류', {'error': 'server_error'}, OAuthSignInFailure.restart),
      ('code도 오류도 없는 것', <String, String>{}, OAuthSignInFailure.restart),
    ]) {
      test('콜백이 $label이면 코드를 보내지 않고 ${expected.name}로 끝난다', () async {
        final session = await start();
        final state = await begin(session);

        final result = await session.completeSignIn(
          callback({...query, 'state': state}),
        );

        expect((result as OAuthSignInFailed).reason, expected);
        expect(result.returnTo, '/meetings/abc');
        expect(server.tokenForms, isEmpty);
        expect(session.hasSession, isFalse);
      });
    }

    for (final (label, response, expected) in [
      (
        '400 invalid_grant',
        () => _oauthError(400, 'invalid_grant'),
        OAuthSignInFailure.restart,
      ),
      (
        '403 access_denied',
        () => _oauthError(403, 'access_denied'),
        OAuthSignInFailure.declined,
      ),
      ('503', () => _json(503, {}), OAuthSignInFailure.temporary),
    ]) {
      test(
        '코드 교환이 $label이면 토큰 없이 ${expected.name}로 끝나고, 같은 콜백으로 다시 보내지 않는다',
        () async {
          final session = await start();
          final state = await begin(session);
          server.respond = response;
          final uri = callback({'code': 'code-1', 'state': state});

          final result = await session.completeSignIn(uri);
          final again = await session.completeSignIn(uri);

          expect((result as OAuthSignInFailed).reason, expected);
          expect(result.returnTo, '/meetings/abc');
          expect(
            (again as OAuthSignInFailed).reason,
            OAuthSignInFailure.restart,
          );
          expect(server.tokenForms, hasLength(1));
          expect(session.hasSession, isFalse);
          expect(await _stored(), isNull);
        },
      );
    }

    test('토큰을 보안 저장소에 쓰지 못해도 이번 실행은 로그인 상태다', () async {
      final session = await start();
      final state = await begin(session);
      storage.failWrites = true;

      final result = await session.completeSignIn(
        callback({'code': 'code-1', 'state': state}),
      );

      expect(result, isA<OAuthSignedIn>());
      expect(session.hasSession, isTrue);
    });

    test('갱신이 거절돼 끝난 뒤 다시 로그인하면 끝난 이유가 지워진다', () async {
      final session = await start(stored: tokens(Duration.zero));
      server.respond = () => _oauthError(400, 'invalid_grant');
      await session.freshAccessToken();
      expect(session.endReason, OAuthSessionEnd.refreshRejected);
      server.respond = null;

      final state = await begin(session);
      await session.completeSignIn(
        callback({'code': 'code-1', 'state': state}),
      );

      expect(session.endReason, isNull);
    });
  });

  group('요청에 쓸 액세스 토큰', () {
    test('토큰이 없으면 요청 없이 null이다', () async {
      final session = await start();

      expect(session.hasSession, isFalse);
      expect(session.claims, isNull);
      expect(await session.freshAccessToken(), isNull);
      expect(await session.refresh(), isNull);
      expect(server.tokenForms, isEmpty);
    });

    test('만료까지 1분보다 많이 남았으면 요청 없이 그 토큰을 쓴다', () async {
      final stored = tokens(const Duration(minutes: 5));
      final session = await start(stored: stored);

      expect(await session.freshAccessToken(), stored.accessToken);
      expect(session.claims?.sub, 'member-1');
      expect(server.tokenForms, isEmpty);
    });

    test('만료까지 딱 1분 남았으면 아직 갱신하지 않는다', () async {
      final stored = tokens(const Duration(minutes: 1));
      final session = await start(stored: stored);

      expect(await session.freshAccessToken(), stored.accessToken);
      expect(server.tokenForms, isEmpty);
    });

    test('만료까지 1분이 안 남았으면 한 번 갱신해 새 토큰을 쓰고 저장한다', () async {
      final session = await start(stored: tokens(const Duration(seconds: 59)));

      final token = await session.freshAccessToken();

      expect(token, server.lastIssued!.accessToken);
      expect(server.tokenForms.single['grant_type'], 'refresh_token');
      expect(server.tokenForms.single['refresh_token'], 'rt-1');
      expect((await _stored())?.refreshToken, 'issued-1');
    });

    test('읽을 수 없는 액세스 토큰이라도 리프레시 토큰이 있으면 세션이고 갱신해 쓴다', () async {
      final session = await start(
        stored: oauth2.Credentials(
          'not-a-jwt',
          refreshToken: 'rt-1',
          tokenEndpoint: _tokenEndpoint,
        ),
      );

      expect(session.hasSession, isTrue);
      expect(session.claims, isNull);
      expect(await session.freshAccessToken(), server.lastIssued?.accessToken);
      expect(server.tokenForms.single['refresh_token'], 'rt-1');
      expect(session.claims?.sub, 'member-1');
    });

    test('20곳이 동시에 토큰을 찾아도 갱신 요청은 하나이고 모두 같은 새 토큰을 받는다', () async {
      final session = await start(stored: tokens(Duration.zero));
      final release = Completer<void>();
      server.hold = release.future;

      final pending = [for (var i = 0; i < 20; i++) session.freshAccessToken()];
      await _settle();
      release.complete();
      final results = await Future.wait(pending);

      expect(server.tokenForms, hasLength(1));
      expect(results.toSet(), {server.lastIssued!.accessToken});
    });

    test('갱신하는 동안 401로 다시 받으려 해도 갱신 요청은 하나다', () async {
      final session = await start(stored: tokens(Duration.zero));
      final release = Completer<void>();
      server.hold = release.future;

      final fresh = session.freshAccessToken();
      final forced = session.refresh();
      await _settle();
      release.complete();

      expect(await fresh, server.lastIssued!.accessToken);
      expect(await forced, server.lastIssued!.accessToken);
      expect(server.tokenForms, hasLength(1));
    });

    test('두 번 이어 갱신하면 매번 바로 앞에서 받은 리프레시 토큰을 쓴다', () async {
      final session = await start(stored: tokens(Duration.zero));

      await session.refresh();
      final first = server.lastIssued!.refreshToken;
      await session.refresh();

      expect(server.tokenForms.map((f) => f['refresh_token']), ['rt-1', first]);
      expect((await _stored())?.refreshToken, server.lastIssued!.refreshToken);
    });

    for (final (label, response, reason) in [
      (
        '400 invalid_grant',
        () => _oauthError(400, 'invalid_grant'),
        OAuthSessionEnd.refreshRejected,
      ),
      (
        '403 access_denied',
        () => _oauthError(403, 'access_denied'),
        OAuthSessionEnd.accountUnavailable,
      ),
    ]) {
      test('갱신이 $label로 거절되면 토큰을 지우고 null이며 끝난 이유는 ${reason.name}이다', () async {
        final session = await start(stored: tokens(Duration.zero));
        server.respond = response;

        expect(await session.freshAccessToken(), isNull);

        expect(session.endReason, reason);
        expect(session.hasSession, isFalse);
        expect(await _stored(), isNull);
        expect(await session.freshAccessToken(), isNull);
        expect(server.tokenForms, hasLength(1));
      });
    }

    for (final (label, response) in [
      ('503', () => _json(503, {})),
      ('500 server_error', () => _oauthError(500, 'server_error')),
      ('네트워크 오류', () => throw http.ClientException('Failed host lookup')),
    ]) {
      test(
        '갱신이 $label로 실패하면 토큰을 두고 예외를 던지며, 다음에 같은 리프레시 토큰으로 다시 받는다',
        () async {
          final session = await start(stored: tokens(Duration.zero));
          server.respond = response;

          await expectLater(
            session.freshAccessToken(),
            throwsA(isA<OAuthRefreshUnavailable>()),
          );
          expect(session.hasSession, isTrue);
          expect(session.endReason, isNull);
          expect((await _stored())?.refreshToken, 'rt-1');

          server.respond = null;
          expect(
            await session.freshAccessToken(),
            server.lastIssued!.accessToken,
          );
          expect(server.tokenForms.map((f) => f['refresh_token']), [
            'rt-1',
            'rt-1',
          ]);
        },
      );
    }

    test('새 토큰을 보안 저장소에 쓰지 못해도 새 토큰을 쓰고, 다음 갱신은 새 리프레시 토큰으로 한다', () async {
      final session = await start(stored: tokens(Duration.zero));
      storage.failWrites = true;

      final first = await session.freshAccessToken();
      expect(first, server.lastIssued!.accessToken);
      expect((await _stored())?.refreshToken, 'rt-1');

      now = now.add(const Duration(minutes: 10));
      final second = await session.freshAccessToken();

      expect(second, server.lastIssued!.accessToken);
      expect(server.tokenForms.map((f) => f['refresh_token']), [
        'rt-1',
        'issued-1',
      ]);
    });

    test('저장소 읽기·갱신 요청·저장은 탭 사이 잠금 안에서 한다', () async {
      final lock = _RecordingLock();
      final heldAt = <String, bool>{};
      server.onTokenRequest = () => heldAt['request'] = lock.held;
      storage.onWrite = () => heldAt['save'] = lock.held;
      final session = await start(stored: tokens(Duration.zero), lock: lock);

      await session.freshAccessToken();

      expect(heldAt, {'request': true, 'save': true});
      expect(lock.runs, 1);
    });
  });

  group('다른 탭', () {
    test('다른 탭이 이미 갱신했으면 요청 없이 그 토큰을 쓴다', () async {
      final session = await start(stored: tokens(Duration.zero));
      final renewed = tokens(const Duration(minutes: 10), refresh: 'rt-2');
      await _otherTabSaves(renewed);

      expect(await session.freshAccessToken(), renewed.accessToken);
      expect(server.tokenForms, isEmpty);

      now = now.add(const Duration(minutes: 10));
      await session.freshAccessToken();
      expect(server.tokenForms.single['refresh_token'], 'rt-2');
    });

    test('다른 탭이 받은 토큰도 만료가 가까우면 그 리프레시 토큰으로 갱신한다', () async {
      final session = await start(stored: tokens(Duration.zero));
      await _otherTabSaves(tokens(Duration.zero, refresh: 'rt-2'));

      expect(await session.freshAccessToken(), server.lastIssued?.accessToken);
      expect(server.tokenForms.single['refresh_token'], 'rt-2');
    });

    test('다른 탭에서 로그아웃했으면 요청 없이 null이고 끝난 이유는 다른 곳의 로그아웃이다', () async {
      final session = await start(stored: tokens(Duration.zero));
      await const FlutterSecureStorage().delete(key: oauthTokensKey);

      expect(await session.freshAccessToken(), isNull);

      expect(session.endReason, OAuthSessionEnd.signedOutElsewhere);
      expect(session.hasSession, isFalse);
      expect(server.tokenForms, isEmpty);
    });

    test('로그인 토큰을 저장하지 못한 탭은 저장소가 비어 있어도 로그아웃으로 보지 않는다', () async {
      final session = await start();
      await session.beginSignIn(returnTo: '/');
      storage.failWrites = true;
      await session.completeSignIn(
        _redirect.replace(
          queryParameters: {
            'code': 'code-1',
            'state': redirects.last.queryParameters['state']!,
          },
        ),
      );
      now = now.add(const Duration(minutes: 10));

      expect(await session.freshAccessToken(), isNotNull);
      expect(server.tokenForms.last['refresh_token'], 'issued-1');
    });

    test('401로 다시 받을 때 저장소의 토큰이 그대로면 아직 유효해도 갱신한다', () async {
      final session = await start(stored: tokens(const Duration(minutes: 5)));

      expect(await session.refresh(), server.lastIssued?.accessToken);
      expect(server.tokenForms.single['refresh_token'], 'rt-1');
    });

    test('401로 다시 받을 때 다른 탭이 바꾼 유효한 토큰이 있으면 요청 없이 그 토큰을 쓴다', () async {
      final session = await start(stored: tokens(const Duration(minutes: 5)));
      final renewed = tokens(const Duration(minutes: 10), refresh: 'rt-2');
      await _otherTabSaves(renewed);

      expect(await session.refresh(), renewed.accessToken);
      expect(server.tokenForms, isEmpty);
    });

    test('401로 다시 받을 때 다른 탭이 바꾼 토큰도 만료가 가까우면 그 리프레시 토큰으로 갱신한다', () async {
      final session = await start(stored: tokens(const Duration(minutes: 5)));
      await _otherTabSaves(
        tokens(const Duration(seconds: 30), refresh: 'rt-2'),
      );

      expect(await session.refresh(), server.lastIssued?.accessToken);
      expect(server.tokenForms.single['refresh_token'], 'rt-2');
    });
  });

  group('로그아웃', () {
    test('로그아웃하면 리프레시 토큰을 폐기하고 저장소를 비운다', () async {
      final session = await start(stored: tokens(const Duration(minutes: 5)));

      await session.signOut();

      expect(server.revokeForms.single['token'], 'rt-1');
      expect(server.revokeForms.single['client_id'], 'app-web');
      expect(session.hasSession, isFalse);
      expect(session.endReason, isNull);
      expect(await _stored(), isNull);
      expect(await session.freshAccessToken(), isNull);
      expect(server.tokenForms, isEmpty);
    });

    test('폐기 요청이 실패해도 로그아웃은 끝나고 저장소는 비어 있다', () async {
      final session = await start(stored: tokens(const Duration(minutes: 5)));
      server.revokeFails = true;

      await session.signOut();

      expect(server.revokeForms, hasLength(1));
      expect(session.hasSession, isFalse);
      expect(await _stored(), isNull);
    });

    test('다른 탭이 갱신한 뒤 로그아웃하면 저장소의 새 리프레시 토큰도 폐기한다', () async {
      final session = await start(stored: tokens(const Duration(minutes: 5)));
      await _otherTabSaves(
        tokens(const Duration(minutes: 10), refresh: 'rt-2'),
      );

      await session.signOut();

      expect(server.revokeForms.map((f) => f['token']).toSet(), {
        'rt-1',
        'rt-2',
      });
      expect(await _stored(), isNull);
    });

    test('갱신 중에 로그아웃하면 늦게 온 새 토큰을 저장하지 않고 그 리프레시 토큰을 폐기한다', () async {
      final session = await start(stored: tokens(Duration.zero));
      final release = Completer<void>();
      server.hold = release.future;
      final fresh = session.freshAccessToken();
      await _settle();
      expect(server.tokenForms, hasLength(1));

      await session.signOut();
      release.complete();

      expect(await fresh, isNull);
      expect(session.hasSession, isFalse);
      expect(await _stored(), isNull);
      expect(server.revokeForms.map((f) => f['token']), [
        'rt-1',
        server.lastIssued!.refreshToken,
      ]);
    });

    test('웹에서 로그아웃하면 폐기와 함께 쿠키를 보내는 요청으로 인증 서버의 로그인 세션도 끝낸다', () async {
      final browser = _BrowserSession();
      final session = await start(
        stored: tokens(const Duration(minutes: 5)),
        browser: browser,
      );

      await session.signOut();

      expect(browser.requests, [
        'GET https://auth.example.com/identity/self-service/logout/browser application/json',
        'GET https://auth.example.com/identity/self-service/logout?token=lt application/json',
      ]);
      expect(browser.active, isFalse);
      expect(server.paths, ['/oauth2/revoke']);
      expect(server.revokeForms.single['token'], 'rt-1');
      expect(await _stored(), isNull);
    });

    test('인증 서버에 로그인 세션이 없으면 로그아웃 주소를 묻는 요청만 보내고 로그아웃은 끝난다', () async {
      final browser = _BrowserSession()..active = false;
      final session = await start(
        stored: tokens(const Duration(minutes: 5)),
        browser: browser,
      );

      await session.signOut();

      expect(browser.requests, hasLength(1));
      expect(browser.requests.single, contains('/logout/browser'));
      expect(session.hasSession, isFalse);
      expect(await _stored(), isNull);
    });

    test('인증 서버의 로그인 세션을 끝내는 요청이 닿지 않아도 로그아웃은 끝나고 저장소는 비어 있다', () async {
      final browser = _BrowserSession()..unreachable = true;
      final session = await start(
        stored: tokens(const Duration(minutes: 5)),
        browser: browser,
      );

      await session.signOut();

      expect(browser.requests, hasLength(1));
      expect(server.revokeForms.single['token'], 'rt-1');
      expect(session.hasSession, isFalse);
      expect(await _stored(), isNull);
    });

    test('웹이 아니면 로그아웃할 때 폐기 요청만 보낸다', () async {
      final session = await start(stored: tokens(const Duration(minutes: 5)));

      await session.signOut();

      expect(server.paths, ['/oauth2/revoke']);
      expect(await _stored(), isNull);
    });

    test('로그아웃을 두 번 해도 폐기 요청은 한 번이다', () async {
      final session = await start(stored: tokens(const Duration(minutes: 5)));
      await session.signOut();
      await session.signOut();
      expect(server.revokeForms, hasLength(1));
      expect(await session.refresh(), isNull);
      expect(server.tokenForms, isEmpty);
    });

    test(
      '갱신이 일시적으로 실패할 때 20곳이 동시에 찾으면 요청은 하나이고 모두 예외를 받으며, 다음에는 다시 받는다',
      () async {
        final session = await start(stored: tokens(Duration.zero));
        server.respond = () => _json(503, {});
        final results = await Future.wait([
          for (var i = 0; i < 20; i++)
            session.freshAccessToken().then<Object?>(
              (v) => v,
              onError: (Object e) => e,
            ),
        ]);
        expect(results.every((r) => r is OAuthRefreshUnavailable), isTrue);
        expect(server.tokenForms, hasLength(1));
        server.respond = null;
        expect(
          await session.freshAccessToken(),
          server.lastIssued!.accessToken,
        );
      },
    );

    test('갱신이 거절된 뒤에는 다시 찾아도 요청 없이 null이다', () async {
      final session = await start(stored: tokens(Duration.zero));
      server.respond = () => _oauthError(400, 'invalid_grant');
      expect(await session.freshAccessToken(), isNull);
      expect(await session.freshAccessToken(), isNull);
      expect(await session.refresh(), isNull);
      expect(server.tokenForms, hasLength(1));
      expect(session.endReason, OAuthSessionEnd.refreshRejected);
    });

    test('코드를 토큰으로 바꾸는 중에 로그아웃하면 늦게 온 토큰으로 로그인하지 않고 그 리프레시 토큰을 폐기한다', () async {
      final session = await start();
      await session.beginSignIn(returnTo: '/');
      final state = redirects.single.queryParameters['state']!;
      final release = Completer<void>();
      server.hold = release.future;
      final done = session.completeSignIn(
        _redirect.replace(queryParameters: {'code': 'code-1', 'state': state}),
      );
      await _settle();
      await session.signOut();
      release.complete();
      final result = await done;

      expect(
        result,
        isA<OAuthSignInFailed>().having(
          (r) => r.reason,
          'reason',
          OAuthSignInFailure.restart,
        ),
      );
      expect(session.hasSession, isFalse);
      expect(await _stored(), isNull);
      expect(server.revokeForms.map((f) => f['token']), [
        server.lastIssued!.refreshToken,
      ]);
    });

    test('오래전에 만료된 토큰은 한 번 갱신하고, 기기 시계가 뒤로 가도 다시 갱신하지 않는다', () async {
      final session = await start(stored: tokens(const Duration(days: -30)));
      expect(await session.freshAccessToken(), server.lastIssued!.accessToken);
      now = now.subtract(const Duration(days: 365));
      expect(await session.freshAccessToken(), server.lastIssued!.accessToken);
      expect(server.tokenForms, hasLength(1));
    });

    test('브라우저를 보내지 못하면 시작 실패를 던지고 남긴 로그인 요청을 지운다', () async {
      final session = await start(
        redirect: (_) async => throw StateError('blocked'),
      );

      await expectLater(
        session.beginSignIn(returnTo: '/'),
        throwsA(isA<OAuthSignInStartFailed>()),
      );
      expect(tab.read(pendingAuthorizationKey), isNull);
    });
  });

  group('인증 서버가 기억한 로그인 지우기', () {
    final logoutEndpoint = Uri.parse(
      'https://auth.example.com/oauth2/sessions/logout',
    );

    test('ID 토큰이 있으면 폐기와 로그인 세션 끝내기, 토큰 삭제를 마친 뒤 브라우저를 로그아웃 주소로 보낸다', () async {
      final browser = _BrowserSession();
      final seen = <String>[];
      final session = await start(
        stored: tokens(const Duration(minutes: 5), id: _idToken),
        browser: browser,
        redirect: (url) async {
          seen.add('revoke ${server.revokeForms.length}');
          seen.add('browser ${browser.requests.length}');
          seen.add('stored ${await _stored()}');
          redirects.add(url);
        },
      );

      expect(await session.signOut(returnTo: '/meetings/abc'), isTrue);

      expect(seen, ['revoke 1', 'browser 2', 'stored null']);
      final url = redirects.single;
      expect(url.replace(query: ''), logoutEndpoint.replace(query: ''));
      expect(url.queryParametersAll, {
        'id_token_hint': [_idToken],
        'post_logout_redirect_uri': ['https://app.example.com/oauth/callback'],
        'state': [pending()['state']],
      });
      expect(pending(), {'state': isNotEmpty, 'return_to': '/meetings/abc'});
      expect(session.hasSession, isFalse);
    });

    test('로그아웃할 때마다 state가 새 값이다', () async {
      final states = <String>[];
      for (var i = 0; i < 2; i++) {
        final session = await start(
          stored: tokens(const Duration(minutes: 5), id: _idToken),
        );
        await session.signOut();
        states.add(redirects.last.queryParameters['state']!);
      }

      expect(states.toSet(), hasLength(2));
      expect(states.first, isNot(states.last));
    });

    test('ID 토큰이 없으면 브라우저를 보내지 않고 로그아웃 요청도 남기지 않으며 토큰은 지운다', () async {
      final session = await start(stored: tokens(const Duration(minutes: 5)));

      expect(await session.signOut(), isFalse);

      expect(redirects, isEmpty);
      expect(tab.values, isEmpty);
      expect(server.revokeForms.single['token'], 'rt-1');
      expect(session.hasSession, isFalse);
      expect(await _stored(), isNull);
    });

    for (final (label, idToken) in [
      ('sid 클레임이 없으면', JWT({'sub': 'member-1'}).sign(SecretKey('test-only'))),
      (
        'sid 클레임이 비었으면',
        JWT({'sub': 'member-1', 'sid': ''}).sign(SecretKey('test-only')),
      ),
      (
        'sid 클레임이 문자열이 아니면',
        JWT({'sub': 'member-1', 'sid': 7}).sign(SecretKey('test-only')),
      ),
      ('ID 토큰이 JWT가 아니면', 'not-a-jwt'),
    ]) {
      test(
        '$label 브라우저를 보내지 않고 로그아웃 요청도 남기지 않으며, 폐기와 로그인 세션 끝내기는 하고 토큰은 지운다',
        () async {
          final browser = _BrowserSession();
          final session = await start(
            stored: tokens(const Duration(minutes: 5), id: idToken),
            browser: browser,
          );

          expect(await session.signOut(returnTo: '/meetings/abc'), isFalse);

          expect(redirects, isEmpty);
          expect(tab.values, isEmpty);
          expect(server.revokeForms.single['token'], 'rt-1');
          expect(browser.requests, hasLength(2));
          expect(session.hasSession, isFalse);
          expect(await _stored(), isNull);
        },
      );
    }

    test('폐기 요청과 로그인 세션 끝내기가 닿지 않아도 브라우저를 로그아웃 주소로 보낸다', () async {
      final session = await start(
        stored: tokens(const Duration(minutes: 5), id: _idToken),
        browser: _BrowserSession()..unreachable = true,
      );
      server.revokeFails = true;

      expect(await session.signOut(), isTrue);

      expect(redirects.single.path, '/oauth2/sessions/logout');
      expect(await _stored(), isNull);
    });

    test('브라우저를 보내지 못하면 false이고 남긴 로그아웃 요청을 지우며 토큰은 지운 채다', () async {
      final session = await start(
        stored: tokens(const Duration(minutes: 5), id: _idToken),
        redirect: (_) async => throw StateError('blocked'),
      );

      expect(await session.signOut(), isFalse);

      expect(tab.values, isEmpty);
      expect(session.hasSession, isFalse);
      expect(await _stored(), isNull);
    });

    test('로그아웃 요청을 남기지 못하면 브라우저를 보내지 않고 false다', () async {
      final session = await start(
        stored: tokens(const Duration(minutes: 5), id: _idToken),
        tabStorage: _BlockedTabStorage(),
      );

      expect(await session.signOut(), isFalse);

      expect(redirects, isEmpty);
      expect(await _stored(), isNull);
    });

    test('로그아웃을 두 번 하면 로그아웃 주소로는 한 번만 보낸다', () async {
      final session = await start(
        stored: tokens(const Duration(minutes: 5), id: _idToken),
      );

      final results = await Future.wait([session.signOut(), session.signOut()]);

      expect(results, [isTrue, isFalse]);
      expect(redirects, hasLength(1));
      expect(await _stored(), isNull);
    });

    test('돌아갈 위치는 받은 값 그대로 남긴다(열 곳은 돌아온 뒤에 정한다)', () async {
      final session = await start(
        stored: tokens(const Duration(minutes: 5), id: _idToken),
      );

      await session.signOut(returnTo: 'https://other.example.com/');

      expect(pending()['return_to'], 'https://other.example.com/');
    });

    group('돌아온 뒤', () {
      /// 로그아웃해 브라우저를 보내고, 페이지가 새로 뜬 것처럼 세션을 새로 만든다. 보낸 state를 돌려준다
      Future<(OAuthSession, String)> leave({
        String returnTo = '/meetings/abc',
      }) async {
        final session = await start(
          stored: tokens(const Duration(minutes: 5), id: _idToken),
        );
        await session.signOut(returnTo: returnTo);
        return (await start(), redirects.single.queryParameters['state']!);
      }

      Matcher signedOut(String returnTo) =>
          isA<OAuthSignedOut>().having((r) => r.returnTo, 'returnTo', returnTo);

      test('state가 맞게 돌아오면 남긴 위치를 열고 코드를 보내지 않는다', () async {
        final (session, state) = await leave();

        final result = await session.completeSignIn(
          _redirect.replace(queryParameters: {'state': state}),
        );

        expect(result, signedOut('/meetings/abc'));
        expect(server.tokenForms, isEmpty);
        expect(tab.values, isEmpty);
      });

      test('state가 맞으면 모르는 매개변수가 붙어도 남긴 위치를 연다', () async {
        final (session, state) = await leave();

        final result = await session.completeSignIn(
          _redirect.replace(queryParameters: {'state': state, 'x': '1'}),
        );

        expect(result, signedOut('/meetings/abc'));
      });

      for (final (label, query) in [
        ('state가 없으면', <String, String>{}),
        ('state가 다르면', {'state': 'other'}),
        ('state가 비었으면', {'state': ''}),
      ]) {
        test('$label 로그아웃을 마쳤다고 보지 않고 첫 화면을 연다', () async {
          final (session, _) = await leave();

          final result = await session.completeSignIn(
            _redirect.replace(queryParameters: query),
          );

          expect(result, signedOut('/'));
          expect(tab.values, isEmpty, reason: '로그아웃 요청은 한 번만 쓴다');
        });
      }

      test('state가 두 번 오면 로그아웃을 마쳤다고 보지 않는다', () async {
        final (session, state) = await leave();

        final result = await session.completeSignIn(
          Uri.parse('$_redirect?state=$state&state=$state'),
        );

        expect(result, signedOut('/'));
      });

      test('state가 맞아도 error가 붙어 오면 로그아웃을 마쳤다고 보지 않고 첫 화면을 연다', () async {
        final (session, state) = await leave();

        final result = await session.completeSignIn(
          _redirect.replace(
            queryParameters: {'state': state, 'error': 'server_error'},
          ),
        );

        expect(result, signedOut('/'));
      });

      test('어느 경우든 돌아온 탭에 남은 토큰은 지운다', () async {
        for (final query in [
          (String state) => {'state': state},
          (String _) => {'state': 'other'},
        ]) {
          final (_, state) = await leave();
          redirects.clear();
          await _otherTabSaves(tokens(const Duration(minutes: 5)));
          final session = await start();

          await session.completeSignIn(
            _redirect.replace(queryParameters: query(state)),
          );

          expect(session.hasSession, isFalse);
          expect(await _stored(), isNull);
        }
      });

      test('같은 주소로 다시 돌아오면 남은 요청이 없어 로그인 콜백으로 읽고 코드를 보내지 않는다', () async {
        final (session, state) = await leave();
        final back = _redirect.replace(queryParameters: {'state': state});
        await session.completeSignIn(back);

        final again = await session.completeSignIn(back);

        expect(
          again,
          isA<OAuthSignInFailed>()
              .having((r) => r.reason, 'reason', OAuthSignInFailure.restart)
              .having((r) => r.returnTo, 'returnTo', '/'),
        );
        expect(server.tokenForms, isEmpty);
      });
    });
  });

  group('토큰 꺼내기와 되돌리기', () {
    test('토큰을 꺼내면 폐기하지 않고 돌려주며 저장소를 비우고 세션이 없어진다', () async {
      final stored = tokens(const Duration(minutes: 5));
      final session = await start(stored: stored);

      final taken = await session.detach();

      expect(taken?.refreshToken, 'rt-1');
      expect(session.hasSession, isFalse);
      expect(session.accessToken, isNull);
      expect(await _stored(), isNull);
      expect(server.revokeForms, isEmpty);
      expect(await session.freshAccessToken(), isNull);
      expect(session.endReason, isNull);
    });

    test('갱신하는 중에 토큰을 꺼내면 갱신이 끝나기를 기다려 새 토큰을 꺼내고 그 토큰은 폐기하지 않는다', () async {
      final session = await start(stored: tokens(Duration.zero));
      final release = Completer<void>();
      server.hold = release.future;
      final refreshing = session.freshAccessToken();
      await _settle();

      final taking = session.detach();
      release.complete();
      final taken = await taking;

      expect(await refreshing, server.lastIssued!.accessToken);
      expect(taken?.refreshToken, server.lastIssued!.refreshToken);
      expect(server.revokeForms, isEmpty);
      expect(await _stored(), isNull);
    });

    test('꺼내 둔 토큰을 되돌리면 그 토큰으로 세션을 이어 가고 저장한다', () async {
      final session = await start(stored: tokens(const Duration(minutes: 5)));
      final taken = (await session.detach())!;

      await session.adopt(taken);

      expect(session.hasSession, isTrue);
      expect(session.accessToken, taken.accessToken);
      expect((await _stored())?.refreshToken, 'rt-1');
      expect(await session.freshAccessToken(), taken.accessToken);
    });

    test('지금 액세스 토큰은 만료되었어도 그대로 읽힌다', () async {
      final stored = tokens(const Duration(minutes: -5));
      final session = await start(stored: stored);

      expect(session.accessToken, stored.accessToken);
    });
  });
}
