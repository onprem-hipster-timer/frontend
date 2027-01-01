// 이 브라우저의 푸시 알림 상태와 구독 등록

import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:momeet/core/providers/my_profile_provider.dart';
import 'package:momeet/core/providers/timezone_provider.dart';
import 'package:momeet/core/push/push_browser.dart';
import 'package:momeet/core/push/push_status.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:momeet/shared/providers/api_providers.dart';

export 'package:momeet/core/push/push_status.dart';

part 'push_notifications_provider.g.dart';

/// 회원의 푸시 구독을 맞춘다. 앱이 켜져 있는 동안 늘 듣는다(`MoMeetApp`).
///
/// - 약관에 동의했고 탈퇴를 신청하지 않은 회원이면 앱이 뜰 때마다 서버의 푸시 설정을 받고, 권한이 있으면 구독을
///   다시 등록한다. 구독이 없거나 다른 VAPID 키로 만든 것이면 새로 구독한다. 권한을 묻지는 않는다.
/// - 실패하면 기록만 남기고 앱은 그대로 쓴다. 다음에 앱을 열 때 다시 맞춘다.
///
/// 테스트: test/core/push/push_notifications_provider_test.dart
@Riverpod(keepAlive: true)
class PushNotifications extends _$PushNotifications {
  /// 서버가 알려 준 VAPID 공개 키. [PushStatus.unavailable]이 아니면 있다
  String? _serverKey;

  PushBrowser get _browser => ref.read(pushBrowserProvider);

  @override
  PushStatus build() {
    // 회원이 아니거나 프로필을 아직 받지 못했으면 둘 다 null이다
    final ready =
        ref.watch(consentRequiredProvider) == false &&
        ref.watch(deletionPendingProvider) == false;
    final browser = ref.watch(pushBrowserProvider);
    if (ready && (browser.isSupported || browser.needsInstall)) {
      Future.microtask(_sync);
    }
    return PushStatus.unavailable;
  }

  Future<void> _sync() async {
    try {
      final config = await ref
          .read(pushApiProvider)
          .getPushConfigV1PushConfigGet();
      if (!ref.mounted || !config.enabled) return;
      _serverKey = config.vapidPublicKey;
      if (_browser.needsInstall) {
        state = PushStatus.needsInstall;
      } else if (_browser.permission == PushPermission.granted) {
        await _register();
      } else {
        state = _withoutPermission();
      }
    } catch (error) {
      debugPrint('푸시 설정을 확인하지 못했습니다: $error');
    }
  }

  PushStatus _withoutPermission() =>
      _browser.permission == PushPermission.denied
      ? PushStatus.denied
      : PushStatus.off;

  /// 알림 권한을 묻고, 허용하면 구독해 서버에 등록한다. 버튼을 누른 그 자리에서 기다림 없이 부른다
  Future<PushEnableResult> enable() async {
    final permission = await _browser.requestPermission();
    if (!ref.mounted) return PushEnableResult.failed;
    if (permission != PushPermission.granted) {
      state = _withoutPermission();
      return PushEnableResult.declined;
    }
    return await _register()
        ? PushEnableResult.enabled
        : PushEnableResult.failed;
  }

  /// 구독을 서버에 등록하고 됐는지를 돌려준다
  Future<bool> _register() async {
    final browser = _browser;
    final api = ref.read(pushApiProvider);
    final timezone = ref.read(timezoneProvider.future);
    try {
      var subscription = await browser.getSubscription();
      if (subscription != null &&
          subscription.applicationServerKey != _serverKey) {
        await browser.unsubscribe();
        subscription = null;
      }
      subscription ??= await browser.subscribe(_serverKey!);
      await api.putPushSubscriptionV1PushSubscriptionsPut(
        body: PushSubscriptionUpsert(
          endpoint: subscription.endpoint,
          keys: PushSubscriptionKeys(
            p256dh: subscription.p256dh,
            auth: subscription.auth,
          ),
          // 알림 문구의 언어. 앱 화면과 같다(MoMeetApp의 locale)
          locale: 'ko-KR',
          timezone: await timezone,
        ),
      );
      if (ref.mounted) state = PushStatus.on;
      return true;
    } catch (error) {
      debugPrint('푸시 구독을 등록하지 못했습니다: $error');
      if (ref.mounted) state = PushStatus.off;
      return false;
    }
  }

  /// 내 기기에 시험 알림을 보낸다. 푸시 서버가 받은 기기가 하나라도 있으면 true
  Future<bool> sendTest() async {
    try {
      final sent = await ref.read(pushApiProvider).sendTestPushV1PushTestPost();
      return sent.results.any(
        (result) => result.outcome == PushTestResultOutcome.ok,
      );
    } catch (error) {
      debugPrint('시험 알림을 보내지 못했습니다: $error');
      return false;
    }
  }
}

/// 로그아웃하기 전에 이 브라우저의 구독을 서버와 브라우저에서 지운다. 실패하거나 서버가 [_unregisterTimeout] 안에
/// 답하지 않아도 예외 없이 끝난다. 서버에 남은 구독은 다음에 알림을 보낼 때 지워진다
Future<void> unregisterPush(Ref ref) async {
  final browser = ref.read(pushBrowserProvider);
  if (!browser.isSupported) return;
  final api = ref.read(pushApiProvider);
  try {
    final subscription = await browser.getSubscription();
    if (subscription == null) return;
    try {
      await api
          .deletePushSubscriptionV1PushSubscriptionsDelete(
            body: PushSubscriptionDelete(endpoint: subscription.endpoint),
          )
          .timeout(_unregisterTimeout);
    } finally {
      await browser.unsubscribe();
    }
  } catch (error) {
    debugPrint('푸시 구독을 지우지 못했습니다: $error');
  }
}

const _unregisterTimeout = Duration(seconds: 3);
