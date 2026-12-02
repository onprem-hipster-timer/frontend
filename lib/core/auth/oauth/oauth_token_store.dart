import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:momeet/core/auth/oauth/oauth_client.dart';
import 'package:oauth2/oauth2.dart' as oauth2;

/// 토큰 한 벌([oauth2.Credentials.toJson])의 보안 저장소 키. 두 토큰을 한 값으로 써서 한쪽만 바뀐 채 남지 않게 한다.
///
/// 웹에서는 localStorage의 `FlutterSecureStorage.momeet.oauth_tokens`에 들어간다.
/// web/landing/state.js는 저장된 세션을 키가 있는지로 알아보므로, 이 저장소를 로그인에 쓰기 시작할 때 이 키를 더한다.
const oauthTokensKey = 'momeet.oauth_tokens';

/// 인증 서버가 발급한 토큰 저장소.
///
/// 토큰은 [FlutterSecureStorage](Android Keystore, iOS Keychain, 웹 WebCrypto)에 둔다.
/// 보안 저장소는 비동기라서 앱 시작 때 [load]로 한 번 읽어 두고, 그 뒤로는 [tokens]로 읽는다.
class OAuthTokenStore {
  OAuthTokenStore(this._storage);

  final FlutterSecureStorage _storage;
  oauth2.Credentials? _tokens;

  /// 저장된 토큰 한 벌. 없으면 null. 있으면 [isUsableCredentials]를 만족한다
  oauth2.Credentials? get tokens => _tokens;

  /// 저장소에서 토큰을 읽는다. 읽지 못하거나 쓸 수 있는 토큰 한 벌로 읽히지 않으면 토큰 없음으로 시작한다.
  Future<void> load() async {
    try {
      final raw = await _storage.read(key: oauthTokensKey);
      final tokens = raw == null ? null : oauth2.Credentials.fromJson(raw);
      _tokens = tokens != null && isUsableCredentials(tokens) ? tokens : null;
    } catch (_) {
      _tokens = null;
    }
  }

  /// 토큰을 저장한다.
  ///
  /// 메모리 값을 먼저 바꾼다. 갱신으로 이전 리프레시 토큰은 이미 쓰였으므로, 보안 저장소에 쓰지 못해도(예외)
  /// 이 앱 실행에서는 새 토큰을 쓴다.
  Future<void> save(oauth2.Credentials tokens) async {
    _tokens = tokens;
    await _storage.write(key: oauthTokensKey, value: tokens.toJson());
  }

  /// 토큰을 지운다. 보안 저장소에서 지우지 못해도 이 앱 실행에서는 토큰 없음이 된다.
  Future<void> clear() async {
    _tokens = null;
    try {
      await _storage.delete(key: oauthTokensKey);
    } catch (_) {}
  }
}

/// 토큰 저장소 제공자.
///
/// main()에서 [OAuthTokenStore.load]를 await한 뒤 [ProviderScope.overrides]로 주입해야 합니다.
final oauthTokenStoreProvider = Provider<OAuthTokenStore>(
  (ref) => throw UnimplementedError(
    'oauthTokenStoreProvider must be overridden in ProviderScope',
  ),
);
