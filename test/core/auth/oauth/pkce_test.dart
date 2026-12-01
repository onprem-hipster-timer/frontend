import 'package:flutter_test/flutter_test.dart';
import 'package:momeet/core/auth/oauth/pkce.dart';

void main() {
  final unreserved = RegExp(r'^[A-Za-z0-9\-._~]+$');

  group('code_challenge', () {
    test('RFC 7636 부록 B의 verifier를 넣으면 부록의 challenge가 나온다', () {
      expect(
        codeChallengeOf('dBjftJeZ4CVP-mB92K27uhbUJU1p1r_wW1gFWFOEjXk'),
        'E9Melhoa2OwvFrEMTJguCHaoeK1t8URWbuGJSstw-cM',
      );
    });

    test('challenge에는 base64 패딩과 +, /가 없다', () {
      for (var i = 0; i < 50; i++) {
        final challenge = codeChallengeOf(generateCodeVerifier());
        expect(challenge, hasLength(43));
        expect(challenge, matches(RegExp(r'^[A-Za-z0-9\-_]+$')));
      }
    });
  });

  group('code_verifier', () {
    test('43~128자이고 unreserved 문자만 쓴다', () {
      for (var i = 0; i < 50; i++) {
        final verifier = generateCodeVerifier();
        expect(verifier.length, inInclusiveRange(43, 128));
        expect(verifier, matches(unreserved));
      }
    });

    test('두 번 만들면 서로 다르다', () {
      expect(generateCodeVerifier(), isNot(generateCodeVerifier()));
    });
  });

  group('state', () {
    test('unreserved 문자로 된 값이고 두 번 만들면 서로 다르다', () {
      final a = generateState();
      final b = generateState();
      expect(a, matches(unreserved));
      expect(a.length, greaterThanOrEqualTo(32));
      expect(a, isNot(b));
    });
  });
}
