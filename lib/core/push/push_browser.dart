// 브라우저의 푸시 구독(Push API)과 알림 권한

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:momeet/core/push/push_browser_stub.dart'
    if (dart.library.js_interop) 'package:momeet/core/push/push_browser_web.dart';

/// 이 사이트의 알림 권한
enum PushPermission {
  /// 아직 묻지 않았거나, 물었지만 고르지 않고 닫았다
  undecided,
  granted,
  denied,
}

/// 브라우저가 만든 푸시 구독
class BrowserPushSubscription {
  const BrowserPushSubscription({
    required this.endpoint,
    required this.p256dh,
    required this.auth,
    required this.applicationServerKey,
  });

  final String endpoint;
  final String p256dh;
  final String auth;

  /// 구독할 때 쓴 VAPID 공개 키. 서버가 알려 주는 키와 같은 base64url(끝의 `=` 없이)이다
  final String? applicationServerKey;
}

/// 푸시를 받는 브라우저. 테스트에서는 가짜로 바꾼다
abstract interface class PushBrowser {
  /// 서비스 워커·푸시·알림을 모두 쓸 수 있는지
  bool get isSupported;

  /// 홈 화면에 추가해야 푸시를 쓸 수 있는지(iOS·iPadOS의 브라우저 탭)
  bool get needsInstall;

  PushPermission get permission;

  /// 알림 권한을 묻는다. 브라우저가 창을 띄우도록 버튼을 누른 그 자리에서 기다림 없이 부른다
  Future<PushPermission> requestPermission();

  /// 지금 구독. 없으면 null
  Future<BrowserPushSubscription?> getSubscription();

  /// 푸시용 서비스 워커를 등록하고 VAPID 공개 키 [applicationServerKey]로 구독한다
  Future<BrowserPushSubscription> subscribe(String applicationServerKey);

  /// 지금 구독을 없앤다. 구독이 없으면 아무것도 하지 않는다
  Future<void> unsubscribe();
}

/// 웹은 브라우저의 Push API를 쓰고, 그 밖에는 지원하지 않는다
final pushBrowserProvider = Provider<PushBrowser>((ref) => createPushBrowser());
