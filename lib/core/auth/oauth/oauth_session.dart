// 인증 서버로 로그인한 세션 (인가 코드 Flow + PKCE)
//
// - 로그인: 로그인 요청을 탭에 남기고 인가 요청 주소로 이동, 콜백의 code를 토큰으로 바꿔 저장한다.
// - 액세스 토큰: 요청 직전에 만료가 가까운지 보고 갱신한다. 타이머는 쓰지 않는다.
// - 갱신: 이 탭에서는 한 번에 하나(single-flight), 탭 사이에서는 [CrossTabLock]으로 하나씩 한다.
//   리프레시 토큰은 한 번만 쓸 수 있고, 이미 쓴 토큰을 다시 내면 그 토큰에서 이어진 토큰이 모두 무효가 된다.
//
// 계약은 auth/docs/integrate/client.md를 따른다.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:momeet/auth_redirect.dart';
import 'package:momeet/core/auth/oauth/access_token_claims.dart';
import 'package:momeet/core/auth/oauth/cross_tab_lock.dart';
import 'package:momeet/core/auth/oauth/oauth_callback.dart';
import 'package:momeet/core/auth/oauth/oauth_client.dart';
import 'package:momeet/core/auth/oauth/oauth_token_store.dart';
import 'package:momeet/core/auth/oauth/pending_authorization.dart';
import 'package:momeet/core/auth/oauth/pkce.dart';
import 'package:momeet/core/providers/browser_provider.dart';
import 'package:oauth2/oauth2.dart' as oauth2;

final oauthSessionProvider = Provider<OAuthSession>(
  (ref) => OAuthSession(
    client: ref.watch(oauthClientProvider),
    tokenStore: ref.watch(oauthTokenStoreProvider),
    pendingStore: ref.watch(pendingAuthorizationStoreProvider),
    redirectUri: ref.watch(oauthRedirectUriProvider),
    redirect: ref.watch(browserRedirectProvider),
    lock: ref.watch(crossTabLockProvider),
  ),
);

/// 세션이 로그아웃 말고 다른 까닭으로 끝난 이유
enum OAuthSessionEnd {
  /// 갱신이 `invalid_grant`로 거절됐다. 리프레시 토큰이 만료되었거나 이미 쓰였다
  refreshRejected,

  /// 갱신이 `access_denied`로 거절됐다. 계정이 삭제되었거나 비활성화되었다
  accountUnavailable,

  /// 같은 브라우저의 다른 탭에서 로그아웃해 저장된 토큰이 없다
  signedOutElsewhere,
}

/// 로그인 요청을 남기지 못했거나(브라우저가 저장소를 막은 경우) 브라우저를 보내지 못해 로그인을 시작하지 못했다
class OAuthSignInStartFailed implements Exception {
  const OAuthSignInStartFailed(this.cause);

  final Object cause;
}

/// 인증 서버에 닿지 않거나 서버가 일시적으로 실패해 토큰을 갱신하지 못했다. 세션은 그대로다
class OAuthRefreshUnavailable implements Exception {
  const OAuthRefreshUnavailable();
}

/// 로그인 콜백을 처리한 결과
sealed class OAuthSignInResult {
  const OAuthSignInResult(this.returnTo);

  /// 돌아갈 앱 경로. 로그인 요청을 찾지 못하면 `/`다
  final String returnTo;
}

final class OAuthSignedIn extends OAuthSignInResult {
  const OAuthSignedIn(super.returnTo);
}

final class OAuthSignInFailed extends OAuthSignInResult {
  const OAuthSignInFailed(this.reason, super.returnTo);

  final OAuthSignInFailure reason;
}

/// 로그인이 실패한 이유. 어느 경우든 로그인 요청과 code는 이미 썼으므로, 다시 하려면 로그인을 새로 시작한다
enum OAuthSignInFailure {
  /// `access_denied`. 사용자가 거부했거나 계정이 삭제·비활성화되었다
  declined,

  /// 로그인을 처음부터 다시 해야 한다(로그인 요청이 없거나 state가 다름, 형식이 다른 콜백, 그 밖의 서버 오류, 코드 교환의 invalid_grant)
  restart,

  /// 코드 교환이 일시적으로 실패했다. 잠시 뒤 로그인을 새로 시작한다
  temporary,
}

class OAuthSession {
  OAuthSession({
    required OAuthClient client,
    required OAuthTokenStore tokenStore,
    required PendingAuthorizationStore pendingStore,
    required Uri redirectUri,
    required Future<void> Function(Uri url) redirect,
    CrossTabLock lock = const NoCrossTabLock(),
    DateTime Function() now = DateTime.now,
  }) : _client = client,
       _store = tokenStore,
       _pending = pendingStore,
       _redirectUri = redirectUri,
       _redirect = redirect,
       _lock = lock,
       _now = now,
       _tokens = tokenStore.tokens;

  /// 만료까지 이보다 적게 남은 액세스 토큰은 쓰기 전에 갱신한다
  static const refreshMargin = Duration(minutes: 1);

  final OAuthClient _client;
  final OAuthTokenStore _store;
  final PendingAuthorizationStore _pending;
  final Uri _redirectUri;
  final Future<void> Function(Uri url) _redirect;
  final CrossTabLock _lock;
  final DateTime Function() _now;

  /// 이 탭이 쓰는 토큰. 저장소에 쓰지 못한 새 토큰도 여기에는 있다
  oauth2.Credentials? _tokens;

  /// 보안 저장소에 [_tokens]가 들어 있는지. 쓰지 못했으면 저장소의 값은 이 탭의 값보다 오래됐다
  bool _persisted = true;

  /// 이 탭이 갱신에 이미 낸 리프레시 토큰. 저장소에 남은 오래된 값을 다시 내지 않으려고 둔다
  final _spent = <String>{};

  /// 로그인·로그아웃할 때마다 바뀐다. 갱신을 기다리는 사이 세션이 바뀌었는지 알아내는 데 쓴다
  int _generation = 0;

  Future<String?>? _refreshing;
  OAuthSessionEnd? _endReason;

  /// 토큰이 있는지. 액세스 토큰을 읽을 수 없어도 리프레시 토큰이 있으면 세션이다(갱신해서 쓴다)
  bool get hasSession => _tokens != null;

  /// 지금 액세스 토큰의 클레임. 토큰이 없거나 읽을 수 없으면 null
  AccessTokenClaims? get claims {
    final tokens = _tokens;
    return tokens == null
        ? null
        : AccessTokenClaims.tryParse(tokens.accessToken);
  }

  /// 지금 액세스 토큰. 만료되었을 수 있다(인증 서버에 닿지 않을 때 화면에 계정을 보이는 데 쓴다)
  String? get accessToken => _tokens?.accessToken;

  /// [freshAccessToken]·[refresh]가 null을 돌려준 까닭. 로그인하거나 로그아웃하면 지운다
  OAuthSessionEnd? get endReason => _endReason;

  /// 로그인 요청을 남기고 브라우저를 인가 요청 주소로 보낸다.
  ///
  /// [returnTo]는 로그인 뒤 돌아갈 앱 경로다. 비었으면 `/`로, 앱 안 경로가 아니면 그 값을 막은 주소로 보이는 보안 경고로 돌아간다.
  /// [extraParameters]는 로그인 화면이 읽을 값이다(예: `guest_meeting`).
  /// 로그인 요청을 남기지 못하면 이동하지 않고, 남기지 못했거나 이동하지 못했으면 [OAuthSignInStartFailed]를 던진다.
  Future<void> beginSignIn({
    required String returnTo,
    Map<String, String> extraParameters = const {},
  }) async {
    final verifier = generateCodeVerifier();
    final state = generateState();
    try {
      _pending.save(
        PendingAuthorization(
          state: state,
          codeVerifier: verifier,
          returnTo: _inAppPath(returnTo),
        ),
      );
      await _redirect(
        _client.authorizationUri(
          redirectUri: _redirectUri,
          state: state,
          codeVerifier: verifier,
          extraParameters: extraParameters,
        ),
      );
    } catch (e) {
      // 이동하지 못했으면 남긴 요청은 쓰이지 않는다
      _pending.take();
      throw OAuthSignInStartFailed(e);
    }
  }

  /// `/` 하나로 시작하고 `\`·제어 문자가 없는 앱 안 경로만 받는다. 비었으면 `/`, 아니면 그 값을 담은 보안 경고
  static String _inAppPath(String path) {
    if (path.isEmpty) return '/';
    final inApp =
        path.startsWith('/') &&
        !path.startsWith('//') &&
        !path.contains(r'\') &&
        !path.codeUnits.any((c) => c < 0x20 || c == 0x7f);
    return inApp ? path : securityWarningFor(path);
  }

  /// 콜백 주소 [callback]을 처리한다. 남긴 로그인 요청은 결과와 상관없이 먼저 꺼내 한 번만 쓴다
  Future<OAuthSignInResult> completeSignIn(Uri callback) async {
    final read = readOAuthCallback(callback, _pending.take());
    final OAuthCallbackCode code;
    switch (read) {
      case OAuthCallbackFailed(:final reason, :final returnTo):
        return OAuthSignInFailed(
          reason == OAuthCallbackFailure.accessDenied
              ? OAuthSignInFailure.declined
              : OAuthSignInFailure.restart,
          returnTo ?? '/',
        );
      case OAuthCallbackCode():
        code = read;
    }
    final generation = _generation;
    final result = await _client.exchangeCode(
      code: code.code,
      codeVerifier: code.codeVerifier,
      redirectUri: _redirectUri,
    );
    if (generation != _generation) {
      // 기다리는 사이 로그아웃(또는 다른 로그인)했으면 늦게 온 토큰으로 세션을 만들지 않는다
      if (result is OAuthTokensIssued) {
        await _client.revoke(result.credentials.refreshToken!);
      }
      return OAuthSignInFailed(OAuthSignInFailure.restart, code.returnTo);
    }
    switch (result) {
      case OAuthTokensIssued(credentials: final tokens):
        // 새 세션이 앞 세션(예: 게스트)을 대신하므로 앞 세션의 리프레시 토큰은 폐기한다
        final replaced = _tokens?.refreshToken;
        _generation++;
        _endReason = null;
        _spent.clear();
        _tokens = tokens;
        await _persist(tokens);
        if (replaced != null) await _client.revoke(replaced);
        return OAuthSignedIn(code.returnTo);
      case OAuthTokensRejected(reason: OAuthRejection.accessDenied):
        return OAuthSignInFailed(OAuthSignInFailure.declined, code.returnTo);
      case OAuthTokensRejected():
        return OAuthSignInFailed(OAuthSignInFailure.restart, code.returnTo);
      case OAuthTemporaryFailure():
        return OAuthSignInFailed(OAuthSignInFailure.temporary, code.returnTo);
    }
  }

  /// 요청에 쓸 액세스 토큰. 만료까지 [refreshMargin]보다 적게 남았으면 갱신한다.
  ///
  /// 세션이 없거나 끝났으면 null이고 끝난 까닭은 [endReason]이다.
  /// 인증 서버에 닿지 않으면 [OAuthRefreshUnavailable]을 던지고 세션은 그대로 둔다.
  Future<String?> freshAccessToken() async {
    final tokens = _tokens;
    if (tokens == null) return null;
    if (_isFresh(tokens.accessToken)) return tokens.accessToken;
    return _refreshOnce(force: false);
  }

  /// 액세스 토큰이 아직 유효해 보여도 갱신한다(backend가 401로 답했을 때). 결과는 [freshAccessToken]과 같다.
  ///
  /// 다른 탭이 그사이 토큰을 바꿔 두었으면 그 토큰이 [refreshMargin]보다 오래 유효할 때 요청 없이 그 토큰을 쓴다.
  Future<String?> refresh() => _refreshOnce(force: true);

  /// 동시에 여러 번 불려도 갱신은 하나만 한다. 요청과 새 토큰 저장까지가 한 번이다
  Future<String?> _refreshOnce({required bool force}) => _refreshing ??= _lock
      .run(() => _refresh(force: force))
      .whenComplete(() => _refreshing = null);

  Future<String?> _refresh({required bool force}) async {
    final generation = _generation;
    final before = _tokens;
    if (before == null) return null;
    // 다른 탭이 그사이 갱신했거나 로그아웃했을 수 있으므로 저장소를 다시 읽는다
    await _store.load();
    if (generation != _generation) return null;
    final tokens = _reconcile(before, _store.tokens);
    if (tokens == null) return null;
    final replaced = tokens.accessToken != before.accessToken;
    if (_isFresh(tokens.accessToken) && (!force || replaced)) {
      return tokens.accessToken;
    }

    _spent.add(tokens.refreshToken!);
    final result = await _client.refresh(tokens);
    if (generation != _generation) {
      // 기다리는 사이 로그아웃(또는 다시 로그인)했으면 끝난 세션의 새 토큰을 쓰지 않는다
      if (result is OAuthTokensIssued) {
        await _client.revoke(result.credentials.refreshToken!);
      }
      return null;
    }
    switch (result) {
      case OAuthTokensIssued(credentials: final issued):
        _tokens = issued;
        await _persist(issued);
        return issued.accessToken;
      case OAuthTokensRejected(:final reason):
        _tokens = null;
        _endReason = switch (reason) {
          OAuthRejection.invalidGrant => OAuthSessionEnd.refreshRejected,
          OAuthRejection.accessDenied => OAuthSessionEnd.accountUnavailable,
        };
        await _store.clear();
        return null;
      case OAuthTemporaryFailure():
        throw const OAuthRefreshUnavailable();
    }
  }

  /// 이 탭의 토큰 [mine]과 저장소에서 다시 읽은 [stored]를 맞춰 쓸 토큰을 고른다. 세션이 끝났으면 null
  oauth2.Credentials? _reconcile(
    oauth2.Credentials mine,
    oauth2.Credentials? stored,
  ) {
    if (stored == null) {
      // 저장하지 못한 토큰이면 저장소가 비어 있는 것은 로그아웃이 아니다
      if (!_persisted) return mine;
      _tokens = null;
      _endReason = OAuthSessionEnd.signedOutElsewhere;
      return null;
    }
    if (stored.refreshToken == mine.refreshToken) return mine;
    // 이 탭이 이미 낸 토큰이면 저장소가 이 탭보다 오래된 것이다
    if (_spent.contains(stored.refreshToken)) return mine;
    _tokens = stored;
    _persisted = true;
    return stored;
  }

  /// 보안 저장소에 쓴다. 쓰지 못해도 이번 실행은 [_tokens]로 이어 간다
  Future<void> _persist(oauth2.Credentials tokens) async {
    try {
      await _store.save(tokens);
      _persisted = true;
    } catch (_) {
      _persisted = false;
    }
  }

  bool _isFresh(String accessToken) {
    final claims = AccessTokenClaims.tryParse(accessToken);
    return claims != null &&
        !claims.expiresAt.isBefore(_now().add(refreshMargin));
  }

  /// 토큰을 폐기하지 않고 꺼내고 저장소를 비운다. 꺼낸 토큰은 부르는 쪽이 따로 두고 쓴다.
  ///
  /// 이 탭이 갱신 중이면 끝나기를 기다린다. 기다리지 않으면 갱신이 꺼낸 리프레시 토큰을 써 버린다.
  Future<oauth2.Credentials?> detach() async {
    try {
      await _refreshing;
    } on Object catch (_) {}
    final tokens = _tokens;
    _generation++;
    _tokens = null;
    _endReason = null;
    _spent.clear();
    _persisted = true;
    await _store.clear();
    return tokens;
  }

  /// 따로 두었던 토큰 [tokens]로 세션을 이어 간다
  Future<void> adopt(oauth2.Credentials tokens) async {
    _generation++;
    _endReason = null;
    _spent.clear();
    _tokens = tokens;
    await _persist(tokens);
  }

  /// 로그아웃. 리프레시 토큰을 폐기하고 저장소를 비우며, 이 브라우저의 인증 서버 로그인 세션도 끝낸다(웹).
  /// 폐기나 세션 끝내기가 실패해도 예외 없이 끝난다.
  ///
  /// 다른 탭이 갱신 중이면 끝나기를 기다렸다가 저장소의 최신 리프레시 토큰까지 폐기한다.
  Future<void> signOut() async {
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
  }
}
