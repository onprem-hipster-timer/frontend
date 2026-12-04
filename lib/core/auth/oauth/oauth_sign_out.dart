part of 'oauth_session.dart';

/// 로그아웃. 토큰을 폐기·삭제한 뒤 인증 서버의 로그아웃 주소를 거쳐 콜백 주소로 돌아온다
extension OAuthSignOut on OAuthSession {
  /// 로그아웃. 리프레시 토큰을 폐기하고 저장소를 비우며, 이 브라우저의 인증 서버 로그인 세션도 끝낸다(웹).
  /// 폐기나 세션 끝내기가 실패해도 예외 없이 끝난다.
  ///
  /// 다른 탭이 갱신 중이면 끝나기를 기다렸다가 저장소의 최신 리프레시 토큰까지 폐기한다.
  /// 그다음 [leaveSignedOut]으로 브라우저를 인증 서버의 로그아웃 주소로 보내고, 보냈으면 true다.
  Future<bool> signOut({String returnTo = '/'}) async {
    final idToken = _tokens?.idToken;
    final mine = _tokens?.refreshToken;
    _generation++;
    _tokens = null;
    _endReason = null;
    await Future.wait([
      _lock.run(() async {
        await _store.load();
        final stored = _store.tokens?.refreshToken;
        for (final token in {?mine, ?stored}) {
          // 저장소에 남은 오래된 값(이 탭이 이미 낸 토큰)은 폐기하지 않아도 쓸 수 없다
          if (token != mine && _spent.contains(token)) continue;
          await _client.revoke(token);
        }
        _spent.clear();
        _persisted = true;
        await _store.clear();
      }),
      _client.endBrowserSession(),
    ]);
    return leaveSignedOut(idToken, returnTo: returnTo);
  }

  /// 로그아웃 요청을 탭에 남기고 브라우저를 인증 서버의 로그아웃 주소로 보낸다. 인증 서버는 이 브라우저에서 기억한
  /// 로그인을 지우고 콜백 주소로 돌려보내며, 돌아오면 [completeSignIn]이 [returnTo]를 연다.
  ///
  /// [idToken]이 없거나 `sid` 클레임이 없거나, 요청을 남기지 못했거나, 보내지 못했으면 보내지 않고 false다.
  /// 토큰은 부르는 쪽이 이미 지웠다.
  Future<bool> leaveSignedOut(
    String? idToken, {
    required String returnTo,
  }) async {
    if (idToken == null || !_hasSid(idToken)) return false;
    final state = generateState();
    try {
      _pending.save(
        PendingAuthorization.signOut(state: state, returnTo: returnTo),
      );
      await _redirect(
        _client.logoutUri(
          idToken: idToken,
          postLogoutRedirectUri: _redirectUri,
          state: state,
        ),
      );
      return true;
    } catch (_) {
      _pending.take();
      return false;
    }
  }

  /// 로그아웃 요청에서 돌아온 콜백 [callback]을 처리한다. 결과와 상관없이 이 탭의 토큰을 지운다
  Future<OAuthSignedOut> _completeSignOut(
    Uri callback, {
    required String state,
    required String returnTo,
  }) async {
    _generation++;
    _tokens = null;
    _persisted = true;
    await _store.clear();
    final params = callback.queryParametersAll;
    final done =
        params['state']?.singleOrNull == state && !params.containsKey('error');
    return OAuthSignedOut(done ? returnTo : '/');
  }
}

/// 인증 서버의 로그아웃 엔드포인트는 `sid` 클레임이 없는 ID 토큰을 받지 않는다. 서명은 검증하지 않고 읽는다
bool _hasSid(String idToken) {
  final payload = JWT.tryDecode(idToken)?.payload;
  return payload is Map && payload['sid'] is String && payload['sid'] != '';
}
