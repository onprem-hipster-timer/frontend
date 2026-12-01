// PKCE(RFC 7636) 값과 인가 요청의 state

import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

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

/// [verifier]의 S256 code_challenge (SHA-256을 패딩 없는 base64url로)
String codeChallengeOf(String verifier) => base64Url
    .encode(sha256.convert(ascii.encode(verifier)).bytes)
    .replaceAll('=', '');
