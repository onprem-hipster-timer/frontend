part of 'auth_provider.dart';

/// 게스트로 들어온 모임을 적어 두는 키. 값은 `<게스트 identity id> <모임 id>`다.
///
/// 액세스 토큰에는 게스트의 모임이 없어서, 로그인을 마칠 때 적어 두고 상태를 정할 때 같은 게스트면 읽는다.
const guestMeetingKey = 'momeet.guest_meeting';

/// 게스트 [guestId]가 모임 [meetingId]에 들어왔다고 적어 둔다
Future<void> rememberGuestMeeting(
  SharedPreferences prefs,
  String guestId,
  String meetingId,
) => prefs.setString(guestMeetingKey, '$guestId $meetingId');

/// 게스트 세션: 회원과 같은 로그인 Flow로 받은 토큰이지만 모임 하나에 속하고 이메일이 없다.
///
/// '안전한 정규 유저로 바꾸기'를 고르면 게스트 토큰을 모임마다 따로 두고([KeptGuestSessionStore]) 폐기하지 않는다.
extension GuestAuth on AuthNotifier {
  /// 게스트 요청이 [status]로 거절됐다(요청 파이프라인이 부른다). 게스트 세션이 아니면 아무것도 하지 않는다.
  ///
  /// - 428: 약관에 다시 동의해야 한다([GuestDenial.consentRequired]). [guestDenialCleared]로 지운다.
  /// - 403: 세션을 한 번 확인한다(동시에 거절돼도 한 번). 세션이 끝났으면 미인증이 되고 그 까닭은
  ///   [AuthEndReason.guestRemoved]이다. 세션이 남았으면 모임이 지금 게스트를 받지 않는 것이다
  ///   ([GuestDenial.notAcceptingGuests]).
  ///
  /// 세션을 확인하지 못하면(인증 서버에 닿지 않음) 그 오류를 던지고 상태는 그대로 둔다.
  Future<void> guestRefused(int status) async {
    if (_status is! AuthGuest) return;
    switch (status) {
      case 428:
        _setGuestDenial(GuestDenial.consentRequired);
      case 403:
        await (_guestCheck ??= _checkDeniedGuest().whenComplete(
          () => _guestCheck = null,
        ));
    }
  }

  /// 게스트 거절을 지운다(약관에 동의했거나 다시 불러올 때)
  void guestDenialCleared() => _setGuestDenial(null);

  Future<void> _checkDeniedGuest() async {
    final token = await refreshAccessToken();
    if (token != null) {
      _setGuestDenial(GuestDenial.notAcceptingGuests);
    } else if (_status is AuthUnauthenticated) {
      _status = const AuthStatus.unauthenticated(
        reason: AuthEndReason.guestRemoved,
      );
    }
  }

  void _setGuestDenial(GuestDenial? denial) {
    final current = _status;
    if (current is AuthGuest && current.denial != denial) {
      _status = current.copyWith(denial: denial);
    }
  }

  /// [claims]로 될 인증 상태. 게스트면 들어온 모임을 이 기기에 적어 둔 값에서 찾고, 회원이면 적어 둔 것을 지운다
  AuthStatus _statusOf(AccessTokenClaims claims, String accessToken) {
    if (claims.schemaId != guestSchemaId) {
      if (_prefs.containsKey(guestMeetingKey)) {
        unawaited(_prefs.remove(guestMeetingKey));
      }
      return AuthStatus.authenticated(
        user: AuthUser(
          id: claims.sub,
          email: claims.email ?? '',
          emailVerified: claims.emailVerified,
          name: claims.name,
        ),
        accessToken: accessToken,
      );
    }
    // 토큰을 새로 받아도 같은 게스트의 거절 까닭은 그대로 둔다
    final current = _status;
    return AuthStatus.guest(
      guest: GuestUser(
        id: claims.sub,
        name: claims.name ?? '',
        meetingId: _guestMeetingOf(claims.sub),
      ),
      accessToken: accessToken,
      denial: current is AuthGuest && current.guest.id == claims.sub
          ? current.denial
          : null,
    );
  }

  /// 게스트 [guestId]가 들어온 모임. 이 기기에 적어 둔 것이 그 게스트의 것이 아니면 null
  String? _guestMeetingOf(String guestId) {
    if (_prefs.getString(guestMeetingKey)?.split(' ') case [
      final id,
      final meetingId,
    ] when id == guestId && meetingId.isNotEmpty) {
      return meetingId;
    }
    return null;
  }

  /// '안전한 정규 유저로 바꾸기': 모임 게스트의 토큰을 폐기하지 않고 그 모임 칸에 따로 둔 뒤, 부르는 쪽이 바로 회원
  /// 로그인([login], 로그인 화면의 앱 경로)으로 가야 하면 true다. 모임 게스트가 아니면 따로 두지 않고 false다.
  ///
  /// 이 브라우저의 게스트 로그인 세션은 끝낸다(웹). 남아 있으면 로그인 화면이 그 게스트의 로그인 방법만 보인다.
  /// 게스트의 ID 토큰이 있으면 브라우저가 인증 서버의 로그아웃 주소를 거쳐 [login]으로 돌아오므로 false다.
  ///
  /// 상태는 게스트 그대로 둔다. 페이지를 떠나고, 돌아오면 저장된 토큰으로 다시 시작한다. 떠나지 못하면 다음 요청이
  /// 세션이 없음을 알아채 미인증이 된다.
  Future<bool> keepGuestForImport({required String login}) async {
    final current = _status;
    final meetingId = current is AuthGuest ? current.guest.meetingId : null;
    if (meetingId == null) return false;
    final tokens = await _session.detach();
    if (tokens == null) return false;
    await _kept.keep(meetingId, tokens);
    await _prefs.remove(guestMeetingKey);
    await _client.endBrowserSession();
    return !await _session.leaveSignedOut(tokens.idToken, returnTo: login);
  }

  /// 모임 [meetingId]에 따로 둔 게스트 토큰의 액세스 토큰. 만료가 가까우면, [renew]면 언제나 새로 받아 따로 둔 것을
  /// 바꾼다. 없거나 갱신이 거절됐거나 게스트 토큰이 아니면 null이다. 인증 상태는 바꾸지 않는다.
  ///
  /// 인증 서버에 닿지 않으면 [OAuthRefreshUnavailable]을 던지고 따로 둔 것은 그대로 둔다.
  Future<String?> keptGuestAccessToken(
    String meetingId, {
    bool renew = false,
  }) async {
    var tokens = await _kept.read(meetingId);
    if (tokens == null) return null;
    var claims = AccessTokenClaims.tryParse(tokens.accessToken);
    final expiring =
        claims == null ||
        claims.expiresAt.isBefore(
          DateTime.now().add(OAuthSession.refreshMargin),
        );
    if (renew || expiring) {
      switch (await _client.refresh(tokens)) {
        case OAuthTokensIssued(:final credentials):
          tokens = credentials;
          await _kept.keep(meetingId, credentials);
        case OAuthTokensRejected():
          return null;
        case OAuthTemporaryFailure():
          throw const OAuthRefreshUnavailable();
      }
      claims = AccessTokenClaims.tryParse(tokens.accessToken);
    }
    return claims?.schemaId == guestSchemaId ? tokens.accessToken : null;
  }

  /// 모임 [meetingId]에 따로 둔 게스트 토큰을 지운다. [endSession]이면 리프레시 토큰도 폐기한다(폐기하지 못해도 지운다)
  Future<void> dropKeptGuest(
    String meetingId, {
    bool endSession = false,
  }) async {
    final tokens = await _kept.read(meetingId);
    await _kept.drop(meetingId);
    if (!endSession || tokens == null) return;
    await _client.revoke(tokens.refreshToken!);
  }

  /// '게스트로 계속하기': 모임 [meetingId]에 따로 둔 게스트 토큰을 세션으로 되돌려 그 모임의 게스트가 된다.
  /// 따로 둔 것은 지운다. 없거나 세션이 끝났으면 false(세션이 끝났으면 미인증이다).
  ///
  /// 인증 서버에 닿지 않으면 따로 둔 액세스 토큰으로 게스트가 되고, 요청이 갱신을 다시 시도한다.
  Future<bool> continueAsKeptGuest(String meetingId) async {
    final tokens = await _kept.read(meetingId);
    if (tokens == null) return false;
    await _kept.drop(meetingId);
    await _session.adopt(tokens);
    String? token;
    try {
      token = await _session.freshAccessToken();
    } on OAuthRefreshUnavailable {
      token = _session.accessToken;
    }
    final claims = token == null ? null : AccessTokenClaims.tryParse(token);
    if (claims != null && claims.schemaId == guestSchemaId) {
      await rememberGuestMeeting(_prefs, claims.sub, meetingId);
    }
    _settle(token, entering: true);
    return _status is AuthGuest;
  }
}
