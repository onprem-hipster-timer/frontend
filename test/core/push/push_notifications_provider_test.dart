import 'dart:async';

import 'package:dio/dio.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momeet/core/providers/auth_provider.dart';
import 'package:momeet/core/providers/my_profile_provider.dart';
import 'package:momeet/core/push/push_browser.dart';
import 'package:momeet/core/push/push_notifications_provider.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:momeet/shared/providers/api_providers.dart';
import 'package:timezone/data/latest.dart' as tz;

import '../../helpers/auth_harness.dart';
import '../../helpers/fake_push.dart';
import '../../helpers/fake_rest_clients.dart';

const _oldEndpoint = 'https://push.example.com/old';
const _newEndpoint = 'https://push.example.com/new';

void main() {
  late AuthTestHarness harness;
  late FakeUsersClient users;
  late PushFakes push;

  setUpAll(tz.initializeTimeZones);

  setUp(() async {
    harness = await AuthTestHarness.create();
    await harness.prefs.setString('user_timezone', 'Asia/Tokyo');
    users = FakeUsersClient(consentRequired: false);
    push = PushFakes();
  });

  ProviderContainer createContainer() {
    final container = ProviderContainer(
      overrides: [
        ...harness.overrides,
        ...push.overrides,
        usersApiProvider.overrideWithValue(users),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  /// 앱을 열고 구독을 맞출 때까지 기다린다
  Future<ProviderContainer> openApp() async {
    final container = createContainer();
    container.listen(pushNotificationsProvider, (_, _) {});
    await pumpEventQueue();
    return container;
  }

  PushStatus statusOf(ProviderContainer container) =>
      container.read(pushNotificationsProvider);

  group('앱 시작: 푸시를 쓰지 않는 경우', () {
    test('로그인하지 않았으면 서버에 묻지 않고 알림을 두지 않는다', () async {
      harness = await AuthTestHarness.create(authenticated: false);
      push.browser.permission = PushPermission.granted;

      final container = await openApp();

      expect(statusOf(container), PushStatus.unavailable);
      expect(push.calls, isEmpty);
    });

    test('게스트면 서버에 묻지 않고 알림을 두지 않는다', () async {
      await harness.stubGuestSession();
      push.browser.permission = PushPermission.granted;

      final container = await openApp();

      expect(container.read(authProvider), isA<AuthGuest>());
      expect(statusOf(container), PushStatus.unavailable);
      expect(push.calls, isEmpty);
    });

    test('약관에 동의하지 않은 회원이면 기다렸다가, 동의하면 구독을 맞춘다', () async {
      users = FakeUsersClient();
      push.browser.permission = PushPermission.granted;
      final container = await openApp();
      expect(push.calls, isEmpty);

      await container
          .read(myProfileProvider.notifier)
          .agree(testConsentVersion);
      await pumpEventQueue();

      expect(statusOf(container), PushStatus.on);
    });

    test('탈퇴를 신청한 회원이면 서버에 묻지 않는다', () async {
      users = FakeUsersClient(consentRequired: false, deletionPending: true);

      await openApp();

      expect(push.calls, isEmpty);
    });

    test('브라우저가 푸시를 지원하지 않으면 서버에 묻지 않고 알림을 두지 않는다', () async {
      push.browser.isSupported = false;

      final container = await openApp();

      expect(statusOf(container), PushStatus.unavailable);
      expect(push.calls, isEmpty);
    });

    test('서버가 푸시를 껐으면 권한이 있어도 구독하지 않고 알림을 두지 않는다', () async {
      push.client.config = const PushConfigRead(
        enabled: false,
        vapidPublicKey: null,
      );
      push.browser.permission = PushPermission.granted;

      final container = await openApp();

      expect(statusOf(container), PushStatus.unavailable);
      expect(push.calls, ['GET 설정']);
    });

    test('서버 설정을 받지 못하면 조용히 넘어가고, 앱을 다시 열면 구독을 맞춘다', () async {
      push.browser.permission = PushPermission.granted;
      push.client.configError = httpError('/v1/push/config', 500);
      expect(statusOf(await openApp()), PushStatus.unavailable);
      expect(push.calls, ['GET 설정']);

      push.client.configError = null;

      expect(statusOf(await openApp()), PushStatus.on);
    });
  });

  group('앱 시작: 권한이 없는 경우', () {
    test('권한을 아직 묻지 않았으면 묻지도 구독하지도 않고 꺼진 상태다', () async {
      final container = await openApp();

      expect(statusOf(container), PushStatus.off);
      expect(push.calls, ['GET 설정']);
    });

    test('권한이 거부됐으면 구독하지 않고 막힌 상태다', () async {
      push.browser.permission = PushPermission.denied;

      final container = await openApp();

      expect(statusOf(container), PushStatus.denied);
      expect(push.calls, ['GET 설정']);
    });

    test('홈 화면에 추가해야 하는 iOS 탭이면 푸시 API가 없어도 추가가 필요한 상태다', () async {
      push.browser
        ..isSupported = false
        ..needsInstall = true;

      final container = await openApp();

      expect(statusOf(container), PushStatus.needsInstall);
      expect(push.calls, ['GET 설정']);
    });
  });

  group('앱 시작: 권한이 있는 경우', () {
    setUp(() => push.browser.permission = PushPermission.granted);

    test('같은 키의 구독이 있으면 새로 구독하지 않고 그 구독을 등록한다', () async {
      push.browser.subscription = testSubscription();

      final container = await openApp();

      expect(statusOf(container), PushStatus.on);
      expect(push.calls, ['GET 설정', 'PUT $_oldEndpoint']);
      expect(
        push.client.registered.single,
        const PushSubscriptionUpsert(
          endpoint: _oldEndpoint,
          keys: PushSubscriptionKeys(p256dh: 'p256dh', auth: 'auth'),
          locale: 'ko-KR',
          timezone: 'Asia/Tokyo',
        ),
      );
    });

    test('앱을 열 때마다 같은 구독을 다시 등록한다', () async {
      push.browser.subscription = testSubscription();

      await openApp();
      await openApp();

      expect(push.client.registered.map((body) => body.endpoint), [
        _oldEndpoint,
        _oldEndpoint,
      ]);
    });

    test('구독이 없으면 서버 키로 구독한 뒤 등록한다', () async {
      final container = await openApp();

      expect(statusOf(container), PushStatus.on);
      expect(push.calls, ['GET 설정', '구독 $testServerKey', 'PUT $_newEndpoint']);
    });

    for (final (name, key) in [('다른 키로 만든', 'old-key'), ('키를 알 수 없는', null)]) {
      test('$name 구독이 있으면 해제하고 서버 키로 다시 구독한 뒤 등록한다', () async {
        push.browser.subscription = testSubscription(serverKey: key);

        final container = await openApp();

        expect(statusOf(container), PushStatus.on);
        expect(push.calls, [
          'GET 설정',
          '구독 해제',
          '구독 $testServerKey',
          'PUT $_newEndpoint',
        ]);
      });
    }

    test('구독하지 못하면 등록하지 않고 꺼진 상태이고, 앱을 다시 열면 등록한다', () async {
      push.browser.subscribeError = StateError('push service error');
      expect(statusOf(await openApp()), PushStatus.off);
      expect(push.client.registered, isEmpty);

      push.browser.subscribeError = null;

      expect(statusOf(await openApp()), PushStatus.on);
      expect(push.client.registered, hasLength(1));
    });

    for (final (name, error) in <(String, Object)>[
      ('서버가 404로 거절하면', httpError('/v1/push/subscriptions', 404)),
      ('서버가 422로 거절하면', httpError('/v1/push/subscriptions', 422)),
      (
        '서버에 닿지 않으면',
        DioException.connectionError(
          requestOptions: RequestOptions(),
          reason: 'offline',
        ),
      ),
    ]) {
      test('$name 꺼진 상태이고, 앱을 다시 열면 만들어 둔 구독을 등록한다', () async {
        push.client.putError = error;
        expect(statusOf(await openApp()), PushStatus.off);

        push.client.putError = null;
        push.calls.clear();

        expect(statusOf(await openApp()), PushStatus.on);
        expect(push.calls, ['GET 설정', 'PUT $_newEndpoint']);
      });
    }

    test('서버 설정을 기다리는 사이 로그인이 끝나 상태가 버려지면 구독하지 않는다', () async {
      final gate = Completer<void>();
      push.client.configGate = gate.future;
      final container = await openApp();
      expect(push.calls, ['GET 설정']);

      container.dispose();
      gate.complete();
      await pumpEventQueue();

      expect(push.calls, ['GET 설정']);
    });
  });

  group('알림 켜기', () {
    PushNotifications notifierOf(ProviderContainer container) =>
        container.read(pushNotificationsProvider.notifier);

    test('누른 그 자리에서 권한을 묻고, 허용하면 구독한 뒤 등록한다', () async {
      final container = await openApp();
      push.calls.clear();

      final result = notifierOf(container).enable();
      // 기다리기 전에 이미 물었다(브라우저는 누른 동작 안에서만 창을 띄운다)
      expect(push.calls, ['권한 묻기']);

      expect(await result, PushEnableResult.enabled);
      expect(statusOf(container), PushStatus.on);
      expect(push.calls, ['권한 묻기', '구독 $testServerKey', 'PUT $_newEndpoint']);
    });

    for (final (name, answer, status) in [
      ('거부하면 막힌 상태가 되고', PushPermission.denied, PushStatus.denied),
      ('고르지 않고 닫으면 꺼진 상태로 남고', PushPermission.undecided, PushStatus.off),
    ]) {
      test('권한을 $name 구독하지 않는다', () async {
        final container = await openApp();
        push.browser.answer = answer;
        push.calls.clear();

        expect(await notifierOf(container).enable(), PushEnableResult.declined);
        expect(statusOf(container), status);
        expect(push.calls, ['권한 묻기']);
      });
    }

    test('등록하지 못하면 꺼진 상태이고, 다시 켜면 만들어 둔 구독을 등록한다', () async {
      final container = await openApp();
      push.client.putError = httpError('/v1/push/subscriptions', 500);
      expect(await notifierOf(container).enable(), PushEnableResult.failed);
      expect(statusOf(container), PushStatus.off);

      push.client.putError = null;
      push.calls.clear();

      expect(await notifierOf(container).enable(), PushEnableResult.enabled);
      expect(push.calls, ['권한 묻기', 'PUT $_newEndpoint']);
    });
  });

  group('시험 알림', () {
    for (final (name, outcomes, sent) in [
      (
        '받은 기기가 하나라도 있으면 보낸 것이다',
        [PushTestResultOutcome.gone, PushTestResultOutcome.ok],
        true,
      ),
      (
        '모든 기기가 받지 못하면 보내지 못한 것이다',
        [PushTestResultOutcome.retry, PushTestResultOutcome.rejected],
        false,
      ),
      ('등록한 기기가 없으면 보내지 못한 것이다', <PushTestResultOutcome>[], false),
    ]) {
      test(name, () async {
        push.client.testOutcomes = outcomes;
        final container = await openApp();

        expect(
          await container.read(pushNotificationsProvider.notifier).sendTest(),
          sent,
        );
      });
    }

    test('요청이 실패하면 예외 없이 보내지 못한 것이다', () async {
      push.client.testError = httpError('/v1/push/test', 404);
      final container = await openApp();

      expect(
        await container.read(pushNotificationsProvider.notifier).sendTest(),
        isFalse,
      );
    });
  });

  group('로그아웃', () {
    Future<ProviderContainer> openSubscribed() async {
      push.browser
        ..permission = PushPermission.granted
        ..subscription = testSubscription();
      final container = await openApp();
      push.calls.clear();
      return container;
    }

    test('로그인 상태인 동안 서버의 구독을 지우고 브라우저 구독을 해제한 뒤 로그아웃한다', () async {
      final container = await openSubscribed();
      final gate = Completer<void>();
      push.client.deleteGate = gate.future;

      final signingOut = container.read(authProvider.notifier).signOut();
      await pumpEventQueue();
      expect(push.calls, ['DELETE $_oldEndpoint']);
      expect(harness.server.revoked, isEmpty);

      gate.complete();
      await signingOut;
      expect(push.calls, ['DELETE $_oldEndpoint', '구독 해제']);
      expect(harness.server.revoked, ['rt-0']);
      expect(container.read(authProvider), isA<AuthUnauthenticated>());
    });

    for (final (name, error) in <(String, Object)>[
      ('서버에 이미 구독이 없어도(404)', httpError('/v1/push/subscriptions', 404)),
      (
        '서버에 닿지 않아도',
        DioException.connectionError(
          requestOptions: RequestOptions(),
          reason: 'offline',
        ),
      ),
    ]) {
      test('$name 브라우저 구독을 해제하고 로그아웃한다', () async {
        final container = await openSubscribed();
        push.client.deleteError = error;

        await container.read(authProvider.notifier).signOut();

        expect(push.calls.last, '구독 해제');
        expect(container.read(authProvider), isA<AuthUnauthenticated>());
      });
    }

    test('서버가 답하지 않으면 3초만 기다리고 로그아웃한다', () async {
      final container = await openSubscribed();
      push.client.deleteGate = Completer<void>().future;

      fakeAsync((async) {
        container.read(authProvider.notifier).signOut();
        async.elapse(const Duration(milliseconds: 2900));
        expect(container.read(authProvider), isA<AuthAuthenticated>());

        async.elapse(const Duration(milliseconds: 200));
        expect(push.calls.last, '구독 해제');
      });
    });

    test('구독이 없으면 서버에 묻지 않고 로그아웃한다', () async {
      final container = await openApp();
      push.calls.clear();

      await container.read(authProvider.notifier).signOut();

      expect(push.calls, isEmpty);
      expect(container.read(authProvider), isA<AuthUnauthenticated>());
    });

    test('게스트가 로그아웃하면 이 브라우저에 남은 구독을 건드리지 않는다', () async {
      await harness.stubGuestSession();
      push.browser.subscription = testSubscription();
      final container = await openApp();

      await container.read(authProvider.notifier).signOut();

      expect(push.calls, isEmpty);
      expect(push.browser.subscription, isNotNull);
    });
  });
}
