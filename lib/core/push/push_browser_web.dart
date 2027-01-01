import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:momeet/core/push/push_browser.dart';

/// 브라우저의 Push API와 푸시용 서비스 워커 `web/push-sw.js`
PushBrowser createPushBrowser() => const _WebPushBrowser();

class _WebPushBrowser implements PushBrowser {
  const _WebPushBrowser();

  @override
  bool get isSupported =>
      _navigator.has('serviceWorker') &&
      globalContext.has('PushManager') &&
      globalContext.has('Notification');

  @override
  bool get needsInstall => _isIos && _navigator.standalone != true;

  /// iPadOS는 자신을 Mac으로 알리므로 터치 지점 수로 가린다(터치되는 Mac은 없다)
  bool get _isIos {
    final agent = _navigator.userAgent;
    return RegExp('iPhone|iPad|iPod').hasMatch(agent) ||
        agent.contains('Macintosh') && _navigator.maxTouchPoints > 1;
  }

  @override
  PushPermission get permission => _permissionOf(_Notification.permission);

  @override
  Future<PushPermission> requestPermission() async =>
      _permissionOf((await _Notification.requestPermission().toDart).toDart);

  static PushPermission _permissionOf(String value) => switch (value) {
    'granted' => PushPermission.granted,
    'denied' => PushPermission.denied,
    _ => PushPermission.undecided,
  };

  Future<_Subscription?> _current() async {
    final registration = await _navigator.serviceWorker
        .getRegistration()
        .toDart;
    return registration?.pushManager.getSubscription().toDart;
  }

  @override
  Future<BrowserPushSubscription?> getSubscription() async {
    final subscription = await _current();
    return subscription == null ? null : _read(subscription);
  }

  @override
  Future<BrowserPushSubscription> subscribe(String applicationServerKey) async {
    final workers = _navigator.serviceWorker;
    await workers.register('/push-sw.js').toDart;
    // 워커가 켜진 뒤에야 구독할 수 있다
    final registration = await workers.ready.toDart;
    return _read(
      await registration.pushManager
          .subscribe(
            _SubscribeOptions(
              userVisibleOnly: true,
              applicationServerKey: applicationServerKey,
            ),
          )
          .toDart,
    );
  }

  @override
  Future<void> unsubscribe() async {
    await (await _current())?.unsubscribe().toDart;
  }

  static BrowserPushSubscription _read(_Subscription subscription) {
    final keys = subscription.toJSON().keys;
    final serverKey = subscription.options.applicationServerKey;
    return BrowserPushSubscription(
      endpoint: subscription.endpoint,
      p256dh: keys.p256dh,
      auth: keys.auth,
      applicationServerKey: serverKey == null
          ? null
          : base64Url
                .encode(serverKey.toDart.asUint8List())
                .replaceAll('=', ''),
    );
  }
}

@JS('navigator')
external _Navigator get _navigator;

extension type _Navigator._(JSObject _) implements JSObject {
  external String get userAgent;
  external int get maxTouchPoints;

  /// 홈 화면에서 연 웹 앱인지. iOS·iPadOS에만 있다
  external bool? get standalone;
  external _ServiceWorkers get serviceWorker;
}

@JS('Notification')
extension type _Notification._(JSObject _) implements JSObject {
  external static String get permission;
  external static JSPromise<JSString> requestPermission();
}

extension type _ServiceWorkers._(JSObject _) implements JSObject {
  external JSPromise<_Registration?> getRegistration();
  external JSPromise<_Registration> register(String url);
  external JSPromise<_Registration> get ready;
}

extension type _Registration._(JSObject _) implements JSObject {
  external _PushManager get pushManager;
}

extension type _PushManager._(JSObject _) implements JSObject {
  external JSPromise<_Subscription?> getSubscription();
  external JSPromise<_Subscription> subscribe(_SubscribeOptions options);
}

extension type _SubscribeOptions._(JSObject _) implements JSObject {
  external factory _SubscribeOptions({
    bool userVisibleOnly,
    String applicationServerKey,
  });
}

extension type _Subscription._(JSObject _) implements JSObject {
  external String get endpoint;
  external _SubscriptionOptions get options;
  external _SubscriptionJson toJSON();
  external JSPromise<JSBoolean> unsubscribe();
}

extension type _SubscriptionOptions._(JSObject _) implements JSObject {
  external JSArrayBuffer? get applicationServerKey;
}

extension type _SubscriptionJson._(JSObject _) implements JSObject {
  external _SubscriptionKeys get keys;
}

extension type _SubscriptionKeys._(JSObject _) implements JSObject {
  external String get p256dh;
  external String get auth;
}
