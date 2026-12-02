import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'package:flutter_riverpod/flutter_riverpod.dart' show AsyncData;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/calendar/presentation/state/calendar_state.dart';
import 'package:momeet/features/calendar/presentation/widgets/calendar_data_source.dart';
import 'package:momeet/features/calendar/presentation/widgets/calendar_month_cell_view.dart';
import 'package:momeet/features/calendar/presentation/widgets/calendar_view_view.dart';
import 'package:momeet/features/calendar/presentation/widgets/marquee_text.dart';
import 'package:momeet/shared/api/rest/export.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ko');
  });

  /// [day](기본 2026년 3월 18일(수))를 보는 월 보기
  Future<void> pumpMonth(
    WidgetTester tester, {
    int? weeks,
    List<HolidayItem> holidays = const [],
    DateTime? day,
  }) async {
    tester.view.physicalSize = const Size(360, 640);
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
                  schedules: AsyncData(ScheduleCalendarDataSource(const [])),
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
                  schedules: AsyncData(ScheduleCalendarDataSource(const [])),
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
