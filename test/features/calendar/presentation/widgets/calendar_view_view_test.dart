import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart' show AsyncData;
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/calendar/presentation/state/calendar_state.dart';
import 'package:momeet/features/calendar/presentation/widgets/calendar_data_source.dart';
import 'package:momeet/features/calendar/presentation/widgets/calendar_month_cell_view.dart';
import 'package:momeet/features/calendar/presentation/widgets/calendar_view_view.dart';
import 'package:momeet/features/calendar/presentation/widgets/marquee_text.dart';
import 'package:momeet/features/calendar/presentation/widgets/schedule_appointment_block.dart';
import 'package:momeet/shared/api/rest/export.dart';

import '../../../../helpers/schedule_fixtures.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ko');
  });

  /// [day](기본 2026년 3월 18일(수))를 보는 월 보기
  Future<void> pumpMonth(
    WidgetTester tester, {
    int? weeks,
    Size size = const Size(360, 640),
    List<ScheduleRead> schedules = const [],
    List<HolidayItem> holidays = const [],
    DateTime? day,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    day ??= DateTime(2026, 3, 18);
    final settings = CalendarSettingsState(
      selectedDate: day,
      displayDate: day,
      firstDayOfWeek: DateTime.sunday,
    );
    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('ko', 'KR'),
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('ko', 'KR')],
        home: Scaffold(
          body: weeks == null
              ? CalendarViewWidgetView(
                  settings: settings,
                  schedules: AsyncData(ScheduleCalendarDataSource(schedules)),
                  holidays: holidays,
                  onRetry: () {},
                  onDisplayDateChanged: (_) {},
                  onMoreTap: (_) {},
                  onDateTap: (_) {},
                  onDragEnd: (_) {},
                  onResizeEnd: (_) {},
                )
              : CalendarViewWidgetView(
                  settings: settings,
                  schedules: AsyncData(ScheduleCalendarDataSource(schedules)),
                  holidays: holidays,
                  onRetry: () {},
                  onDisplayDateChanged: (_) {},
                  onMoreTap: (_) {},
                  onDateTap: (_) {},
                  onDragEnd: (_) {},
                  onResizeEnd: (_) {},
                  monthWeeks: weeks,
                ),
        ),
      ),
    );
    // 흐르는 제목은 계속 움직이므로 애니메이션이 끝나기를 기다리지 않는다
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// 화면 안에 그린 날짜 칸의 날짜. 달력은 넘기기 위해 앞뒤 기간도 화면 밖에 그려 둔다
  List<DateTime> shownDays(WidgetTester tester) {
    final screen = Offset.zero & tester.view.physicalSize;
    return [
      for (final element in find.byType(CalendarMonthCellView).evaluate())
        if (screen.contains(tester.getCenter(find.byWidget(element.widget))))
          (element.widget as CalendarMonthCellView).date,
    ]..sort();
  }

  testWidgets('주 수를 정하지 않으면 월 보기는 보는 날의 달을 여섯 주로 그린다', (tester) async {
    await pumpMonth(tester);

    final days = shownDays(tester);
    expect(days, hasLength(42));
    expect(days.first, DateTime(2026, 3, 1));
    expect(days.last, DateTime(2026, 4, 11));
  });

  testWidgets('월 보기를 두 주로 정하면 보는 날이 든 주부터 두 주만 그린다', (tester) async {
    await pumpMonth(tester, weeks: 2);

    final days = shownDays(tester);
    expect(days, hasLength(14));
    expect(days.first, DateTime(2026, 3, 15));
    expect(days.last, DateTime(2026, 3, 28));
  });

  group('월 보기 일정 막대', () {
    // 3월 18일 하루에 일정 여덟 개
    final schedules = [
      for (var i = 0; i < 8; i++)
        makeSchedule(
          id: 'schedule-$i',
          title: '일정 $i',
          startTime: DateTime(2026, 3, 18, 8 + i),
          endTime: DateTime(2026, 3, 18, 9 + i),
        ),
    ];

    /// 화면 안에 그린 3월 18일 일정 막대(+N 제외)의 높이
    List<double> barHeights(WidgetTester tester) {
      final screen = Offset.zero & tester.view.physicalSize;
      return [
        for (final element in find.byType(ScheduleAppointmentBlock).evaluate())
          if (!(element.widget as ScheduleAppointmentBlock)
                  .details
                  .isMoreAppointmentRegion &&
              screen.contains(tester.getCenter(find.byWidget(element.widget))))
            tester.getSize(find.byWidget(element.widget)).height,
      ];
    }

    // 앱바·도구 줄·하단 바를 뺀 달력 자리의 크기
    for (final (name, size, atLeast) in [
      ('360×780 휴대폰', const Size(360, 566), 2),
      ('390×844 휴대폰', const Size(390, 630), 3),
      ('820×1180 태블릿', const Size(820, 966), 5),
      ('1440×900 데스크톱', const Size(1440, 686), 3),
    ]) {
      testWidgets('$name 달력에서 한 칸에 일정 막대가 $atLeast개 이상 보이고 막대는 한 줄 높이에 가깝다', (
        tester,
      ) async {
        await pumpMonth(tester, size: size, schedules: schedules);

        final heights = barHeights(tester);
        expect(heights.length, greaterThanOrEqualTo(atLeast));
        for (final height in heights) {
          expect(height, inInclusiveRange(17, 22));
        }
      });
    }

    for (final scale in [1.3, 2.0]) {
      testWidgets('글자를 $scale배로 키운 휴대폰 달력에서도 날짜 숫자 아래에 일정 막대가 겹치지 않게 놓인다', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpMonth(
          tester,
          size: const Size(390, 630),
          schedules: schedules,
        );

        final screen = Offset.zero & tester.view.physicalSize;
        final number = find.descendant(
          of: find.byWidgetPredicate(
            (widget) =>
                widget is CalendarMonthCellView &&
                widget.date == DateTime(2026, 3, 18),
          ),
          matching: find.text('18'),
        );
        final shownNumber = number
            .evaluate()
            .map((e) => tester.getRect(find.byWidget(e.widget)))
            .firstWhere((rect) => screen.contains(rect.center));
        final firstBar = find
            .byType(ScheduleAppointmentBlock)
            .evaluate()
            .map((e) => tester.getRect(find.byWidget(e.widget)))
            .where((rect) => screen.contains(rect.center))
            .reduce((a, b) => a.top < b.top ? a : b);

        expect(barHeights(tester), isNotEmpty);
        expect(firstBar.top, greaterThanOrEqualTo(shownNumber.bottom));
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('글자를 두 배로 키운 휴대폰 달력에서도 여러 날에 걸친 막대의 제목이 막대 안에 다 들어간다', (
      tester,
    ) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpMonth(
        tester,
        size: const Size(360, 586),
        schedules: [
          makeSchedule(
            id: 'trip',
            title: '출장',
            startTime: DateTime(2026, 3, 16),
            endTime: DateTime(2026, 3, 20),
          ),
          makeSchedule(
            id: 'meeting',
            title: '회의',
            startTime: DateTime(2026, 3, 17, 9),
            endTime: DateTime(2026, 3, 17, 10),
          ),
        ],
      );

      final screen = Offset.zero & tester.view.physicalSize;
      final bar = find
          .byType(ScheduleAppointmentBlock)
          .evaluate()
          .map((e) => tester.getRect(find.byWidget(e.widget)))
          .firstWhere(
            (rect) => screen.contains(rect.center) && rect.width > 100,
          );
      final title = find
          .text('출장')
          .evaluate()
          .map((e) => e.renderObject! as RenderParagraph)
          .firstWhere(
            (paragraph) => bar.contains(
              paragraph.localToGlobal(paragraph.size.center(Offset.zero)),
            ),
          );
      // 글자 한 줄의 높이가 막대가 글자에 준 높이를 넘지 않는다
      expect(
        title.getMinIntrinsicHeight(double.infinity),
        lessThanOrEqualTo(title.size.height),
      );
    });
  });

  group('흐르는 이름', () {
    /// 화면 안에 그린 [text]의 흐르는 글자가 0.5초 사이에 움직였는지
    Future<bool> flowsOnScreen(WidgetTester tester, String text) async {
      final screen = Offset.zero & tester.view.physicalSize;
      Finder shown() => find.byWidgetPredicate(
        (widget) => widget is MarqueeText && widget.text == text,
      );
      double? shift() {
        for (final element in shown().evaluate()) {
          if (!screen.contains(
            tester.getCenter(find.byWidget(element.widget)),
          )) {
            continue;
          }
          final moving = find.descendant(
            of: find.byWidget(element.widget),
            matching: find.byType(Transform),
          );
          if (moving.evaluate().isEmpty) return null;
          return tester
              .widget<Transform>(moving.first)
              .transform
              .getTranslation()
              .x;
        }
        return null;
      }

      final start = shift();
      await tester.pump(const Duration(milliseconds: 500));
      final end = shift();
      return start != null && end != null && start != end;
    }

    /// 화면 밖에 그려 둔 [text]의 흐르는 글자가 0.5초 사이에 움직였는지
    Future<bool> flowsOffScreen(WidgetTester tester, String text) async {
      final screen = Offset.zero & tester.view.physicalSize;
      List<double> shifts() => [
        for (final element
            in find
                .byWidgetPredicate(
                  (widget) => widget is MarqueeText && widget.text == text,
                )
                .evaluate())
          if (!screen.contains(tester.getCenter(find.byWidget(element.widget))))
            for (final transform in tester.widgetList<Transform>(
              find.descendant(
                of: find.byWidget(element.widget),
                matching: find.byType(Transform),
              ),
            ))
              transform.transform.getTranslation().x,
      ];
      final start = shifts();
      await tester.pump(const Duration(milliseconds: 500));
      final end = shifts();
      return start.isNotEmpty && end.isNotEmpty && start.join() != end.join();
    }

    testWidgets('월 보기에서 넘기기 위해 화면 밖에 그려 둔 다음 달 공휴일 이름은 흐르지 않고, 그 달로 가면 흐른다', (
      tester,
    ) async {
      // 4월 20일은 3월 보기의 여섯 주 밖이고, 달력은 4월 보기를 화면 밖에 그려 둔다
      const name = '부처님 오신 날 대체공휴일';
      const holidays = [
        HolidayItem(
          locdate: '20260420',
          seq: 1,
          dateKind: '01',
          dateName: name,
          isHoliday: true,
        ),
      ];
      await pumpMonth(tester, holidays: holidays);
      expect(await flowsOffScreen(tester, name), isFalse);

      await pumpMonth(tester, holidays: holidays, day: DateTime(2026, 4, 20));
      expect(await flowsOnScreen(tester, name), isTrue);
    });

    testWidgets('두 주만 그리는 월 보기에서도 칸에 다 들어가지 않는 공휴일 이름은 흐른다', (tester) async {
      const name = '부처님 오신 날 대체공휴일';
      await pumpMonth(
        tester,
        weeks: 2,
        holidays: const [
          HolidayItem(
            locdate: '20260318',
            seq: 1,
            dateKind: '01',
            dateName: name,
            isHoliday: true,
          ),
        ],
      );

      expect(await flowsOnScreen(tester, name), isTrue);
    });
  });
}
