// 인증 상태 관리 프로바이더
//
// - 세션: 인증 서버에서 인가 코드 Flow로 받은 토큰. OAuthSession이 보안 저장소에 두고 갱신한다.
// - 상태에는 액세스 토큰과 그 클레임에서 읽은 회원·게스트만 둔다.
// - 로그인은 인가 요청으로 시작하고(로그인 화면), 콜백은 앱이 뜨기 전에 main이 처리한다(sign_in_callback.dart).

import 'dart:async';

import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:momeet/app_route.dart';
import 'package:momeet/auth_redirect.dart';
import 'package:momeet/core/auth/auth_user.dart';
import 'package:momeet/core/auth/guest_user.dart';
import 'package:momeet/core/auth/oauth/access_token_claims.dart';
import 'package:momeet/core/auth/oauth/oauth_client.dart';
import 'package:momeet/core/auth/oauth/oauth_session.dart';
import 'package:momeet/core/providers/browser_provider.dart';
import 'package:momeet/core/providers/kept_guest_session_store.dart';
import 'package:momeet/core/providers/shared_preferences_provider.dart';
import 'package:momeet/core/push/push_notifications_provider.dart';

import 'package:momeet/core/providers/auth_status.dart';

export 'package:momeet/core/providers/auth_selectors.dart';
export 'package:momeet/core/providers/auth_status.dart';

part 'auth_provider.g.dart';
part 'guest_auth_provider.dart';

// ============================================================
// 인증 상태 프로바이더
// ============================================================

/// 인증 상태를 관리하는 Notifier
@Riverpod(keepAlive: true)
class AuthNotifier extends _$AuthNotifier {
  /// 거절된 게스트의 세션 확인(동시에 거절돼도 한 번). 게스트 확장([GuestAuth])은 [_status]로 상태를 다룬다
  Future<void>? _guestCheck;
  AuthStatus get _status => state;
  set _status(AuthStatus next) => state = next;

  OAuthSession get _session => ref.read(oauthSessionProvider);
  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);
  KeptGuestSessionStore get _kept => ref.read(keptGuestSessionStoreProvider);
  OAuthClient get _client => ref.read(oauthClientProvider);

  @override
  AuthStatus build() {
    if (!_session.hasSession) return const AuthStatus.unauthenticated();
    Future.microtask(_restore);
    return const AuthStatus.loading();
  }

  /// 앱 시작 때 저장된 토큰으로 상태를 정한다. 만료가 가까우면 갱신한다.
  ///
  /// 인증 서버에 닿지 않으면 세션을 그대로 두고 저장된 액세스 토큰의 계정으로 시작한다. 요청은 갱신을 다시 시도한다.
  Future<void> _restore() async {
    try {
      _settle(await _session.freshAccessToken());
    } on OAuthRefreshUnavailable catch (e) {
      final token = _session.accessToken;
      final claims = token == null ? null : AccessTokenClaims.tryParse(token);
      state = claims == null
          ? AuthStatus.error(message: '네트워크 연결을 확인해주세요', originalError: e)
          : _statusOf(claims, token!);
    }
  }

  /// 백엔드 요청에 쓸 액세스 토큰(회원·게스트). 만료가 가까우면 갱신한다. 로그인하지 않았거나 세션이 끝났으면 null.
  ///
  /// 인증 서버에 닿지 않으면 [OAuthRefreshUnavailable]을 던지고 상태는 그대로 둔다.
  Future<String?> freshAccessToken() async {
    if (!_signedIn(state)) return null;
    return _settle(await _session.freshAccessToken());
  }

  /// 액세스 토큰을 새로 받는다(backend가 401로 답했을 때). 동시에 여러 번 불려도 갱신은 한 번이다.
  ///
  /// 세션이 끝났으면 미인증이 되고 null을 돌려준다. 인증 서버에 닿지 않으면 [OAuthRefreshUnavailable]을 던진다.
  Future<String?> refreshAccessToken() async {
    if (!_signedIn(state)) return null;
    return _settle(await _session.refresh());
  }

  static bool _signedIn(AuthStatus status) =>
      status is AuthAuthenticated || status is AuthGuest;

  /// 받은 액세스 토큰 [token]으로 상태를 맞추고 그 토큰을 돌려준다.
  ///
  /// - null이면 세션이 끝난 것이다. 미인증이 되고 끝난 까닭을 적는다.
  /// - 다른 탭이 다른 계정으로 로그인해 계정이 바뀌었으면 미인증이 되고 null이다. 앞 계정 화면의 요청을
  ///   새 계정으로 보내지 않고, 새 계정은 처음 상태에서 다시 시작한다(`AccountScope`).
  /// - [entering]이 아니면 그사이 로그아웃했을 때 상태를 바꾸지 않는다.
  String? _settle(String? token, {bool entering = false}) {
    final current = state;
    if (!entering && !_signedIn(current) && current is! AuthLoading) {
      return null;
    }
    final claims = token == null ? null : AccessTokenClaims.tryParse(token);
    if (claims == null) {
      _end(guest: current is AuthGuest);
      return null;
    }
    final signedInAs = switch (current) {
      AuthAuthenticated(:final user) => user.id,
      AuthGuest(:final guest) => guest.id,
      _ => null,
    };
    if (signedInAs != null && signedInAs != claims.sub) {
      state = const AuthStatus.unauthenticated();
      return null;
    }
    state = _statusOf(claims, token!);
    return token;
  }

  /// 세션이 끝나 미인증이 된다. 게스트 계정을 쓸 수 없게 됐으면 그 까닭은 지워진 게스트다
  void _end({required bool guest}) {
    unawaited(_prefs.remove(guestMeetingKey));
    final unavailable =
        _session.endReason == OAuthSessionEnd.accountUnavailable;
    state = AuthStatus.unauthenticated(
      reason: guest && unavailable ? AuthEndReason.guestRemoved : null,
    );
  }

  /// 로그아웃. 회원이면 이 브라우저의 푸시 구독을 먼저 지운다(실패해도 이어 간다). 리프레시 토큰을 폐기하고(실패해도
  /// 끝낸다) 토큰과 적어 둔 게스트 모임을 지운다.
  ///
  /// 웹이면 브라우저가 인증 서버의 로그아웃 주소를 거쳐 돌아와, 로그아웃한 앱이 지금 화면에서 머물 곳
  /// ([signedOutStay], 없으면 첫 화면)으로 다시 뜬다. 떠나는 동안 상태는 그대로 둔다.
  /// 떠나지 못하면(ID 토큰이 없거나 보내지 못함) 이 자리에서 미인증이 된다.
  Future<void> signOut() async {
    if (state is AuthAuthenticated) await unregisterPush(ref);
    // 브라우저 주소는 라우터가 처음 읽은 뒤에도 바뀌므로 다시 읽는다
    final here = ref.refresh(browserRouteProvider);
    final leaving = await _session.signOut(
      returnTo: signedOutStay(here) ?? AppRoute.calendar.path,
    );
    await _prefs.remove(guestMeetingKey);
    if (!leaving) state = const AuthStatus.unauthenticated();
  }
}
