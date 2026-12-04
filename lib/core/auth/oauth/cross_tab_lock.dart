// 같은 브라우저의 탭 사이에서 토큰 갱신을 한 번에 하나만 하게 하는 잠금

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:momeet/core/auth/oauth/cross_tab_lock_stub.dart'
    if (dart.library.js_interop) 'package:momeet/core/auth/oauth/cross_tab_lock_web.dart';
import 'package:momeet/core/auth/oauth/oauth_token_store.dart';

/// 다른 탭이 같은 잠금으로 실행 중이면 끝나기를 기다렸다가 실행한다
abstract interface class CrossTabLock {
  Future<T> run<T>(Future<T> Function() action);
}

/// 탭이 하나뿐이거나 잠금을 쓸 수 없는 환경. 기다리지 않고 바로 실행한다
class NoCrossTabLock implements CrossTabLock {
  const NoCrossTabLock();

  @override
  Future<T> run<T>(Future<T> Function() action) => action();
}

/// 토큰 저장소를 읽고 갱신하고 다시 쓰는 동안 잡는 잠금.
///
/// 웹은 Web Locks API(`navigator.locks`)를 쓰고, 그 밖에는 [NoCrossTabLock]이다.
final crossTabLockProvider = Provider<CrossTabLock>(
  (ref) => createCrossTabLock(oauthTokensKey),
);
