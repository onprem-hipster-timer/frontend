import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:momeet/core/analytics/analytics_consent.dart';
import 'package:momeet/core/providers/my_profile_provider.dart';
import 'package:momeet/core/providers/retry_policy.dart';
import 'package:momeet/features/auth/presentation/pages/account_deletion_pending_page.dart';
import 'package:momeet/features/auth/presentation/pages/consent_page.dart';
import 'package:momeet/features/auth/presentation/pages/guest_session_page.dart';
import 'package:momeet/features/timer/presentation/providers/timer_providers.dart';
import 'package:momeet/router.dart';
import 'package:momeet/shared/providers/api_providers.dart';

import 'helpers/fake_rest_clients.dart';
import 'helpers/kratos_mocks.dart';

const _title = '6월 1일부터 약관이 바뀝니다';

/// 실제 라우터(routerProvider)로 들어온 회원에게 약관 예고 창을 띄우는지 본다.
///
/// 처음 화면(캘린더)은 불러오기 표시가 계속 돌아 pumpAndSettle 대신 잠깐씩 넘긴다. 옮겨 갈 곳은 다른 기능의
/// 데이터를 부르지 않는 `/timer/detail`을 쓴다.
void main() {
  late KratosTestHarness harness;
  late FakeUsersClient users;

  setUpAll(() async {
    registerKratosFallbacks();
    await initializeDateFormatting('ko_KR');
  });

  setUp(() async {
    harness = await KratosTestHarness.create();
    users = FakeUsersClient(consentRequired: false);
    users.profile = users.profile.copyWith(consentNotice: makeConsentNotice());
  });

  Future<void> pumpAWhile(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<GoRouter> pumpRouter(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: appRetry,
        overrides: [
          ...harness.overrides,
          usersApiProvider.overrideWithValue(users),
          timerWsClientProvider.overrideWithValue(null),
          analyticsConsentBridgeProvider.overrideWithValue(
            InMemoryAnalyticsConsentBridge(),
          ),
        ],
        child: Consumer(
          builder: (context, ref, _) =>
              MaterialApp.router(routerConfig: ref.watch(routerProvider)),
        ),
      ),
    );
    await pumpAWhile(tester);
    return ProviderScope.containerOf(
      tester.element(find.byType(Router<Object>)),
    ).read(routerProvider);
  }

  Future<void> go(WidgetTester tester, GoRouter router, String location) async {
    router.go(location);
    await pumpAWhile(tester);
  }

  group('띄우는 때', () {
    testWidgets('동의를 마친 회원이 앱에 들어오면 확인하지 않은 예고를 띄운다', (tester) async {
      await pumpRouter(tester);

      expect(find.text(_title), findsOneWidget);
    });

    testWidgets('이미 확인한 예고는 띄우지 않는다', (tester) async {
      users.profile = users.profile.copyWith(
        consentNotice: makeConsentNotice(seenAt: DateTime.utc(2099)),
      );
      await pumpRouter(tester);

      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('예고가 없으면 띄우지 않는다', (tester) async {
      users.profile = users.profile.copyWith(consentNotice: null);
      await pumpRouter(tester);

      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('약관 동의가 필요하면 동의 화면에는 띄우지 않고, 동의하고 들어오면 띄운다', (tester) async {
      users.profile = users.profile.copyWith(consentRequired: true);
      await pumpRouter(tester);
      expect(find.byType(ConsentPage), findsOneWidget);
      expect(find.text(_title), findsNothing);

      await tester.tap(find.text('전체 동의'));
      await pumpAWhile(tester);
      await tester.ensureVisible(find.text('동의하고 시작하기'));
      await tester.tap(find.text('동의하고 시작하기'));
      await pumpAWhile(tester);

      expect(find.byType(ConsentPage), findsNothing);
      expect(find.text(_title), findsOneWidget);
    });

    testWidgets('탈퇴를 기다리는 중이면 탈퇴 대기 화면에 띄우지 않는다', (tester) async {
      users.profile = users.profile.copyWith(
        deletionRequestedAt: testDeletionRequestedAt,
        deletionScheduledAt: testDeletionRequestedAt.add(
          const Duration(days: 3),
        ),
      );
      await pumpRouter(tester);

      expect(find.byType(AccountDeletionPendingPage), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('로그인하지 않았으면 띄우지 않는다', (tester) async {
      harness = await KratosTestHarness.create(authenticated: false);
      final router = await pumpRouter(tester);
      await go(tester, router, AppRoute.login.path);

      expect(router.routerDelegate.currentConfiguration.uri.path, '/login');
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('게스트에게는 띄우지 않는다', (tester) async {
      harness.stubGuestSession();
      await pumpRouter(tester);

      expect(find.byType(GuestSessionPage), findsOneWidget);
      expect(find.byType(AlertDialog), findsNothing);
    });
  });

  group('한 번만', () {
    testWidgets('확인하지 않고 닫으면 탭을 옮기거나 탭 화면을 떠났다 돌아와도 다시 띄우지 않고 본 것으로 남기지도 않는다', (
      tester,
    ) async {
      final router = await pumpRouter(tester);
      await tester.tapAt(const Offset(5, 5));
      await pumpAWhile(tester);
      expect(find.byType(AlertDialog), findsNothing);

      await go(tester, router, '/timer/detail');
      await go(tester, router, AppRoute.calendar.path);
      expect(find.byType(AlertDialog), findsNothing);

      await go(tester, router, AppRoute.forgotPassword.path);
      expect(
        router.routerDelegate.currentConfiguration.uri.path,
        AppRoute.forgotPassword.path,
      );
      await go(tester, router, '/timer/detail');

      expect(find.byType(AlertDialog), findsNothing);
      expect(users.noticeSeen, isEmpty);
    });

    testWidgets('확인하지 않고 닫은 뒤 바뀐 프로필을 다시 받아도 다시 띄우지 않는다', (tester) async {
      await pumpRouter(tester);
      await tester.tapAt(const Offset(5, 5));
      await pumpAWhile(tester);

      users.profile = users.profile.copyWith(analyticsConsent: true);
      await ProviderScope.containerOf(
        tester.element(find.byType(Router<Object>)),
      ).read(myProfileProvider.notifier).reload();
      await pumpAWhile(tester);

      expect(users.reads, greaterThan(1));
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('확인을 누르면 그 버전을 본 것으로 남기고 다시 띄우지 않는다', (tester) async {
      final router = await pumpRouter(tester);
      await tester.tap(find.text('확인'));
      await pumpAWhile(tester);

      expect(users.noticeSeen, ['2099-06-01']);
      expect(find.byType(AlertDialog), findsNothing);

      await go(tester, router, '/timer/detail');
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('확인한 뒤에 프로필을 받지 못해도 보던 화면에 그대로 있다', (tester) async {
      await pumpRouter(tester);
      users.readError = httpError('/v1/users/me', 500);

      await tester.tap(find.text('확인'));
      await pumpAWhile(tester);

      expect(users.noticeSeen, ['2099-06-01']);
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.byType(ConsentPage), findsNothing);
    });

    testWidgets('확인을 남기지 못하면 이번 실행에는 다시 띄우지 않는다', (tester) async {
      users.noticeError = httpError('/v1/users/me/consent-notice', 500);
      final router = await pumpRouter(tester);
      await tester.tap(find.text('확인'));
      await pumpAWhile(tester);

      await go(tester, router, '/timer/detail');

      expect(users.noticeSeen, ['2099-06-01']);
      expect(find.byType(AlertDialog), findsNothing);
    });
  });
}
