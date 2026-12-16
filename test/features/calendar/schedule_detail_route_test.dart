import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momeet/core/analytics/analytics_consent.dart';
import 'package:momeet/core/providers/retry_policy.dart';
import 'package:momeet/features/calendar/presentation/pages/calendar_page.dart';
import 'package:momeet/features/calendar/presentation/pages/schedule_detail_page.dart';
import 'package:momeet/features/calendar/presentation/providers/calendar_providers.dart';
import 'package:momeet/features/calendar/presentation/providers/schedule_detail_providers.dart';
import 'package:momeet/features/calendar/presentation/state/calendar_state.dart';
import 'package:momeet/features/calendar/presentation/widgets/calendar_month_cell_view.dart';
import 'package:momeet/features/calendar/presentation/widgets/schedule_appointment_block.dart';
import 'package:momeet/features/calendar/presentation/widgets/schedule_list_sheet.dart';
import 'package:momeet/features/timer/presentation/providers/timer_providers.dart';
import 'package:momeet/router.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:momeet/shared/providers/api_providers.dart';
import 'package:momeet/shared/providers/friend_providers.dart';

import '../../helpers/fake_rest_clients.dart';
import '../../helpers/auth_harness.dart';
import '../../helpers/schedule_fixtures.dart';
import '../../helpers/sheet_host.dart';

/// 실제 라우터(routerProvider)로 달력에서 일정 상세를 열고 닫을 때 브라우저에 알리는 주소를 본다.
void main() {
  late AuthTestHarness harness;
  late FakeSchedulesClient schedules;

  setUpAll(() async {
    await initializeDateFormatting('ko');
  });

  final day = DateTime(2026, 11, 18);
  final schedule = makeSchedule(
    id: 'schedule-1',
    title: '팀 회의',
    startTime: DateTime(2026, 11, 18, 10).toUtc(),
    endTime: DateTime(2026, 11, 18, 11).toUtc(),
  );
  const detail = '/schedule/schedule-1';

  setUp(() async {
    harness = await AuthTestHarness.create();
    schedules = FakeSchedulesClient([schedule]);
  });

  // 달력은 모바일에서 월 보기의 일정 누르기를 날짜 칸으로 받으므로, 일정을 누르는 테스트는 웹처럼 일정으로 받는
  // 데스크톱 플랫폼에서 돈다
  final webLike = TargetPlatformVariant.only(TargetPlatform.linux);

  /// 앱을 띄우고 라우터를 돌려준다. 처음 화면은 브라우저가 연 주소다
  Future<GoRouter> pumpApp(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ProviderScope(
        retry: appRetry,
        overrides: [
          ...harness.overrides,
          usersApiProvider.overrideWithValue(
            FakeUsersClient(consentRequired: false),
          ),
          schedulesApiProvider.overrideWithValue(schedules),
          calendarSettingsProvider.overrideWith(_November.new),
          currentHolidaysProvider.overrideWith((ref) async => const []),
          friendsProvider.overrideWith((ref) async => const []),
          scheduleTimersProvider(
            'schedule-1',
          ).overrideWith((ref) async => const []),
          timerWsClientProvider.overrideWithValue(null),
          analyticsConsentBridgeProvider.overrideWithValue(
            InMemoryAnalyticsConsentBridge(),
          ),
        ],
        child: Consumer(
          builder: (context, ref, _) => MaterialApp.router(
            routerConfig: ref.watch(routerProvider),
            locale: const Locale('ko', 'KR'),
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [Locale('ko', 'KR'), Locale('en', 'US')],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    return ProviderScope.containerOf(
      tester.element(find.byType(Router<Object>)),
    ).read(routerProvider);
  }

  /// 브라우저 주소창에 알린 주소
  String address(GoRouter router) =>
      router.routeInformationProvider.value.uri.toString();

  /// 달력에서 일정을 눌러 상세를 연다
  Future<void> openFromCalendar(WidgetTester tester, GoRouter router) async {
    expect(find.byType(CalendarPage), findsOneWidget);
    expect(address(router), AppRoute.calendar.path);

    await tester.tap(find.byType(ScheduleAppointmentBlock));
    await tester.pumpAndSettle();

    expect(find.byType(ScheduleDetailPage), findsOneWidget);
    expect(find.text('팀 회의'), findsOneWidget);
    expect(address(router), detail);
  }

  /// 상세가 닫히고 달력이며 주소도 달력이다
  void expectCalendar(GoRouter router) {
    expect(find.byType(ScheduleDetailPage), findsNothing);
    expect(find.byType(CalendarPage), findsOneWidget);
    expect(address(router), AppRoute.calendar.path);
  }

  /// 상세의 뒤로 가기를 누른다
  Future<void> tapBack(WidgetTester tester) async {
    await tester.tap(find.widgetWithIcon(IconButton, Icons.arrow_back));
    await tester.pumpAndSettle();
  }

  testWidgets('달력에서 일정을 누르면 상세를 열고 주소가 상세이며, 뒤로 가면 달력 주소다', (tester) async {
    final router = await pumpApp(tester);
    await openFromCalendar(tester, router);

    await tapBack(tester);

    expectCalendar(router);
  }, variant: webLike);

  testWidgets('상세에서 일정을 지우면 달력으로 돌아가고 주소가 달력이다', (tester) async {
    final router = await pumpApp(tester);
    await openFromCalendar(tester, router);

    await tapVisible(tester, find.widgetWithText(FilledButton, '삭제'));
    await tapVisible(tester, find.widgetWithText(FilledButton, '삭제').last);

    expect(schedules.deleted.single.$1, 'schedule-1');
    expectCalendar(router);
  }, variant: webLike);

  testWidgets('날짜의 일정 목록에서 일정을 누르면 목록을 닫고 상세를 열며 주소가 상세이고, 뒤로 가면 달력 주소다', (
    tester,
  ) async {
    final router = await pumpApp(tester);
    expect(find.byType(CalendarPage), findsOneWidget);
    final cell = find.byWidgetPredicate(
      (widget) => widget is CalendarMonthCellView && widget.date == day,
    );
    await tester.tapAt(tester.getTopRight(cell) + const Offset(-4, 4));
    await tester.pumpAndSettle();
    expect(find.byType(ScheduleListSheet), findsOneWidget);
    expect(address(router), AppRoute.calendar.path);

    await tester.tap(
      find.descendant(
        of: find.byType(ScheduleListSheet),
        matching: find.text('팀 회의'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(ScheduleListSheet), findsNothing);
    expect(find.byType(ScheduleDetailPage), findsOneWidget);
    expect(address(router), detail);

    await tapBack(tester);

    expectCalendar(router);
  });

  testWidgets('상세 주소로 바로 열면 상세이고, 뒤로 가면 달력 주소다', (tester) async {
    tester.binding.platformDispatcher.defaultRouteNameTestValue = detail;
    addTearDown(
      tester.binding.platformDispatcher.clearDefaultRouteNameTestValue,
    );
    final router = await pumpApp(tester);

    expect(find.byType(ScheduleDetailPage), findsOneWidget);
    expect(find.text('팀 회의'), findsOneWidget);
    expect(address(router), detail);

    await tapBack(tester);

    expectCalendar(router);
  });

  testWidgets('상세에서 일정을 지우면 그 일정의 id로 요청한다', (tester) async {
    final router = await pumpApp(tester);
    await openFromCalendar(tester, router);

    await tapVisible(tester, find.widgetWithText(FilledButton, '삭제'));
    await tapVisible(tester, find.widgetWithText(FilledButton, '삭제').last);

    expect(schedules.calls, ['get:schedule-1', 'delete:schedule-1']);
  }, variant: webLike);

  group('반복 일정의 회차', () {
    // 서버는 회차를 돌려줄 때마다 새 id를 붙이므로, 회차는 원본 일정 id와 회차 시작 시각으로만 다시 찾는다
    final instanceStart = DateTime.utc(2026, 11, 18, 5);
    final occurrence =
        makeSchedule(
          id: 'never-sent',
          title: '주간 회의',
          startTime: instanceStart,
          endTime: instanceStart.add(const Duration(hours: 1)),
        ).copyWith(
          parentId: 'series-1',
          instanceStart: instanceStart,
          ownerId: 'me',
        );
    const occurrenceCall = 'series-1@2026-11-18T05:00:00.000Z';
    // 회차 상세는 공유 범위를 보이려고 원본 일정도 읽는다
    const seriesRead = 'get:series-1';

    /// 브라우저 주소의 일정 id와 회차 시작 시각
    (String, DateTime) detailOf(GoRouter router) {
      final segments = router.routeInformationProvider.value.uri.pathSegments;
      expect(segments, hasLength(3));
      expect(segments.first, 'schedule');
      return (segments[1], DateTime.parse(segments[2]));
    }

    /// 달력에서 회차를 눌러 상세를 연다
    Future<GoRouter> openOccurrence(
      WidgetTester tester,
      ScheduleRead occurrence,
    ) async {
      schedules = FakeSchedulesClient([occurrence]);
      final router = await pumpApp(tester);
      await tester.tap(find.byType(ScheduleAppointmentBlock));
      await tester.pumpAndSettle();
      return router;
    }

    testWidgets('달력에서 회차를 누르면 원본 일정과 회차 시작 시각으로 읽어 상세를 열고, 뒤로 가면 달력 주소다', (
      tester,
    ) async {
      final router = await openOccurrence(tester, occurrence);

      expect(find.byType(ScheduleDetailPage), findsOneWidget);
      expect(find.text('주간 회의'), findsOneWidget);
      expect(schedules.calls, ['get:$occurrenceCall', seriesRead]);
      final (id, at) = detailOf(router);
      expect(id, 'series-1');
      expect(at, instanceStart);

      await tapBack(tester);

      expectCalendar(router);
    }, variant: webLike);

    testWidgets('회차 상세의 주소로 다시 열면 같은 회차를 읽는다', (tester) async {
      final router = await openOccurrence(tester, occurrence);
      final location = router.routeInformationProvider.value.uri.toString();
      schedules.calls.clear();

      tester.binding.platformDispatcher.defaultRouteNameTestValue = location;
      addTearDown(
        tester.binding.platformDispatcher.clearDefaultRouteNameTestValue,
      );
      // 새로 띄운 앱이 브라우저 주소로 처음 화면을 연다
      await tester.pumpWidget(const SizedBox());
      await pumpApp(tester);

      expect(find.byType(ScheduleDetailPage), findsOneWidget);
      expect(find.text('주간 회의'), findsOneWidget);
      expect(schedules.calls, ['get:$occurrenceCall', seriesRead]);
    }, variant: webLike);

    for (final (name, location) in [
      ('시차를 붙인 시각', '/schedule/series-1/2026-11-18T14%3A00%3A00%2B09%3A00'),
      ('더하기를 인코딩하지 않은 시각', '/schedule/series-1/2026-11-18T14:00:00+09:00'),
    ]) {
      testWidgets('주소의 회차 시작 시각이 $name이어도 같은 회차를 읽는다', (tester) async {
        schedules = FakeSchedulesClient([occurrence]);
        tester.binding.platformDispatcher.defaultRouteNameTestValue = location;
        addTearDown(
          tester.binding.platformDispatcher.clearDefaultRouteNameTestValue,
        );
        await pumpApp(tester);

        expect(find.text('주간 회의'), findsOneWidget);
        expect(schedules.calls, ['get:$occurrenceCall', seriesRead]);
      });
    }

    testWidgets('주소의 회차 시작 시각을 읽을 수 없으면 원본 일정을 읽는다', (tester) async {
      schedules = FakeSchedulesClient([occurrence]);
      tester.binding.platformDispatcher.defaultRouteNameTestValue =
          '/schedule/series-1/not-a-date';
      addTearDown(
        tester.binding.platformDispatcher.clearDefaultRouteNameTestValue,
      );
      await pumpApp(tester);

      expect(find.byType(ScheduleDetailPage), findsOneWidget);
      expect(schedules.calls, ['get:series-1']);
    });

    testWidgets(
      '같은 반복 일정의 두 회차 중 뒤 회차를 눌러 지우면 그 회차만 지우고, 남은 회차는 제 시작 시각으로 읽는다',
      (tester) async {
        final later = instanceStart.add(const Duration(days: 7));
        schedules = FakeSchedulesClient([
          occurrence,
          occurrence.copyWith(
            id: 'never-sent-2',
            startTime: later,
            endTime: later.add(const Duration(hours: 1)),
            instanceStart: later,
          ),
        ]);
        final router = await pumpApp(tester);
        final blocks = find.byType(ScheduleAppointmentBlock);
        final lower = [
          tester.getCenter(blocks.first),
          tester.getCenter(blocks.last),
        ].reduce((a, b) => a.dy > b.dy ? a : b);

        await tester.tapAt(lower);
        await tester.pumpAndSettle();

        expect(schedules.calls, [
          'get:series-1@2026-11-25T05:00:00.000Z',
          seriesRead,
        ]);
        expect(detailOf(router).$2, later);

        await tapVisible(tester, find.widgetWithText(FilledButton, '삭제'));
        await tapVisible(tester, find.widgetWithText(FilledButton, '삭제').last);

        expect(
          schedules.calls.last,
          'delete:series-1@2026-11-25T05:00:00.000Z',
        );
        expect(schedules.schedules, hasLength(1));

        schedules.calls.clear();
        await tester.tap(find.byType(ScheduleAppointmentBlock));
        await tester.pumpAndSettle();

        expect(schedules.calls, ['get:$occurrenceCall', seriesRead]);
      },
      variant: webLike,
    );

    testWidgets('회차 상세에서 지우면 원본 일정과 회차 시작 시각으로 지우고 달력으로 돌아간다', (tester) async {
      final router = await openOccurrence(tester, occurrence);

      await tapVisible(tester, find.widgetWithText(FilledButton, '삭제'));
      await tapVisible(tester, find.widgetWithText(FilledButton, '삭제').last);

      expect(schedules.calls.last, 'delete:$occurrenceCall');
      expect(schedules.schedules, isEmpty);
      expectCalendar(router);
    }, variant: webLike);

    testWidgets('회차 상세에서 고치면 원본 일정과 회차 시작 시각으로 보낸다', (tester) async {
      await openOccurrence(tester, occurrence);

      await tapVisible(tester, find.widgetWithText(OutlinedButton, '수정'));
      await tester.enterText(
        find.widgetWithText(TextFormField, '주간 회의'),
        '주간 회의 2',
      );
      await tapVisible(tester, find.text('수정').last);

      expect(schedules.calls.where((call) => call.startsWith('patch')), [
        'patch:$occurrenceCall',
      ]);
      expect(schedules.updated.single.$2.title, '주간 회의 2');
    }, variant: webLike);

    testWidgets('회차 상세는 원본 일정 id로 타이머 목록을 읽는다', (tester) async {
      await openOccurrence(tester, occurrence);

      expect(find.byType(ScheduleDetailPage), findsOneWidget);
      expect(schedules.timersRead, ['series-1']);
    }, variant: webLike);

    testWidgets('공유받은 회차를 누르면 원본 일정과 회차 시작 시각으로 읽어 보기만 하는 상세를 연다', (
      tester,
    ) async {
      await openOccurrence(
        tester,
        occurrence.copyWith(ownerId: 'friend-1', isShared: true),
      );

      expect(schedules.calls, ['get:$occurrenceCall']);
      expect(find.text('공유받은 일정이라 보기만 할 수 있습니다'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, '삭제'), findsNothing);
    }, variant: webLike);
  });
}

/// 2026년 11월을 보는 월 보기
class _November extends CalendarSettings {
  @override
  CalendarSettingsState build() => CalendarSettingsState(
    selectedDate: DateTime(2026, 11, 9),
    displayDate: DateTime(2026, 11, 1),
    firstDayOfWeek: DateTime.sunday,
  );
}
