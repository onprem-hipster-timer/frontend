// 인증 서버가 redirect_uri로 돌려보낸 콜백 주소 읽기

import 'package:momeet/core/auth/oauth/pending_authorization.dart';

/// 콜백을 읽은 결과
sealed class OAuthCallbackResult {
  const OAuthCallbackResult();
}

/// 토큰으로 바꿀 code를 받았다
final class OAuthCallbackCode extends OAuthCallbackResult {
  const OAuthCallbackCode({
    required this.code,
    required this.codeVerifier,
    required this.returnTo,
  });

  final String code;
  final String codeVerifier;
  final String returnTo;
}

final class OAuthCallbackFailed extends OAuthCallbackResult {
  const OAuthCallbackFailed(this.reason, {this.error, this.returnTo});

  final OAuthCallbackFailure reason;

  /// 인증 서버가 보낸 `error` 코드
  final String? error;

  /// state가 맞았을 때만 남긴 로그인 요청의 돌아갈 위치
  final String? returnTo;
}

enum OAuthCallbackFailure {
  /// 이 탭이 남긴 로그인 요청이 없다(로그아웃 요청만 있는 경우 포함)
  noPendingAuthorization,

  /// state가 남긴 값과 다르다
  stateMismatch,

  /// `error=access_denied`. 사용자가 거부했거나 계정이 삭제·비활성화되었다
  accessDenied,

  /// 그 밖의 `error`
  otherError,

  /// state는 맞지만 code나 error를 하나로 읽을 수 없다
  malformed,
}

/// [callback]의 쿼리를 [pending]과 맞춰 읽는다. [pending]은 콜백 결과와 상관없이 먼저 꺼내 둔 값이다.
///
/// state가 남긴 값과 다르면 다른 쿼리는 보지 않는다.
OAuthCallbackResult readOAuthCallback(
  Uri callback,
  PendingAuthorization? pending,
) {
  final codeVerifier = pending?.codeVerifier;
  if (pending == null || codeVerifier == null) {
    return const OAuthCallbackFailed(
      OAuthCallbackFailure.noPendingAuthorization,
    );
  }
  final params = callback.queryParametersAll;
  // 이름이 정확히 한 번 나온 값만 읽는다
  String? single(String name) {
    final values = params[name];
    return values != null && values.length == 1 && values.single.isNotEmpty
        ? values.single
        : null;
  }

  if (single('state') != pending.state) {
    return const OAuthCallbackFailed(OAuthCallbackFailure.stateMismatch);
  }
  final returnTo = pending.returnTo;
  if (params.containsKey('error')) {
    final error = single('error');
    return OAuthCallbackFailed(
      switch (error) {
        null => OAuthCallbackFailure.malformed,
        'access_denied' => OAuthCallbackFailure.accessDenied,
        _ => OAuthCallbackFailure.otherError,
      },
      error: error,
      returnTo: returnTo,
    );
  }
  final code = single('code');
  if (code == null) {
    return OAuthCallbackFailed(
      OAuthCallbackFailure.malformed,
      returnTo: returnTo,
    );
  }
  return OAuthCallbackCode(
    code: code,
    codeVerifier: codeVerifier,
    returnTo: returnTo,
  );
}
