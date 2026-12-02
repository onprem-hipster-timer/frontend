// 인가 요청의 PKCE code_verifier(RFC 7636)와 state. code_challenge는 oauth2 패키지가 verifier로 만든다.
//
// 웹은 인가 요청과 콜백 사이에 페이지가 바뀌어 두 값을 sessionStorage에 남겨야 하는데, 패키지는 만든 verifier를 내보내지 않아 여기서 만든다.

import 'dart:math';

const _unreserved =
    'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~';

final _random = Random.secure();

String _randomUnreserved(int length) => String.fromCharCodes(
  List.generate(
    length,
    (_) => _unreserved.codeUnitAt(_random.nextInt(_unreserved.length)),
  ),
);

/// 64자의 code_verifier (43~128자 범위 안)
String generateCodeVerifier() => _randomUnreserved(64);

/// 인가 요청의 state. 돌아온 콜백이 이 탭이 시작한 로그인인지 확인하는 값이다
String generateState() => _randomUnreserved(32);
