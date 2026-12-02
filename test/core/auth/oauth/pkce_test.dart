import 'package:flutter_test/flutter_test.dart';
import 'package:momeet/core/auth/oauth/pkce.dart';

void main() {
  final unreserved = RegExp(r'^[A-Za-z0-9\-._~]+$');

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
