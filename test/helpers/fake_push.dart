// 푸시 테스트 도구. 브라우저와 서버가 받은 호출을 한 목록에 순서대로 남긴다.

import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:mocktail/mocktail.dart';
import 'package:momeet/core/push/push_browser.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:momeet/shared/providers/api_providers.dart';

/// 서버가 알려 주는 VAPID 공개 키
const testServerKey = 'server-key';

/// 구독 한 건. 기본은 지금 서버 키로 만든 것이다
BrowserPushSubscription testSubscription({
  String endpoint = 'https://push.example.com/old',
  String? serverKey = testServerKey,
}) => BrowserPushSubscription(
  endpoint: endpoint,
  p256dh: 'p256dh',
  auth: 'auth',
  applicationServerKey: serverKey,
);

/// 권한과 구독을 메모리에 들고 있는 브라우저
class FakePushBrowser implements PushBrowser {
  FakePushBrowser(this.calls);

  final List<String> calls;

  @override
  bool isSupported = true;

  @override
  bool needsInstall = false;

  @override
  PushPermission permission = PushPermission.undecided;

  /// 권한을 물으면 사용자가 고를 값
  PushPermission answer = PushPermission.granted;

  BrowserPushSubscription? subscription;

  /// 설정하면 구독이 이 오류로 실패한다
  Object? subscribeError;

  @override
  Future<PushPermission> requestPermission() async {
    calls.add('권한 묻기');
    return permission = answer;
  }

  @override
  Future<BrowserPushSubscription?> getSubscription() async => subscription;

  @override
  Future<BrowserPushSubscription> subscribe(String applicationServerKey) async {
    calls.add('구독 $applicationServerKey');
    if (subscribeError != null) throw subscribeError!;
    return subscription = testSubscription(
      endpoint: 'https://push.example.com/new',
      serverKey: applicationServerKey,
    );
  }

  @override
  Future<void> unsubscribe() async {
    calls.add('구독 해제');
    subscription = null;
  }
}

/// 받은 구독을 기록하는 [PushClient]
class FakePushClient extends Fake implements PushClient {
  FakePushClient(this.calls);

  final List<String> calls;

  PushConfigRead config = const PushConfigRead(
    enabled: true,
    vapidPublicKey: testServerKey,
  );

  final registered = <PushSubscriptionUpsert>[];
  List<PushTestResultOutcome> testOutcomes = [PushTestResultOutcome.ok];

  /// 설정하면 그 요청이 이 오류로 실패한다
  Object? configError, putError, deleteError, testError;

  /// 설정하면 그 요청은 이것이 끝날 때까지 답하지 않는다
  Future<void>? configGate, putGate, deleteGate, testGate;

  @override
  Future<PushConfigRead> getPushConfigV1PushConfigGet({
    RequestOptions? options,
  }) async {
    calls.add('GET 설정');
    await configGate;
    if (configError != null) throw configError!;
    return config;
  }

  @override
  Future<void> putPushSubscriptionV1PushSubscriptionsPut({
    required PushSubscriptionUpsert body,
    String? userAgent,
    RequestOptions? options,
  }) async {
    calls.add('PUT ${body.endpoint}');
    await putGate;
    if (putError != null) throw putError!;
    registered.add(body);
  }

  @override
  Future<void> deletePushSubscriptionV1PushSubscriptionsDelete({
    required PushSubscriptionDelete body,
    RequestOptions? options,
  }) async {
    calls.add('DELETE ${body.endpoint}');
    await deleteGate;
    if (deleteError != null) throw deleteError!;
  }

  @override
  Future<PushTestRead> sendTestPushV1PushTestPost({
    RequestOptions? options,
  }) async {
    calls.add('POST 시험');
    await testGate;
    if (testError != null) throw testError!;
    return PushTestRead(
      results: [
        for (final outcome in testOutcomes)
          PushTestResult(outcome: outcome, status: null),
      ],
    );
  }
}

/// 호출 기록 하나를 나눠 쓰는 브라우저와 서버
class PushFakes {
  final calls = <String>[];
  late final browser = FakePushBrowser(calls);
  late final client = FakePushClient(calls);

  List<Override> get overrides => [
    pushBrowserProvider.overrideWithValue(browser),
    pushApiProvider.overrideWithValue(client),
  ];
}
