// 인증 서버로 이동했다가 콜백으로 돌아올 때까지 남겨 두는 로그인·로그아웃 요청

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:momeet/core/auth/oauth/tab_storage_stub.dart'
    if (dart.library.js_interop) 'package:momeet/core/auth/oauth/tab_storage_web.dart';

/// 탭을 닫으면 사라지는 문자열 저장소. 웹은 sessionStorage, 그 밖에는 메모리다
abstract interface class TabStorage {
  String? read(String key);
  void write(String key, String value);
  void delete(String key);
}

class InMemoryTabStorage implements TabStorage {
  final values = <String, String>{};

  @override
  String? read(String key) => values[key];

  @override
  void write(String key, String value) => values[key] = value;

  @override
  void delete(String key) => values.remove(key);
}

/// 로그인·로그아웃 요청을 두는 [TabStorage] 키
const pendingAuthorizationKey = 'momeet.oauth_pending';

/// 인가 요청(또는 로그아웃 요청)을 보낼 때 만든 값과 돌아와서 열 앱 안 위치
class PendingAuthorization {
  const PendingAuthorization({
    required this.state,
    required String this.codeVerifier,
    required this.returnTo,
  });

  /// 로그아웃 요청. 콜백 주소로 돌아오면 로그아웃한 채로 [returnTo]를 연다
  const PendingAuthorization.signOut({
    required this.state,
    required this.returnTo,
  }) : codeVerifier = null;

  final String state;

  /// 로그아웃 요청이면 null
  final String? codeVerifier;

  /// 돌아와서 열 앱 경로(예: `/meetings/abc`)
  final String returnTo;
}

/// 로그인·로그아웃 요청을 [TabStorage]에 두고 한 번만 꺼낸다
class PendingAuthorizationStore {
  PendingAuthorizationStore(this._storage);

  final TabStorage _storage;

  /// 인증 서버로 이동하기 전에 남긴다. 이전 요청은 덮어쓴다. 저장소를 쓸 수 없으면 예외다
  void save(PendingAuthorization pending) => _storage.write(
    pendingAuthorizationKey,
    jsonEncode({
      'state': pending.state,
      'code_verifier': ?pending.codeVerifier,
      'return_to': pending.returnTo,
    }),
  );

  /// 남긴 요청을 꺼내고 지운다. 콜백이 성공이든 실패든 먼저 꺼낸다. 없거나 읽을 수 없으면 null
  PendingAuthorization? take() {
    final String? raw;
    try {
      raw = _storage.read(pendingAuthorizationKey);
      _storage.delete(pendingAuthorizationKey);
    } catch (_) {
      return null;
    }
    if (raw == null) return null;
    try {
      final json = jsonDecode(raw) as Map<String, dynamic>;
      final state = json['state'] as String;
      final returnTo = json['return_to'] as String;
      return switch (json['code_verifier'] as String?) {
        final verifier? => PendingAuthorization(
          state: state,
          codeVerifier: verifier,
          returnTo: returnTo,
        ),
        null => PendingAuthorization.signOut(state: state, returnTo: returnTo),
      };
    } catch (_) {
      return null;
    }
  }
}

final pendingAuthorizationStoreProvider = Provider<PendingAuthorizationStore>(
  (ref) => PendingAuthorizationStore(createTabStorage()),
);
