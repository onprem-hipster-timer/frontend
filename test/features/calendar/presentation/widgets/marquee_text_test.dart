import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/calendar/presentation/state/calendar_state.dart';
import 'package:momeet/features/calendar/presentation/widgets/calendar_month_cell_view.dart';
import 'package:momeet/features/calendar/presentation/widgets/marquee_text.dart';
import 'package:momeet/features/calendar/presentation/widgets/schedule_appointment_block.dart';
import 'package:syncfusion_flutter_calendar/calendar.dart';

const _long = '분기 보고서 초안을 팀과 함께 검토하고 수정 사항 정리하기';
const _style = TextStyle(fontSize: 11);

Future<void> _pumpText(
  WidgetTester tester, {
  required String text,
  double width = 80,
  bool reduceMotion = false,
  int maxLines = 1,
  bool tickers = true,
}) {
  return tester.pumpWidget(
    MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduceMotion),
        child: Center(
          child: SizedBox(
            width: width,
            child: TickerMode(
              enabled: tickers,
              child: MarqueeText(text, style: _style, maxLines: maxLines),
            ),
          ),
        ),
      ),
    ),
  );
}

/// 흐르는 글자의 가로 이동량. 흐르지 않으면 null
double? _shift(WidgetTester tester, {Finder? within}) {
  final moving = find.descendant(
    of: within ?? find.byType(MarqueeText),
    matching: find.byType(Transform),
  );
  if (moving.evaluate().isEmpty) return null;
  return tester.widget<Transform>(moving.first).transform.getTranslation().x;
}

/// [within] 안의 흐르는 글자가 [after] 동안 왼쪽으로 움직였는지
Future<bool> _moves(
  WidgetTester tester, {
  Finder? within,
  Duration after = const Duration(milliseconds: 500),
}) async {
  await tester.pump();
  final start = _shift(tester, within: within);
  await tester.pump(after);
  final end = _shift(tester, within: within);
  return start != null && end != null && end != start;
}

void main() {
  testWidgets('다 들어가지 않는 글자는 따로 켜지 않아도 왼쪽으로 흐른다', (tester) async {
    await _pumpText(tester, text: _long);
    await tester.pump();
    final start = _shift(tester);
    await tester.pump(const Duration(milliseconds: 500));

    expect(start, isNotNull);
    expect(_shift(tester), lessThan(start!));
    expect(tester.takeException(), isNull);
  });

  testWidgets('다 들어가지 않는 글자는 한참 지나도 멈추지 않고 계속 흐른다', (tester) async {
    await _pumpText(tester, text: _long);
    await tester.pump(const Duration(minutes: 1));

    expect(await _moves(tester), isTrue);
  });

  testWidgets('다 들어가는 글자는 흐르지 않고 그대로 둔다', (tester) async {
    await _pumpText(tester, text: '회의', width: 200);
    await tester.pump(const Duration(seconds: 1));

    expect(_shift(tester), isNull);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('두 줄까지 보이는 글자는 두 줄에 들어가면 흐르지 않는다', (tester) async {
    await _pumpText(tester, text: '분기 보고서 초안 검토', width: 80, maxLines: 2);
    await tester.pump(const Duration(seconds: 1));

    expect(_shift(tester), isNull);
  });

  testWidgets('동작 줄이기가 켜져 있으면 다 들어가지 않는 글자도 흐르지 않고 말줄임으로 둔다', (tester) async {
    await _pumpText(tester, text: _long, reduceMotion: true);
    await tester.pump(const Duration(seconds: 1));

    expect(_shift(tester), isNull);
    expect(tester.hasRunningAnimations, isFalse);
    expect(
      tester.widget<Text>(find.text(_long)).overflow,
      TextOverflow.ellipsis,
    );
  });

  testWidgets('화면 밖에 그려 두어 애니메이션이 꺼진 곳에서는 흐르지 않는다', (tester) async {
    await _pumpText(tester, text: _long, tickers: false);

    expect(await _moves(tester), isFalse);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('흐르는 동안에도 스크린 리더는 제목을 한 번만 읽는다', (tester) async {
    await _pumpText(tester, text: _long);
    await tester.pump();

    expect(find.bySemanticsLabel(_long), findsOneWidget);
  });

  testWidgets('월 보기 일정 블록은 마우스를 올리지 않아도 다 들어가지 않는 제목을 흘린다', (tester) async {
    final appointment = Appointment(
      startTime: DateTime(2026, 11, 9, 9),
      endTime: DateTime(2026, 11, 9, 10),
      subject: _long,
      color: const Color(0xFFB3D4FF),
    );
    final bounds = const Rect.fromLTWH(0, 0, 80, 18);
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox.fromSize(
            size: bounds.size,
            child: ScheduleAppointmentBlock(
              details: CalendarAppointmentDetails(DateTime(2026, 11, 9), [
                appointment,
              ], bounds),
              viewType: CalendarViewType.month,
            ),
          ),
        ),
      ),
    );

    expect(await _moves(tester), isTrue);
  });

  testWidgets('월 보기 칸에 다 들어가지 않는 공휴일 이름은 멈추지 않고 계속 흐른다', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 52,
            height: 90,
            child: CalendarMonthCellView(
              date: DateTime(2026, 5, 25),
              isToday: false,
              isCurrentMonth: true,
              highlightWeekends: true,
              holidayName: '부처님 오신 날 대체공휴일',
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(minutes: 1));

    expect(await _moves(tester), isTrue);
  });
}
