import 'package:flutter_test/flutter_test.dart';
import 'package:momeet/features/calendar/presentation/state/calendar_state.dart';
import 'package:momeet/features/calendar/presentation/utils/calendar_date_utils.dart';

void main() {
  group('autoMonthEventsPerDay', () {
    // 기기별 칸(앱바·도구 줄·하단 바를 뺀 달력 자리 ÷ 7, ÷ 6) 크기
    test('칸에서 날짜 자리를 뺀 높이에 읽히는 줄(18 × 배율)이 들어가는 만큼 보인다', () {
      // 360×780 휴대폰
      expect(
        autoMonthEventsPerDay(cellWidth: 51.4, cellHeight: 89.3, textScale: 1),
        3,
      );
      // 390×844 휴대폰
      expect(
        autoMonthEventsPerDay(cellWidth: 55.7, cellHeight: 100, textScale: 1),
        4,
      );
      // 1440×900 데스크톱
      expect(
        autoMonthEventsPerDay(
          cellWidth: 205.7,
          cellHeight: 109.3,
          textScale: 1,
        ),
        4,
      );
    });

    test('글자가 커지면 줄이 커져 덜 보인다', () {
      expect(
        autoMonthEventsPerDay(cellWidth: 100, cellHeight: 96.3, textScale: 1.3),
        2,
      );
      expect(
        autoMonthEventsPerDay(cellWidth: 100, cellHeight: 143, textScale: 1.3),
        4,
      );
    });

    test('좁은 칸은 일정 글자를 덜 키우므로 같은 높이에 더 들어간다', () {
      expect(
        autoMonthEventsPerDay(cellWidth: 46, cellHeight: 115, textScale: 1.3),
        greaterThan(
          autoMonthEventsPerDay(
            cellWidth: 100,
            cellHeight: 115,
            textScale: 1.3,
          ),
        ),
      );
    });

    test('한 줄도 들어가지 않는 칸은 0, 아주 높아도 여섯을 넘지 않는다', () {
      expect(
        autoMonthEventsPerDay(cellWidth: 100, cellHeight: 30, textScale: 1.3),
        0,
      );
      expect(
        autoMonthEventsPerDay(cellWidth: 100, cellHeight: 60, textScale: 1),
        1,
      );
      expect(
        autoMonthEventsPerDay(cellWidth: 100, cellHeight: 500, textScale: 1),
        6,
      );
    });
  });

  group('monthDateRowHeight', () {
    test('날짜 자리는 오늘 동그라미 높이에서 시작해 숫자 줄이 그보다 커지면 따라 커진다', () {
      expect(monthDateRowHeight(1), 28);
      expect(monthDateRowHeight(1.1), 28);
      expect(monthDateRowHeight(1.3), 32);
      expect(monthDateRowHeight(2), 46);
    });
  });

  group('monthChipMaxTextScale', () {
    test('일정 칩에 두 글자와 말줄임이 남는 배율, 최소 1', () {
      expect(monthChipMaxTextScale(43), 1);
      expect(monthChipMaxTextScale(76), 2);
    });
  });

  group('기간', () {
    test('보기마다 그 날이 든 기간의 첫날을 돌려준다', () {
      final day = DateTime(2026, 11, 12, 15);
      expect(
        periodStart(CalendarViewType.month, day, DateTime.sunday),
        DateTime(2026, 11, 1),
      );
      expect(
        periodStart(CalendarViewType.week, day, DateTime.sunday),
        DateTime(2026, 11, 8),
      );
      expect(
        periodStart(CalendarViewType.week, day, DateTime.monday),
        DateTime(2026, 11, 9),
      );
      expect(
        periodStart(CalendarViewType.day, day, DateTime.sunday),
        DateTime(2026, 11, 12),
      );
    });

    test('기간을 앞뒤로 옮기고 달·해 경계를 넘는다', () {
      expect(
        shiftPeriod(CalendarViewType.month, DateTime(2026, 12, 1), 1),
        DateTime(2027, 1, 1),
      );
      expect(
        shiftPeriod(CalendarViewType.week, DateTime(2026, 11, 29), 1),
        DateTime(2026, 12, 6),
      );
      expect(
        shiftPeriod(CalendarViewType.day, DateTime(2026, 3, 1), -1),
        DateTime(2026, 2, 28),
      );
    });

    test('기간 안의 날인지 본다', () {
      expect(
        periodContains(
          CalendarViewType.month,
          DateTime(2026, 11, 1),
          DateTime(2026, 11, 30),
          7,
        ),
        isTrue,
      );
      expect(
        periodContains(
          CalendarViewType.month,
          DateTime(2026, 11, 1),
          DateTime(2026, 12, 1),
          7,
        ),
        isFalse,
      );
    });
  });
}
