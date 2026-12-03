import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momeet/app_route.dart';
import 'package:momeet/core/analytics/analytics_consent.dart';
import 'package:momeet/core/providers/browser_provider.dart';
import 'package:momeet/core/providers/retry_policy.dart';
import 'package:momeet/core/providers/timezone_provider.dart';
import 'package:momeet/features/meeting/presentation/pages/meeting_page.dart';
import 'package:momeet/features/meeting/presentation/widgets/meeting_login_panel.dart';
import 'package:momeet/shared/providers/api_providers.dart';
import 'package:timezone/data/latest.dart' as tz;

import '../../../../helpers/fake_usage_analytics.dart';
import '../../../../helpers/auth_harness.dart';
import '../../meeting_fixtures.dart';

/// 로그인하지 않은 방문자가 모임 화면의 로그인 상자에서 회원이나 게스트로 들어가는 로그인으로 간다
void main() {
  late AuthTestHarness harness;
  late FakeMeetingsClient meetings;
  late FakeUsageAnalytics analytics;

  setUpAll(() async {
    tz.initializeTimeZones();
    await initializeDateFormatting('ko');
  });

  setUp(() async {
    harness = await AuthTestHarness.create(authenticated: false);
    meetings = FakeMeetingsClient(
      meeting: makeMeeting().copyWith(allowGuests: true),
    );
    analytics = FakeUsageAnalytics();
  });

  Future<void> pumpVisitor(
    WidgetTester tester, {
    Size size = const Size(1280, 900),
    AnalyticsConsent? browser,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/meetings/meeting-1',
      routes: [
        GoRoute(
          path: AppRoute.login.path,
          name: AppRoute.login.name,
          builder: (context, state) => Text('로그인 화면 ${state.uri}'),
        ),
        GoRoute(
          path: AppRoute.meeting.path,
          name: AppRoute.meeting.name,
          builder: (context, state) =>
              MeetingPage(meetingId: state.pathParameters['meetingId']!),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        retry: appRetry,
        overrides: [
          ...harness.overrides,
          meetingsApiProvider.overrideWithValue(meetings),
          visibilityApiProvider.overrideWithValue(FakeVisibilityClient()),
          timezoneProvider.overrideWith(() => FixedTimezone('Asia/Seoul')),
          appOriginProvider.overrideWithValue('https://app.example.com'),
          analytics.asOverride,
          analyticsConsentBridgeProvider.overrideWithValue(
            InMemoryAnalyticsConsentBridge(browser),
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder guestButton() => find.descendant(
    of: find.byType(MeetingLoginPanel),
    matching: find.widgetWithText(FilledButton, 'Guest'),
  );
  Finder loginButton() => find.descendant(
    of: find.byType(MeetingLoginPanel),
    matching: find.widgetWithText(FilledButton, '로그인'),
  );

  /// 로그인 화면으로 간 주소
  Uri loginLocation(WidgetTester tester) {
    final text = tester.widget<Text>(find.textContaining('로그인 화면 ')).data!;
    return Uri.parse(text.substring('로그인 화면 '.length));
  }

  group('로그인 상자', () {
    testWidgets('게스트를 받는 모임이면 로그인 옆에 Guest가 있다', (tester) async {
      await pumpVisitor(tester);

      expect(loginButton(), findsOneWidget);
      expect(guestButton(), findsOneWidget);
    });

    testWidgets('게스트를 받지 않는 모임이면 Guest가 없다', (tester) async {
      meetings.meeting = makeMeeting();
      await pumpVisitor(tester);

      expect(guestButton(), findsNothing);
    });

    testWidgets('로그인을 누르면 이 모임으로 돌아오는 회원 로그인으로 간다', (tester) async {
      await pumpVisitor(tester);

      await tester.tap(loginButton());
      await tester.pumpAndSettle();

      expect(loginLocation(tester).queryParameters, {
        'redirect': '/meetings/meeting-1',
      });
    });

    testWidgets('Guest를 누르면 이 모임으로 돌아오는 그 모임의 게스트 로그인으로 간다', (tester) async {
      await pumpVisitor(tester);

      await tester.tap(guestButton());
      await tester.pumpAndSettle();

      expect(loginLocation(tester).queryParameters, {
        'redirect': '/meetings/meeting-1',
        'guest_meeting': 'meeting-1',
      });
    });
  });

  group('좁은 화면의 요청 시트', () {
    Finder inSheet(Finder finder) =>
        find.descendant(of: find.byType(BottomSheet), matching: finder);

    Future<void> openRequest(WidgetTester tester) async {
      await tester.tap(find.widgetWithText(FilledButton, '내 시간 입력하기'));
      await tester.pumpAndSettle();
    }

    testWidgets('게스트를 받는 모임이면 로그인 옆에 Guest와 닉네임·비밀번호만 있으면 된다는 말을 둔다', (
      tester,
    ) async {
      await pumpVisitor(tester, size: const Size(360, 800));
      expect(find.byType(MeetingLoginPanel), findsNothing);

      await openRequest(tester);

      expect(inSheet(find.text('로그인하면 내 시간을 칠할 수 있어요')), findsOneWidget);
      expect(
        inSheet(find.widgetWithText(FilledButton, 'Guest')),
        findsOneWidget,
      );
      expect(
        inSheet(
          find.text(
            '게스트는 가입 없이 닉네임과 비밀번호만 있으면 돼요, 하지만 로그인만큼 강력한 보안을 보장하지 못해요!',
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('시트에서 Guest를 누르면 시트를 닫고 그 모임의 게스트 로그인으로 간다', (tester) async {
      await pumpVisitor(tester, size: const Size(360, 800));
      await openRequest(tester);

      await tester.tap(inSheet(find.widgetWithText(FilledButton, 'Guest')));
      await tester.pumpAndSettle();

      expect(find.byType(BottomSheet), findsNothing);
      expect(
        loginLocation(tester).queryParameters['guest_meeting'],
        'meeting-1',
      );
    });

    testWidgets('시트에서 로그인을 누르면 시트를 닫고 회원 로그인으로 간다', (tester) async {
      await pumpVisitor(tester, size: const Size(360, 800));
      await openRequest(tester);

      await tester.tap(inSheet(find.widgetWithText(FilledButton, '로그인')));
      await tester.pumpAndSettle();

      expect(find.byType(BottomSheet), findsNothing);
      expect(loginLocation(tester).queryParameters, {
        'redirect': '/meetings/meeting-1',
      });
    });

    testWidgets('게스트를 받지 않는 모임이면 시트에 Guest가 없다', (tester) async {
      meetings.meeting = makeMeeting();
      await pumpVisitor(tester, size: const Size(360, 800));
      await openRequest(tester);

      expect(inSheet(find.widgetWithText(FilledButton, 'Guest')), findsNothing);
    });
  });

  group('사용성 분석', () {
    testWidgets('Guest를 고르면 보내고 모임 번호는 담지 않는다', (tester) async {
      await pumpVisitor(tester);

      await tester.tap(guestButton());
      await tester.pumpAndSettle();

      expect(analytics.events, ['meeting_guest_chosen']);
      expect(analytics.sent.where((s) => s.contains('meeting-1')), isEmpty);
    });

    testWidgets('로그인을 고르면 보낸다', (tester) async {
      await pumpVisitor(tester);

      await tester.tap(loginButton());
      await tester.pumpAndSettle();

      expect(analytics.events, ['meeting_login_chosen']);
    });
  });
}
