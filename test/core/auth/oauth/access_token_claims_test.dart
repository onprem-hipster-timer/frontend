import 'package:dart_jsonwebtoken/dart_jsonwebtoken.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momeet/core/auth/oauth/access_token_claims.dart';

/// 앱은 서명을 검증하지 않으므로 테스트 키로 서명한다
String _jwt(Map<String, Object?> payload) =>
    JWT(payload).sign(SecretKey('test-only'), noIssueAt: true);

const _exp = 1893456000; // 2030-01-01T00:00:00Z

void main() {
  test('회원 토큰을 읽으면 계정 클레임과 만료 시각이 나온다', () {
    final claims = AccessTokenClaims.tryParse(
      _jwt({
        'iss': 'https://auth.example.com/',
        'sub': 'member-1',
        'aud': ['api'],
        'client_id': 'app',
        'scp': ['openid', 'offline_access'],
        'schema_id': 'default',
        'email': 'user@example.com',
        'email_verified': true,
        'name': '민수',
        'exp': _exp,
        'iat': _exp - 600,
      }),
    );

    expect(claims, isNotNull);
    expect(claims!.sub, 'member-1');
    expect(claims.schemaId, 'default');
    expect(claims.email, 'user@example.com');
    expect(claims.emailVerified, isTrue);
    expect(claims.name, '민수');
    expect(claims.expiresAt, DateTime.utc(2030));
  });

  test('게스트 토큰을 읽으면 이메일 없이 게스트 스키마와 미인증이 나온다', () {
    final claims = AccessTokenClaims.tryParse(
      _jwt({
        'sub': 'guest-1',
        'schema_id': 'guest',
        'email_verified': false,
        'name': '손님',
        'exp': _exp,
      }),
    );

    expect(claims!.schemaId, 'guest');
    expect(claims.email, isNull);
    expect(claims.emailVerified, isFalse);
    expect(claims.name, '손님');
  });

  test('선택 클레임이 모두 빠진 토큰은 이메일·이름 없음, 미인증으로 읽는다', () {
    final claims = AccessTokenClaims.tryParse(
      _jwt({'sub': 'member-2', 'schema_id': 'default', 'exp': _exp}),
    );

    expect(claims!.sub, 'member-2');
    expect(claims.email, isNull);
    expect(claims.name, isNull);
    expect(claims.emailVerified, isFalse);
  });

  test('선택 클레임의 형식이 다르면 없는 것으로 읽는다', () {
    final claims = AccessTokenClaims.tryParse(
      _jwt({
        'sub': 'member-3',
        'schema_id': 'default',
        'exp': _exp,
        'email': 5,
        'name': ['x'],
        'email_verified': 'true',
      }),
    );

    expect(claims!.email, isNull);
    expect(claims.name, isNull);
    expect(claims.emailVerified, isFalse);
  });

  test('소수인 exp도 초 단위 만료 시각으로 읽는다', () {
    final claims = AccessTokenClaims.tryParse(
      _jwt({'sub': 's', 'schema_id': 'default', 'exp': _exp + 0.0}),
    );

    expect(claims!.expiresAt, DateTime.utc(2030));
  });

  group('읽을 수 없는 토큰은 null이다', () {
    final cases = {
      'JWT가 아닌 문자열': 'not-a-jwt',
      '빈 문자열': '',
      'exp 없음': _jwt({'sub': 's', 'schema_id': 'default'}),
      'exp가 문자열': _jwt({'sub': 's', 'schema_id': 'default', 'exp': '1'}),
      'sub 없음': _jwt({'schema_id': 'default', 'exp': _exp}),
      'schema_id 없음': _jwt({'sub': 's', 'exp': _exp}),
      '빈 sub': _jwt({'sub': '', 'schema_id': 'default', 'exp': _exp}),
      '빈 schema_id': _jwt({'sub': 's', 'schema_id': '', 'exp': _exp}),
      '본문이 객체가 아님': JWT('text').sign(SecretKey('test-only')),
    };
    cases.forEach((name, token) {
      test(name, () => expect(AccessTokenClaims.tryParse(token), isNull));
    });
  });
}
