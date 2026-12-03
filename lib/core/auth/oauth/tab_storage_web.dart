import 'dart:js_interop';

import 'package:momeet/core/auth/oauth/pending_authorization.dart';

/// 브라우저의 sessionStorage. 같은 탭 안에서는 다른 페이지로 갔다 와도 남고, 탭을 닫으면 사라진다
TabStorage createTabStorage() => _SessionStorage();

@JS('sessionStorage')
external _Storage get _sessionStorage;

extension type _Storage._(JSObject _) implements JSObject {
  external String? getItem(String key);
  external void setItem(String key, String value);
  external void removeItem(String key);
}

class _SessionStorage implements TabStorage {
  @override
  String? read(String key) => _sessionStorage.getItem(key);

  @override
  void write(String key, String value) => _sessionStorage.setItem(key, value);

  @override
  void delete(String key) => _sessionStorage.removeItem(key);
}
