// 인증 서버 클라이언트 테스트. 요청 모양은 auth/docs/integrate/client.md를 따른다.

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momeet/core/auth/oauth/oauth_client.dart';
import 'package:momeet/core/providers/browser_provider.dart';

class _FakeAuthServer implements HttpClientAdapter {
  final requests = <RequestOptions>[];

  /// 요청마다 실제로 보낸 본문(바이트를 글자로)
  final bodies = <String>[];
  Future<ResponseBody> Function(RequestOptions options) respond = (_) async =>
      _json(200, _tokenBody);

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    final bytes = requestStream == null
        ? <int>[]
        : (await requestStream.toList()).expand((b) => b).toList();
    bodies.add(utf8.decode(bytes));
    return respond(options);
  }

  @override
  void close({bool force = false}) {}
}

const _tokenBody = {
  'access_token': 'at-1',
  'id_token': 'id-1',
  'refresh_token': 'rt-1',
  'expires_in': 599,
  'scope': 'openid offline_access',
  'token_type': 'bearer',
};

ResponseBody _json(int status, Map<String, Object?> body) =>
    ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );

ResponseBody _oauthError(int status, String error) =>
    _json(status, {'error': error, 'error_description': 'desc'});

final _redirect = Uri.parse('https://app.example.com/oauth/callback');

void main() {
  late _FakeAuthServer server;
  late OAuthClient client;

  setUp(() {
    server = _FakeAuthServer();
    final dio = createOAuthDio('https://auth.example.com')
      ..httpClientAdapter = server;
    client = OAuthClient(dio, clientId: 'app-web', audience: 'momeet-api');
  });

  /// 보낸 요청 본문을 form으로 읽은 값
  Map<String, String> sentForm() => Uri.splitQueryString(server.bodies.single);

  void expectFormWithoutAuthorization() {
    final request = server.requests.single;
    expect(request.method, 'POST');
    expect(request.contentType, Headers.formUrlEncodedContentType);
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
        codeChallenge: 'challenge-1',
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
        'state': ['state-1'],
        'code_challenge': ['challenge-1'],
        'code_challenge_method': ['S256'],
      });
    });

    test('scope의 공백과 redirect_uri의 :·/는 인코딩해 주소 한 줄에 담는다', () {
      final uri = client.authorizationUri(
        redirectUri: _redirect,
        state: 's',
        codeChallenge: 'c',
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
        codeChallenge: 'challenge-1',
        extraParameters: {'guest_meeting': 'abc'},
      );

      expect(uri.queryParametersAll['guest_meeting'], ['abc']);
      expect(uri.queryParametersAll['state'], ['state-1']);
    });

    test('덧붙일 매개변수가 계약의 이름과 같으면 계약의 값만 남는다', () {
      final uri = client.authorizationUri(
        redirectUri: _redirect,
        state: 'state-1',
        codeChallenge: 'challenge-1',
        extraParameters: {
          'client_id': 'other',
          'response_type': 'token',
          'redirect_uri': 'https://other.example.com/cb',
          'scope': 'openid',
          'audience': 'other-api',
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
        'state': ['state-1'],
        'code_challenge': ['challenge-1'],
        'code_challenge_method': ['S256'],
      });
    });
  });

  group('코드 교환', () {
    test('/oauth2/token에 계약의 form 필드만 Authorization 없이 보낸다', () async {
      await client.exchangeCode(
        code: 'code-1',
        codeVerifier: 'verifier-1',
        redirectUri: _redirect,
      );

      expect(
        server.requests.single.uri.toString(),
        'https://auth.example.com/oauth2/token',
      );
      expectFormWithoutAuthorization();
      expect(sentForm(), {
        'grant_type': 'authorization_code',
        'client_id': 'app-web',
        'redirect_uri': 'https://app.example.com/oauth/callback',
        'code': 'code-1',
        'code_verifier': 'verifier-1',
      });
    });

    test('200이면 액세스 토큰과 리프레시 토큰을 돌려준다', () async {
      final result = await client.exchangeCode(
        code: 'code-1',
        codeVerifier: 'verifier-1',
        redirectUri: _redirect,
      );

      expect(result, isA<OAuthTokensIssued>());
      final tokens = (result as OAuthTokensIssued).tokens;
      expect(tokens.accessToken, 'at-1');
      expect(tokens.refreshToken, 'rt-1');
    });

    test('400 invalid_grant(코드 만료·재사용)이면 거절로 돌려준다', () async {
      server.respond = (_) async => _oauthError(400, 'invalid_grant');

      final result = await client.exchangeCode(
        code: 'code-1',
        codeVerifier: 'verifier-1',
        redirectUri: _redirect,
      );

      expect(
        result,
        isA<OAuthTokensRejected>().having(
          (r) => r.reason,
          'reason',
          OAuthRejection.invalidGrant,
        ),
      );
    });
  });

  group('토큰 갱신', () {
    test(
      '/oauth2/token에 refresh_token grant의 form 필드만 Authorization 없이 보낸다',
      () async {
        await client.refresh('rt-old');

        expect(server.requests.single.uri.path, '/oauth2/token');
        expectFormWithoutAuthorization();
        expect(sentForm(), {
          'grant_type': 'refresh_token',
          'client_id': 'app-web',
          'refresh_token': 'rt-old',
        });
      },
    );

    test('200이면 새로 발급된 토큰 한 벌을 돌려준다', () async {
      server.respond = (_) async => _json(200, {
        ..._tokenBody,
        'access_token': 'at-2',
        'refresh_token': 'rt-2',
      });

      final result = await client.refresh('rt-1');

      final tokens = (result as OAuthTokensIssued).tokens;
      expect(tokens.accessToken, 'at-2');
      expect(tokens.refreshToken, 'rt-2');
    });

    test('400 invalid_grant이면 토큰을 지울 거절(invalidGrant)이다', () async {
      server.respond = (_) async => _oauthError(400, 'invalid_grant');

      final result = await client.refresh('rt-1');

      expect(
        result,
        isA<OAuthTokensRejected>().having(
          (r) => r.reason,
          'reason',
          OAuthRejection.invalidGrant,
        ),
      );
    });

    test('403 access_denied이면 토큰을 지울 거절(accessDenied)이다', () async {
      server.respond = (_) async => _oauthError(403, 'access_denied');

      final result = await client.refresh('rt-1');

      expect(
        result,
        isA<OAuthTokensRejected>().having(
          (r) => r.reason,
          'reason',
          OAuthRejection.accessDenied,
        ),
      );
    });

    group('토큰을 지우지 않는 일시적 실패', () {
      final responses = <String, Future<ResponseBody> Function(RequestOptions)>{
        '500 server_error': (_) async => _oauthError(500, 'server_error'),
        '503 본문 없음': (_) async => ResponseBody.fromString('', 503),
        '400 invalid_request(다른 오류 코드)': (_) async =>
            _oauthError(400, 'invalid_request'),
        '401 invalid_client': (_) async => _oauthError(401, 'invalid_client'),
        '400 본문에 error 없음': (_) async => _json(400, {}),
        '200인데 refresh_token 없음': (_) async =>
            _json(200, {'access_token': 'at-2'}),
        '200인데 토큰이 빈 문자열': (_) async =>
            _json(200, {'access_token': '', 'refresh_token': ''}),
        '200인데 토큰이 문자열이 아님': (_) async => _json(200, {
          'access_token': 1,
          'refresh_token': ['x'],
        }),
        '500 본문의 error가 access_denied': (_) async =>
            _oauthError(500, 'access_denied'),
        '400 본문의 error가 문자열이 아님': (_) async => _json(400, {
          'error': {'id': 'invalid_grant'},
        }),
        '200인데 JSON이 아님': (_) async => ResponseBody.fromString(
          '<html></html>',
          200,
          headers: {
            Headers.contentTypeHeader: ['text/html'],
          },
        ),
        '응답 시간 초과': (options) async => throw DioException.receiveTimeout(
          timeout: const Duration(seconds: 10),
          requestOptions: options,
        ),
        '연결 시간 초과': (options) async => throw DioException.connectionTimeout(
          timeout: const Duration(seconds: 10),
          requestOptions: options,
        ),
        '네트워크 없음': (_) async =>
            throw const SocketException('Failed host lookup'),
      };
      responses.forEach((name, respond) {
        test(name, () async {
          server.respond = respond;

          final result = await client.refresh('rt-1');

          expect(result, isA<OAuthTemporaryFailure>());
        });
      });
    });
  });

  group('토큰 폐기', () {
    test('/oauth2/revoke에 client_id와 리프레시 토큰을 form으로 보낸다', () async {
      server.respond = (_) async => ResponseBody.fromString('', 200);

      await client.revoke('rt-1');

      expect(server.requests.single.uri.path, '/oauth2/revoke');
      expectFormWithoutAuthorization();
      expect(sentForm(), {'client_id': 'app-web', 'token': 'rt-1'});
    });

    test('서버가 실패하거나 닿지 않아도 예외 없이 끝난다', () async {
      server.respond = (_) async => _oauthError(500, 'server_error');
      await expectLater(client.revoke('rt-1'), completes);

      server.respond = (_) async =>
          throw const SocketException('Failed host lookup');
      await expectLater(client.revoke('rt-1'), completes);
    });
  });

  test('웹의 redirect_uri는 앱 origin의 /oauth/callback 경로이고 # 조각이 없다', () {
    final container = ProviderContainer(
      overrides: [
        appOriginProvider.overrideWithValue('https://app.example.com'),
      ],
    );
    addTearDown(container.dispose);

    final uri = container.read(oauthRedirectUriProvider);

    expect(uri.toString(), 'https://app.example.com/oauth/callback');
    expect(uri.hasFragment, isFalse);
  });
}
