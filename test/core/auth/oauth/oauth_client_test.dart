// 인증 서버 클라이언트 테스트. 요청 모양은 auth/docs/integrate/client.md를 따른다.

import 'dart:async';
import 'dart:convert';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:momeet/core/auth/oauth/oauth_client.dart';
import 'package:momeet/core/config/app_config.dart';
import 'package:momeet/core/providers/browser_provider.dart';
import 'package:oauth2/oauth2.dart' as oauth2;

const _tokenBody = {
  'access_token': 'at-1',
  'id_token': 'id-1',
  'refresh_token': 'rt-1',
  'expires_in': 599,
  'scope': 'openid offline_access',
  'token_type': 'bearer',
};

http.Response _json(int status, Map<String, Object?> body) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json;charset=UTF-8'},
);

http.Response _oauthError(int status, String error) =>
    _json(status, {'error': error, 'error_description': 'desc'});

final _redirect = Uri.parse('https://app.example.com/oauth/callback');

/// 토큰 엔드포인트가 발급한 토큰 한 벌
oauth2.Credentials _issued({String refresh = 'rt-1'}) => oauth2.Credentials(
  'at-1',
  refreshToken: refresh,
  tokenEndpoint: Uri.parse('https://auth.example.com/oauth2/token'),
  scopes: const ['openid', 'offline_access'],
);

void main() {
  late List<http.Request> requests;
  late Future<http.Response> Function(http.Request request) respond;
  late OAuthClient client;

  setUp(() {
    requests = [];
    respond = (_) async => _json(200, _tokenBody);
    client = OAuthClient(
      MockClient((request) {
        requests.add(request);
        return respond(request);
      }),
      authUrl: 'https://auth.example.com',
      clientId: 'app-web',
      audience: 'momeet-api',
    );
  });

  void expectFormWithoutAuthorization() {
    final request = requests.single;
    expect(request.method, 'POST');
    expect(
      request.headers['content-type'],
      startsWith('application/x-www-form-urlencoded'),
    );
    expect(
      request.headers.keys.map((k) => k.toLowerCase()),
      isNot(contains('authorization')),
    );
  }

  group('인가 요청 주소', () {
    test('인증 서버의 /oauth2/auth에 계약의 매개변수를 모두 담는다', () {
      final uri = client.authorizationUri(
        redirectUri: _redirect,
        state: 'state-1',
        codeVerifier: 'dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk',
      );

      expect(uri.scheme, 'https');
      expect(uri.host, 'auth.example.com');
      expect(uri.path, '/oauth2/auth');
      expect(uri.queryParametersAll, {
        'client_id': ['app-web'],
        'response_type': ['code'],
        'redirect_uri': ['https://app.example.com/oauth/callback'],
        'scope': ['openid offline_access'],
        'audience': ['momeet-api'],
        'prompt': ['login'],
        'state': ['state-1'],
        // RFC 7636 부록 B의 verifier와 challenge
        'code_challenge': ['E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM'],
        'code_challenge_method': ['S256'],
      });
    });

    test('scope의 공백과 redirect_uri의 :·/는 인코딩해 주소 한 줄에 담는다', () {
      final uri = client.authorizationUri(
        redirectUri: _redirect,
        state: 's',
        codeVerifier: 'v' * 43,
      );

      expect(uri.query, isNot(contains(' ')));
      expect(
        uri.query,
        contains(
          'redirect_uri=${Uri.encodeQueryComponent(_redirect.toString())}',
        ),
      );
      expect(uri.query, isNot(contains('redirect_uri=https://')));
    });

    test('덧붙일 매개변수를 주면 계약의 매개변수와 함께 담는다', () {
      final uri = client.authorizationUri(
        redirectUri: _redirect,
        state: 'state-1',
        codeVerifier: 'v' * 43,
        extraParameters: {'guest_meeting': 'abc'},
      );

      expect(uri.queryParametersAll['guest_meeting'], ['abc']);
      expect(uri.queryParametersAll['state'], ['state-1']);
      expect(uri.queryParametersAll['audience'], ['momeet-api']);
      expect(uri.queryParametersAll['prompt'], ['login']);
    });

    test('덧붙일 매개변수가 계약의 이름과 같으면 계약의 값만 남는다', () {
      final uri = client.authorizationUri(
        redirectUri: _redirect,
        state: 'state-1',
        codeVerifier: 'dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk',
        extraParameters: {
          'client_id': 'other',
          'response_type': 'token',
          'redirect_uri': 'https://other.example.com/cb',
          'scope': 'openid',
          'audience': 'other-api',
          'prompt': 'none',
          'state': 'other-state',
          'code_challenge': 'other-challenge',
          'code_challenge_method': 'plain',
        },
      );

      expect(uri.queryParametersAll, {
        'client_id': ['app-web'],
        'response_type': ['code'],
        'redirect_uri': ['https://app.example.com/oauth/callback'],
        'scope': ['openid offline_access'],
        'audience': ['momeet-api'],
        'prompt': ['login'],
        'state': ['state-1'],
        'code_challenge': ['E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM'],
        'code_challenge_method': ['S256'],
      });
    });
  });

  group('코드 교환', () {
    Future<OAuthTokenResult> exchange() => client.exchangeCode(
      code: 'code-1',
      codeVerifier: 'verifier-1',
      redirectUri: _redirect,
    );

    test('/oauth2/token에 계약의 form 필드만 Authorization 없이 보낸다', () async {
      await exchange();

      expect(
        requests.single.url.toString(),
        'https://auth.example.com/oauth2/token',
      );
      expectFormWithoutAuthorization();
      expect(requests.single.bodyFields, {
        'grant_type': 'authorization_code',
        'client_id': 'app-web',
        'redirect_uri': 'https://app.example.com/oauth/callback',
        'code': 'code-1',
        'code_verifier': 'verifier-1',
      });
    });

    test('200이면 액세스 토큰과 리프레시 토큰을 돌려준다', () async {
      final result = await exchange();

      final credentials = (result as OAuthTokensIssued).credentials;
      expect(credentials.accessToken, 'at-1');
      expect(credentials.refreshToken, 'rt-1');
      expect(
        credentials.tokenEndpoint,
        Uri.parse('https://auth.example.com/oauth2/token'),
      );
    });

    test('400 invalid_grant(코드 만료·재사용)이면 거절로 돌려준다', () async {
      respond = (_) async => _oauthError(400, 'invalid_grant');

      expect(
        await exchange(),
        isA<OAuthTokensRejected>().having(
          (r) => r.reason,
          'reason',
          OAuthRejection.invalidGrant,
        ),
      );
    });

    test('503이면 일시적 실패다', () async {
      respond = (_) async => _json(503, {});

      expect(await exchange(), isA<OAuthTemporaryFailure>());
    });
  });

  group('토큰 갱신', () {
    test(
      '/oauth2/token에 refresh_token grant와 client_id를 Authorization 없이 보낸다',
      () async {
        await client.refresh(_issued(refresh: 'rt-old'));

        expect(requests.single.url.path, '/oauth2/token');
        expectFormWithoutAuthorization();
        expect(requests.single.bodyFields, {
          'grant_type': 'refresh_token',
          'client_id': 'app-web',
          'refresh_token': 'rt-old',
          // 처음 받은 scope를 그대로 다시 요청한다
          'scope': 'openid offline_access',
        });
      },
    );

    test('200이면 새로 발급된 토큰 한 벌을 돌려준다', () async {
      respond = (_) async => _json(200, {
        ..._tokenBody,
        'access_token': 'at-2',
        'refresh_token': 'rt-2',
      });

      final result = await client.refresh(_issued());

      final credentials = (result as OAuthTokensIssued).credentials;
      expect(credentials.accessToken, 'at-2');
      expect(credentials.refreshToken, 'rt-2');
    });

    test('400 invalid_grant이면 토큰을 지울 거절(invalidGrant)이다', () async {
      respond = (_) async => _oauthError(400, 'invalid_grant');

      expect(
        await client.refresh(_issued()),
        isA<OAuthTokensRejected>().having(
          (r) => r.reason,
          'reason',
          OAuthRejection.invalidGrant,
        ),
      );
    });

    test('403 access_denied이면 토큰을 지울 거절(accessDenied)이다', () async {
      respond = (_) async => _oauthError(403, 'access_denied');

      expect(
        await client.refresh(_issued()),
        isA<OAuthTokensRejected>().having(
          (r) => r.reason,
          'reason',
          OAuthRejection.accessDenied,
        ),
      );
    });

    group('토큰을 지우지 않는 일시적 실패', () {
      final responses = <String, Future<http.Response> Function(http.Request)>{
        '500 server_error': (_) async => _oauthError(500, 'server_error'),
        '503 본문 없음': (_) async => http.Response('', 503),
        '403인데 본문이 OAuth 오류가 아님': (_) async => http.Response(
          'RBAC: access denied',
          403,
          headers: {'content-type': 'text/plain'},
        ),
        '400 invalid_request(다른 오류 코드)': (_) async =>
            _oauthError(400, 'invalid_request'),
        '401 invalid_client': (_) async => _oauthError(401, 'invalid_client'),
        '400 본문에 error 없음': (_) async => _json(400, {}),
        '200인데 토큰이 빈 문자열': (_) async => _json(200, {
          'access_token': '',
          'refresh_token': '',
          'token_type': 'bearer',
        }),
        '200인데 토큰이 문자열이 아님': (_) async => _json(200, {
          'access_token': 1,
          'refresh_token': ['x'],
          'token_type': 'bearer',
        }),
        '500 본문의 error가 access_denied': (_) async =>
            _oauthError(500, 'access_denied'),
        '400 본문의 error가 문자열이 아님': (_) async => _json(400, {
          'error': {'id': 'invalid_grant'},
        }),
        '200인데 JSON이 아님': (_) async => http.Response(
          '<html></html>',
          200,
          headers: {'content-type': 'text/html'},
        ),
        '네트워크 없음': (request) async =>
            throw http.ClientException('Failed host lookup', request.url),
      };
      responses.forEach((name, response) {
        test(name, () async {
          respond = response;

          expect(await client.refresh(_issued()), isA<OAuthTemporaryFailure>());
        });
      });
    });

    test('갱신 응답에 refresh_token이 없으면 새 액세스 토큰과 지금 리프레시 토큰을 쓴다', () async {
      respond = (_) async =>
          _json(200, {'access_token': 'at-2', 'token_type': 'bearer'});

      final result = await client.refresh(_issued());

      final credentials = (result as OAuthTokensIssued).credentials;
      expect(credentials.accessToken, 'at-2');
      expect(credentials.refreshToken, 'rt-1');
    });

    test('코드 교환 응답에 refresh_token이 없으면 일시적 실패다', () async {
      respond = (_) async =>
          _json(200, {'access_token': 'at-2', 'token_type': 'bearer'});

      final result = await client.exchangeCode(
        code: 'code-1',
        codeVerifier: 'verifier-1',
        redirectUri: _redirect,
      );

      expect(result, isA<OAuthTemporaryFailure>());
    });

    test('응답이 오지 않으면 수신 제한 시간이 지난 뒤 일시적 실패로 끝난다', () {
      fakeAsync((async) {
        respond = (_) => Completer<http.Response>().future;
        OAuthTokenResult? result;
        client.refresh(_issued()).then((r) => result = r);

        async.elapse(AppConfig.receiveTimeout - const Duration(seconds: 1));
        expect(result, isNull);
        async.elapse(const Duration(seconds: 1));
        expect(result, isA<OAuthTemporaryFailure>());
      });
    });
  });

  group('토큰 폐기', () {
    test('/oauth2/revoke에 client_id와 리프레시 토큰을 form으로 보낸다', () async {
      respond = (_) async => http.Response('', 200);

      await client.revoke('rt-1');

      expect(requests.single.url.path, '/oauth2/revoke');
      expectFormWithoutAuthorization();
      expect(requests.single.bodyFields, {
        'client_id': 'app-web',
        'token': 'rt-1',
      });
    });

    test('서버가 실패하거나 닿지 않아도 예외 없이 끝난다', () async {
      respond = (_) async => _oauthError(500, 'server_error');
      await expectLater(client.revoke('rt-1'), completes);

      respond = (request) async =>
          throw http.ClientException('Failed host lookup', request.url);
      await expectLater(client.revoke('rt-1'), completes);
    });
  });

  group('로그아웃 주소', () {
    test(
      '인증 서버의 /oauth2/sessions/logout에 ID 토큰과 돌아올 주소, state만 담고 요청은 보내지 않는다',
      () {
        final uri = client.logoutUri(
          idToken: 'id-1',
          postLogoutRedirectUri: _redirect,
          state: 'state-1',
        );

        expect(uri.scheme, 'https');
        expect(uri.host, 'auth.example.com');
        expect(uri.path, '/oauth2/sessions/logout');
        expect(uri.queryParametersAll, {
          'id_token_hint': ['id-1'],
          'post_logout_redirect_uri': [
            'https://app.example.com/oauth/callback',
          ],
          'state': ['state-1'],
        });
        expect(
          uri.query,
          contains(
            'post_logout_redirect_uri=${Uri.encodeQueryComponent(_redirect.toString())}',
          ),
        );
        expect(requests, isEmpty);
      },
    );
  });

  test('웹의 redirect_uri는 앱 origin의 /oauth/callback 경로이고 # 조각이 없다', () {
    final container = ProviderContainer(
      overrides: [
        isWebProvider.overrideWithValue(true),
        appOriginProvider.overrideWithValue('https://app.example.com'),
      ],
    );
    addTearDown(container.dispose);

    final uri = container.read(oauthRedirectUriProvider);

    expect(uri.toString(), 'https://app.example.com/oauth/callback');
    expect(uri.hasFragment, isFalse);
  });

  test('웹이 아니면 앱 origin을 읽지 않고 redirect_uri를 만든다', () {
    final container = ProviderContainer(
      overrides: [
        isWebProvider.overrideWithValue(false),
        appOriginProvider.overrideWith((ref) => throw StateError('origin이 없다')),
      ],
    );
    addTearDown(container.dispose);

    expect(container.read(oauthRedirectUriProvider).path, '/oauth/callback');
  });
}
