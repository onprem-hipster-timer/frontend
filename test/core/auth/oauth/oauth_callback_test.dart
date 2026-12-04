import 'package:flutter_test/flutter_test.dart';
import 'package:momeet/core/auth/oauth/oauth_callback.dart';
import 'package:momeet/core/auth/oauth/pending_authorization.dart';

const _pending = PendingAuthorization(
  state: 'state-1',
  codeVerifier: 'verifier-1',
  returnTo: '/meetings/abc',
);

Uri _callback(String query) =>
    Uri.parse('https://app.example.com/oauth/callback?$query');

Matcher _failed(
  OAuthCallbackFailure reason, {
  String? error,
  String? returnTo,
}) => isA<OAuthCallbackFailed>()
    .having((f) => f.reason, 'reason', reason)
    .having((f) => f.error, 'error', error)
    .having((f) => f.returnTo, 'returnTo', returnTo);

void main() {
  test('code와 맞는 state로 돌아오면 code·verifier·돌아갈 위치를 돌려준다', () {
    final result = readOAuthCallback(
      _callback('code=code-1&state=state-1&scope=openid+offline_access'),
      _pending,
    );

    expect(
      result,
      isA<OAuthCallbackCode>()
          .having((r) => r.code, 'code', 'code-1')
          .having((r) => r.codeVerifier, 'codeVerifier', 'verifier-1')
          .having((r) => r.returnTo, 'returnTo', '/meetings/abc'),
    );
  });

  test('주소 끝에 해시 라우트가 붙어도 쿼리의 code를 읽는다', () {
    final result = readOAuthCallback(
      Uri.parse(
        'https://app.example.com/oauth/callback?code=code-1&state=state-1#/',
      ),
      _pending,
    );

    expect(result, isA<OAuthCallbackCode>());
  });

  test('퍼센트 인코딩된 state는 풀어서 남긴 값과 맞춘다', () {
    const pending = PendingAuthorization(
      state: 'a~b',
      codeVerifier: 'verifier-1',
      returnTo: '/todo?tab=1',
    );

    final result = readOAuthCallback(
      _callback('code=code-1&state=a%7Eb'),
      pending,
    );

    expect(
      result,
      isA<OAuthCallbackCode>().having(
        (r) => r.returnTo,
        'returnTo',
        '/todo?tab=1',
      ),
    );
  });

  test('모르는 쿼리가 더 붙어도 code를 읽는다', () {
    final result = readOAuthCallback(
      _callback('code=code-1&state=state-1&iss=https%3A%2F%2Fauth&x=1'),
      _pending,
    );

    expect(result, isA<OAuthCallbackCode>());
  });

  group('state가 남긴 값과 다르면 code가 있어도 멈춘다', () {
    final cases = {
      '다른 state': 'code=code-1&state=state-2',
      'state 없음': 'code=code-1',
      '빈 state': 'code=code-1&state=',
      'state가 두 번(하나는 맞음)': 'code=code-1&state=state-1&state=state-2',
      'error와 다른 state': 'error=access_denied&state=state-2',
    };
    cases.forEach((name, query) {
      test(name, () {
        expect(
          readOAuthCallback(_callback(query), _pending),
          _failed(OAuthCallbackFailure.stateMismatch),
        );
      });
    });
  });

  test('남긴 로그인 요청이 없으면 code가 있어도 멈춘다', () {
    expect(
      readOAuthCallback(_callback('code=code-1&state=state-1'), null),
      _failed(OAuthCallbackFailure.noPendingAuthorization),
    );
  });

  test('남긴 요청이 로그아웃 요청이면 state가 맞는 code가 와도 멈춘다', () {
    expect(
      readOAuthCallback(
        _callback('code=code-1&state=state-1'),
        const PendingAuthorization.signOut(state: 'state-1', returnTo: '/'),
      ),
      _failed(OAuthCallbackFailure.noPendingAuthorization),
    );
  });

  test('error=access_denied면 거부로 돌려주고 돌아갈 위치를 함께 준다', () {
    expect(
      readOAuthCallback(
        _callback('error=access_denied&error_description=denied&state=state-1'),
        _pending,
      ),
      _failed(
        OAuthCallbackFailure.accessDenied,
        error: 'access_denied',
        returnTo: '/meetings/abc',
      ),
    );
  });

  test('그 밖의 error면 그 코드와 함께 오류로 돌려준다', () {
    expect(
      readOAuthCallback(
        _callback('error=invalid_request&error_description=x&state=state-1'),
        _pending,
      ),
      _failed(
        OAuthCallbackFailure.otherError,
        error: 'invalid_request',
        returnTo: '/meetings/abc',
      ),
    );
  });

  test('error와 code가 함께 오면 error를 따른다', () {
    expect(
      readOAuthCallback(
        _callback('error=server_error&code=code-1&state=state-1'),
        _pending,
      ),
      _failed(
        OAuthCallbackFailure.otherError,
        error: 'server_error',
        returnTo: '/meetings/abc',
      ),
    );
  });

  group('state는 맞지만 code를 하나로 읽을 수 없으면 잘못된 콜백이다', () {
    final cases = {
      'code 없음': 'state=state-1',
      '빈 code': 'code=&state=state-1',
      'code가 두 번': 'code=a&code=b&state=state-1',
      'error가 두 번': 'error=access_denied&error=x&state=state-1',
    };
    cases.forEach((name, query) {
      test(name, () {
        expect(
          readOAuthCallback(_callback(query), _pending),
          _failed(OAuthCallbackFailure.malformed, returnTo: '/meetings/abc'),
        );
      });
    });
  });
}
