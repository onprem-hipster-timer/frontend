import 'package:momeet/core/push/push_browser.dart';

/// 웹이 아니면 푸시를 지원하지 않는다
PushBrowser createPushBrowser() => const _UnsupportedPushBrowser();

class _UnsupportedPushBrowser implements PushBrowser {
  const _UnsupportedPushBrowser();

  @override
  bool get isSupported => false;

  @override
  bool get needsInstall => false;

  @override
  PushPermission get permission => PushPermission.denied;

  @override
  Future<PushPermission> requestPermission() async => permission;

  @override
  Future<BrowserPushSubscription?> getSubscription() async => null;

  @override
  Future<BrowserPushSubscription> subscribe(String applicationServerKey) =>
      throw UnsupportedError('푸시는 웹에서만 쓴다');

  @override
  Future<void> unsubscribe() async {}
}
