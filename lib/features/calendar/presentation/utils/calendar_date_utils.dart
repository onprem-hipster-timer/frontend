import 'dart:math' as math;

import 'package:momeet/features/calendar/presentation/state/calendar_state.dart';

// ============================================================
// 캘린더 날짜 계산 유틸리티
// ============================================================

/// SfCalendar 월간 뷰가 한 화면에 그리는 주 수.
///
/// `MonthViewSettings.numberOfWeeksInView`의 기본값(6주)과 일치시켜,
/// 화면에 보이는 다음 달 앞부분 셀까지 조회 범위에 포함되도록 한다.
const int monthWeeksInView = 6;

/// 주 시작 요일([firstDayOfWeek], 1 = 월요일 … 7 = 일요일) 기준으로
/// [date]가 속한 주의 시작일(로컬 자정)을 반환한다.
DateTime startOfWeek(DateTime date, int firstDayOfWeek) {
  final delta = (date.weekday - firstDayOfWeek) % DateTime.daysPerWeek;
  final start = date.subtract(Duration(days: delta));
  return DateTime(start.year, start.month, start.day);
}

/// 뷰 타입별로 캘린더가 조회·표시해야 할 `[start, end)` 날짜 범위를 계산한다.
/// (end는 exclusive)
///
/// 월간/아젠다 뷰는 SfCalendar가 항상 [monthWeeksInView]주를 그리므로,
/// 그 달의 첫 주 시작일부터 6주 전체를 덮어 화면에 보이는 다음 달 앞부분
/// 셀의 일정·휴일도 함께 조회되도록 한다.
(DateTime, DateTime) visibleDateRange({
  required CalendarViewType viewType,
  required int firstDayOfWeek,
  required DateTime displayDate,
}) {
  switch (viewType) {
    case CalendarViewType.day:
      final startDate = DateTime(
        displayDate.year,
        displayDate.month,
        displayDate.day,
      );
      return (startDate, startDate.add(const Duration(days: 1)));
    case CalendarViewType.week:
      final startDate = startOfWeek(displayDate, firstDayOfWeek);
      return (
        startDate,
        startDate.add(const Duration(days: DateTime.daysPerWeek)),
      );
    case CalendarViewType.month:
    case CalendarViewType.agenda:
      final firstOfMonth = DateTime(displayDate.year, displayDate.month, 1);
      final startDate = startOfWeek(firstOfMonth, firstDayOfWeek);
      return (
        startDate,
        startDate.add(
          const Duration(days: DateTime.daysPerWeek * monthWeeksInView),
        ),
      );
    case CalendarViewType.year:
      return (
        DateTime(displayDate.year, 1, 1),
        DateTime(displayDate.year + 1, 1, 1),
      );
  }
}

/// [viewType]으로 볼 때 [date]가 든 기간의 첫날(로컬 자정).
/// 월·아젠다는 그달 1일, 주는 주 시작일, 일은 그날, 연은 1월 1일.
DateTime periodStart(
  CalendarViewType viewType,
  DateTime date,
  int firstDayOfWeek,
) => switch (viewType) {
  CalendarViewType.day => DateTime(date.year, date.month, date.day),
  CalendarViewType.week => startOfWeek(date, firstDayOfWeek),
  CalendarViewType.month ||
  CalendarViewType.agenda => DateTime(date.year, date.month, 1),
  CalendarViewType.year => DateTime(date.year, 1, 1),
};

/// [start]에서 시작하는 기간을 [step]만큼(음수면 이전) 옮긴 기간의 첫날.
DateTime shiftPeriod(CalendarViewType viewType, DateTime start, int step) =>
    switch (viewType) {
      CalendarViewType.day => DateTime(
        start.year,
        start.month,
        start.day + step,
      ),
      CalendarViewType.week => DateTime(
        start.year,
        start.month,
        start.day + DateTime.daysPerWeek * step,
      ),
      CalendarViewType.month ||
      CalendarViewType.agenda => DateTime(start.year, start.month + step, 1),
      CalendarViewType.year => DateTime(start.year + step, 1, 1),
    };

/// [start]에서 시작하는 기간에 [date]가 드는지.
bool periodContains(
  CalendarViewType viewType,
  DateTime start,
  DateTime date,
  int firstDayOfWeek,
) => periodStart(viewType, date, firstDayOfWeek) == start;

/// 폭이 [chipWidth]인 월 보기 일정 칩의 글자 배율 상한(1 이상).
///
/// 칸 폭은 글자 배율을 따르지 않으므로, 11pt 제목이 두 글자와 말줄임(세 글자 폭)은 남는 데까지만
/// 키운다. 10은 칩의 좌우 바깥·안쪽 여백이다.
double monthChipMaxTextScale(double chipWidth) =>
    math.max(1, (chipWidth - 10) / (3 * 11));

/// 월 보기 날짜 칸 위쪽 숫자 자리의 높이. 위 여백 4에 오늘 동그라미(지름 24)와 14pt 숫자 한 줄(본문 줄 높이로
/// 20 × 배율)에 막대와의 틈 2를 더한 것 중 큰 쪽을 더한다. 달력은 이 높이 아래부터 일정 막대를 그린다.
double monthDateRowHeight(double textScale) =>
    4 + math.max(24, 20 * textScale + 2);

/// 월 보기 칸 하나에 읽을 수 있게 들어가는 일정 수(0~6). 0이면 한 줄도 들어가지 않는다.
///
/// 달력은 칸에서 날짜 숫자 자리([monthDateRowHeight])를 뺀 높이를 일정 수로 똑같이 나눈다. 11pt 일정 한
/// 줄은 18 × 칩 글자 배율([monthChipMaxTextScale])은 돼야 읽히므로, 그 줄이 들어가는 만큼 세어 막대가
/// 칸 크기를 따라 그 높이에 가깝게 그려진다.
int autoMonthEventsPerDay({
  required double cellWidth,
  required double cellHeight,
  required double textScale,
}) {
  final minRow = 18 * math.min(textScale, monthChipMaxTextScale(cellWidth));
  return ((cellHeight - monthDateRowHeight(textScale)) / minRow).floor().clamp(
    0,
    6,
  );
}
