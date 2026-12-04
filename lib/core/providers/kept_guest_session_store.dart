import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:momeet/core/auth/oauth/oauth_client.dart';
import 'package:oauth2/oauth2.dart' as oauth2;

/// 회원으로 옮기려고 따로 둔 게스트 토큰의 보안 저장소 키 앞부분. 뒤에 모임 id를 붙인다
/// (예: `momeet.guest_import.<모임 id>`). 로그인 세션의 토큰(`momeet.oauth_tokens`)과는 따로다
const keptGuestSessionKeyPrefix = 'momeet.guest_import.';

/// 게스트가 '안전한 정규 유저로 바꾸기'를 고른 동안 그 게스트의 토큰 한 벌을 모임마다 따로 둔다. 회원으로 로그인한 뒤
/// 그 모임에서 게스트 시간을 옮기거나, 로그인을 그만두고 게스트로 계속할 때 꺼낸다.
///
/// 읽거나 지우지 못하면(보안 저장소 오류) 없는 것으로 본다. 토큰 한 벌로 읽히지 않는 값도 없는 것이다.
class KeptGuestSessionStore {
  const KeptGuestSessionStore(this._storage);

  final FlutterSecureStorage _storage;

  String _key(String meetingId) => '$keptGuestSessionKeyPrefix$meetingId';

  Future<void> keep(String meetingId, oauth2.Credentials tokens) =>
      _storage.write(key: _key(meetingId), value: tokens.toJson());

  Future<oauth2.Credentials?> read(String meetingId) async {
    try {
      final raw = await _storage.read(key: _key(meetingId));
      final tokens = raw == null ? null : oauth2.Credentials.fromJson(raw);
      return tokens != null && isUsableCredentials(tokens) ? tokens : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> drop(String meetingId) async {
    try {
      await _storage.delete(key: _key(meetingId));
    } catch (_) {}
  }
}

final keptGuestSessionStoreProvider = Provider<KeptGuestSessionStore>(
  (ref) => const KeptGuestSessionStore(FlutterSecureStorage()),
);
