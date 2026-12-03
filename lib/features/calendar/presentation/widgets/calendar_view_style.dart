import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/calendar/presentation/utils/calendar_date_utils.dart';
import 'package:momeet/features/calendar/presentation/providers/holiday_provider.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:momeet/shared/ui/ui.dart';
import 'package:syncfusion_flutter_calendar/calendar.dart';

// 달력 패키지는 넘긴 글자 스타일을 테마 없이 그대로 그리므로 모두 앱 글꼴([AppTheme.font])에서 시작한다

// 달력 화면(CalendarViewWidget)이 SfCalendar에 넘기는 보기별 스타일 설정

ViewHeaderStyle calendarViewHeaderStyle(ColorScheme colorScheme) =>
    ViewHeaderStyle(
      backgroundColor: colorScheme.surfaceContainerHighest.withValues(
        alpha: 0.5,
      ),
      dayTextStyle: AppTheme.font.copyWith(
        color: colorScheme.onSurface.withValues(alpha: 0.7),
        fontSize: 12,
        fontWeight: FontWeight.w500,
      ),
      dateTextStyle: AppTheme.font.copyWith(
        color: colorScheme.onSurface,
        fontSize: 14,
        fontWeight: FontWeight.w600,
      ),
    );

/// [eventsPerDay]는 월 칸 하나에 보일 일정 수. 0이면 점으로만 보인다. [weeks]는 그리는 주 수다
MonthViewSettings calendarMonthViewSettings(
  ColorScheme colorScheme,
  int eventsPerDay, {
  int weeks = monthWeeksInView,
}) => MonthViewSettings(
  numberOfWeeksInView: weeks,
  showAgenda: false,
  // 일정 한 줄도 들어가지 않는 낮은 칸은 일정 막대 대신 점으로 있다는 것만 보인다
  appointmentDisplayMode: eventsPerDay == 0
      ? MonthAppointmentDisplayMode.indicator
      : MonthAppointmentDisplayMode.appointment,
  appointmentDisplayCount: eventsPerDay == 0 ? 1 : eventsPerDay,
  monthCellStyle: MonthCellStyle(
    textStyle: AppTheme.font.copyWith(
      color: colorScheme.onSurface,
      fontSize: 14,
    ),
    trailingDatesTextStyle: AppTheme.font.copyWith(
      color: colorScheme.onSurface.withValues(alpha: 0.4),
      fontSize: 14,
    ),
    leadingDatesTextStyle: AppTheme.font.copyWith(
      color: colorScheme.onSurface.withValues(alpha: 0.4),
      fontSize: 14,
    ),
    backgroundColor: colorScheme.surface,
    todayBackgroundColor: colorScheme.primary.withValues(alpha: 0.1),
  ),
  showTrailingAndLeadingDates: true,
);

/// 월 보기 오늘 글자 스타일. 날짜 칸은 따로 그리므로(CalendarMonthCellView) 달력이 일정 막대 위에 비우는
/// 높이(이 줄 높이 + 18)를 날짜 숫자 자리([monthDateRowHeight])에 맞추는 데만 쓴다. 일·주 보기는 오늘 날짜
/// 머리글을 이 스타일로 그리므로 월 보기에만 넘긴다
TextStyle calendarMonthTodayTextStyle(TextScaler textScaler) {
  const fontSize = 10.0;
  return AppTheme.font.copyWith(
    fontSize: fontSize,
    height:
        (monthDateRowHeight(textScaler.scale(1)) - 18) /
        textScaler.scale(fontSize),
  );
}

/// 한 시간 칸은 글자 배율만큼 높여 큰 글자에서도 한 시간 일정에 제목과 시간이 들어가게 한다
TimeSlotViewSettings calendarTimeSlotViewSettings(
  ColorScheme colorScheme, {
  required bool use24HourFormat,
  required TextScaler textScaler,
}) => TimeSlotViewSettings(
  startHour: 0,
  endHour: 24,
  timeIntervalHeight: textScaler.scale(60),
  timeFormat: use24HourFormat ? 'HH:mm' : 'h:mm a',
  timeTextStyle: AppTheme.font.copyWith(
    color: colorScheme.onSurface.withValues(alpha: 0.6),
    fontSize: 11,
  ),
  timeRulerSize: 60,
  dayFormat: 'EEE',
  dateFormat: 'd',
);

ScheduleViewSettings calendarScheduleViewSettings(ColorScheme colorScheme) =>
    ScheduleViewSettings(
      appointmentTextStyle: AppTheme.font.copyWith(
        color: colorScheme.onPrimary,
        fontSize: 13,
      ),
      dayHeaderSettings: DayHeaderSettings(
        dayFormat: 'EEEE',
        width: 70,
        dayTextStyle: AppTheme.font.copyWith(
          color: colorScheme.primary,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
        dateTextStyle: AppTheme.font.copyWith(
          color: colorScheme.primary,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
      weekHeaderSettings: WeekHeaderSettings(
        startDateFormat: 'MMM d',
        endDateFormat: 'MMM d, yyyy',
        textAlign: TextAlign.center,
        backgroundColor: colorScheme.surfaceContainerHighest.withValues(
          alpha: 0.3,
        ),
      ),
      monthHeaderSettings: MonthHeaderSettings(
        monthFormat: 'MMMM yyyy',
        height: 50,
        backgroundColor: colorScheme.surfaceContainerHighest,
        textAlign: TextAlign.center,
        monthTextStyle: AppTheme.font.copyWith(
          color: colorScheme.onSurface,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
    );

BoxDecoration calendarSelectionDecoration(ColorScheme colorScheme) =>
    BoxDecoration(
      color: colorScheme.primary.withValues(alpha: 0.1),
      border: Border.all(color: colorScheme.primary, width: 1.5),
      borderRadius: AppRadius.smAll,
    );

/// 일·주 보기에서 공휴일 하루를 [color]로 옅게 칠하고 이름을 쓰는 구역
List<TimeRegion> calendarHolidayRegions(
  List<HolidayItem> holidays,
  Color color,
) => [
  for (final holiday in holidays)
    if (holiday.isHoliday)
      if (parseHolidayDate(holiday.locdate) case final date?)
        TimeRegion(
          startTime: date,
          endTime: date.add(const Duration(days: 1)),
          text: holiday.dateName,
          color: color.withValues(alpha: 0.1),
          enablePointerInteraction: false,
          textStyle: AppTheme.font.copyWith(
            color: color,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
];
