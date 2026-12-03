import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:momeet/core/analytics/analytics_consent.dart';
import 'package:momeet/core/auth/oauth/pending_authorization.dart';
import 'package:momeet/core/providers/browser_provider.dart';
import 'package:momeet/core/providers/retry_policy.dart';
import 'package:momeet/features/timer/presentation/providers/timer_providers.dart';
import 'package:momeet/router.dart';
import 'package:momeet/shared/pages/security_warning_page.dart';
import 'package:momeet/shared/providers/api_providers.dart';

import 'helpers/auth_harness.dart';
import 'helpers/fake_rest_clients.dart';

/// 실제 라우터(routerProvider)로 브라우저 주소에서 앱을 열어 보안 경고 화면에 도착하는지 본다.
void main() {
  late AuthTestHarness harness;
  late FakeUsersClient users;

  setUpAll(() async {
    await initializeDateFormatting('ko_KR');
  });

  setUp(() async {
    harness = await AuthTestHarness.create();
    users = FakeUsersClient(consentRequired: false);
  });

  /// 캘린더처럼 불러오기 표시가 계속 도는 화면에서는 pumpAndSettle 대신 잠깐씩 넘긴다.
  Future<void> pumpAWhile(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  /// 브라우저 주소 [address]에서 앱을 연다.
  Future<GoRouter> openAt(
    WidgetTester tester,
    String address, {
    bool settle = true,
  }) async {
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
          browserRouteProvider.overrideWithValue(address),
          isWebProvider.overrideWithValue(true),
          appOriginProvider.overrideWithValue('https://app.example.com'),
        ],
        child: Consumer(
          builder: (context, ref, _) =>
              MaterialApp.router(routerConfig: ref.watch(routerProvider)),
        ),
      ),
    );
    settle ? await tester.pumpAndSettle() : await pumpAWhile(tester);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Router<Object>)),
    );
    return container.read(routerProvider);
  }

  String location(GoRouter router) =>
      router.routerDelegate.currentConfiguration.uri.toString();

  String loginFor(String redirect) =>
      '${AppRoute.login.path}?redirect=${Uri.encodeComponent(redirect)}';

  for (final refused in ['https://other.example/path', '/not/registered']) {
    testWidgets('로그인한 사용자가 돌아갈 곳이 $refused인 로그인 화면을 열면 보안 경고에 그 주소가 보인다', (
      tester,
    ) async {
      final router = await openAt(tester, loginFor(refused));

      expect(
        router.routerDelegate.currentConfiguration.uri.path,
        AppRoute.securityWarning.path,
      );
      expect(find.byType(SecurityWarningPage), findsOneWidget);
      expect(find.text(refused), findsOneWidget);
      expect(harness.redirects, isEmpty);
    });
  }

  testWidgets('보안 경고에서 홈으로 돌아가기를 누르면 홈(/)으로 간다', (tester) async {
    final router = await openAt(tester, loginFor('https://other.example'));
    expect(find.byType(SecurityWarningPage), findsOneWidget);

    await tester.ensureVisible(find.text('홈으로 돌아가기'));
    await tester.tap(find.text('홈으로 돌아가기'));
    await pumpAWhile(tester);

    expect(location(router), AppRoute.calendar.path);
    expect(find.byType(SecurityWarningPage), findsNothing);
  });

  testWidgets('약관 동의 전이면 보안 경고에 머물고, 홈으로 돌아가기를 누르면 동의 화면으로 간다', (tester) async {
    users = FakeUsersClient();
    final router = await openAt(tester, loginFor('https://other.example'));
    expect(find.byType(SecurityWarningPage), findsOneWidget);

    await tester.ensureVisible(find.text('홈으로 돌아가기'));
    await tester.tap(find.text('홈으로 돌아가기'));
    await tester.pumpAndSettle();

    expect(location(router), AppRoute.consent.path);
  });

  testWidgets('돌아갈 곳이 앱에 있으면 보안 경고 없이 그곳으로 간다', (tester) async {
    final router = await openAt(tester, loginFor('/timer/detail'));

    expect(location(router), '/timer/detail');
    expect(find.byType(SecurityWarningPage), findsNothing);
  });

  testWidgets('막은 주소 없이 보안 경고를 열면 주소 칸 없이 머문다', (tester) async {
    final router = await openAt(tester, AppRoute.securityWarning.path);

    expect(location(router), AppRoute.securityWarning.path);
    expect(find.byType(SecurityWarningPage), findsOneWidget);
    expect(find.text('차단된 리다이렉트 경로'), findsNothing);
  });

  for (final refused in ['https://other.example/path', '/not/registered']) {
    testWidgets(
      '로그인하지 않은 사용자가 돌아갈 곳이 $refused인 로그인 화면을 열면 로그인을 시작하지 않고 보안 경고에 그 주소가 보인다',
      (tester) async {
        harness = await AuthTestHarness.create(authenticated: false);
        final router = await openAt(tester, loginFor(refused));

        expect(
          router.routerDelegate.currentConfiguration.uri.path,
          AppRoute.securityWarning.path,
        );
        expect(find.byType(SecurityWarningPage), findsOneWidget);
        expect(find.text(refused), findsOneWidget);
        expect(harness.redirects, isEmpty);
        expect(harness.tab.read(pendingAuthorizationKey), isNull);
      },
    );
  }

  testWidgets('로그인하지 않은 사용자가 보안 경고에서 홈으로 돌아가기를 누르면 처음 화면으로 간다', (tester) async {
    harness = await AuthTestHarness.create(authenticated: false);
    final router = await openAt(tester, loginFor('https://other.example'));
    expect(find.byType(SecurityWarningPage), findsOneWidget);

    await tester.ensureVisible(find.text('홈으로 돌아가기'));
    await tester.tap(find.text('홈으로 돌아가기'));
    await pumpAWhile(tester);

    expect(location(router), AppRoute.landing.path);
  });

  testWidgets('로그인하지 않은 사용자가 돌아갈 곳이 앱에 있는 로그인 화면을 열면 보안 경고 없이 로그인을 시작한다', (
    tester,
  ) async {
    harness = await AuthTestHarness.create(authenticated: false);
    await openAt(tester, loginFor('/timer/detail?id=t1'), settle: false);

    expect(find.byType(SecurityWarningPage), findsNothing);
    expect(harness.redirects, hasLength(1));
  });
}
