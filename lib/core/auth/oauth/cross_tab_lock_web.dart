import 'dart:js_interop';

import 'package:momeet/core/auth/oauth/cross_tab_lock.dart';

/// Web Locks API의 [name] 잠금. 같은 origin의 모든 탭이 하나의 잠금을 나눠 쓴다.
///
/// API가 없는 환경(https가 아닌 주소 등)에서는 잠그지 않고 바로 실행한다.
CrossTabLock createCrossTabLock(String name) => _WebLock(name);

@JS('navigator.locks')
external _LockManager? get _locks;

extension type _LockManager._(JSObject _) implements JSObject {
  external JSPromise<JSAny?> request(String name, JSFunction callback);
}

class _WebLock implements CrossTabLock {
  _WebLock(this._name);

  final String _name;

  @override
  Future<T> run<T>(Future<T> Function() action) async {
    final locks = _locks;
    if (locks == null) return action();
    late final Future<T> result;
    // 잠금은 콜백이 돌려준 Promise가 끝날 때 풀린다. 결과와 오류는 Dart 쪽 Future로 그대로 받는다
    await locks
        .request(
          _name,
          ((JSAny? _) {
            result = action();
            return result.then<void>((_) {}, onError: (Object _) {}).toJS;
          }).toJS,
        )
        .toDart;
    return result;
  }
}
