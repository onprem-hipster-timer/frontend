import 'dart:async';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:momeet/core/providers/shared_preferences_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:momeet/shared/providers/api_providers.dart';
import 'package:momeet/features/calendar/presentation/state/calendar_state.dart';
import 'package:momeet/features/calendar/presentation/utils/calendar_date_utils.dart';
import 'package:momeet/features/calendar/presentation/widgets/calendar_data_source.dart';
import 'package:momeet/features/calendar/presentation/providers/holiday_provider.dart';
import 'package:momeet/shared/api/rest/export.dart';
export 'schedule_mutations.dart';

part 'calendar_providers.g.dart';

// ============================================================
// 캘린더 설정 Provider (UI 상태)
// ============================================================

/// 캘린더 UI 설정 상태 관리
///
/// 뷰 타입, 선택된 날짜, 표시 설정 등을 관리합니다.
@riverpod
class CalendarSettings extends _$CalendarSettings {
  static const _showHolidaysKey = 'calendar.showHolidays';
  static const _highlightWeekendsKey = 'calendar.highlightWeekends';
  static const _use24HourFormatKey = 'calendar.use24HourFormat';
  static const _firstDayOfWeekKey = 'calendar.firstDayOfWeek';
  static const _monthEventsPerDayKey = 'calendar.monthEventsPerDay';

  /// 기기에 저장한 보기 설정을 읽어 시작한다
  @override
  CalendarSettingsState build() {
    final prefs = ref.read(sharedPreferencesProvider);
    return CalendarSettingsState.initial().copyWith(
      showHolidays: prefs.getBool(_showHolidaysKey) ?? true,
      highlightWeekends: prefs.getBool(_highlightWeekendsKey) ?? true,
      use24HourFormat: prefs.getBool(_use24HourFormatKey) ?? true,
      firstDayOfWeek: prefs.getInt(_firstDayOfWeekKey) ?? DateTime.sunday,
      monthEventsPerDay: prefs.getInt(_monthEventsPerDayKey),
    );
  }

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  void setShowHolidays(bool value) {
    _prefs.setBool(_showHolidaysKey, value);
    state = state.copyWith(showHolidays: value);
  }

  void setHighlightWeekends(bool value) {
    _prefs.setBool(_highlightWeekendsKey, value);
    state = state.copyWith(highlightWeekends: value);
  }

  void setUse24HourFormat(bool value) {
    _prefs.setBool(_use24HourFormatKey, value);
    state = state.copyWith(use24HourFormat: value);
  }

  /// 주 시작 요일을 바꾼다(1 = 월요일, 7 = 일요일). 보는 기간은 고른 날 기준으로 다시 잡는다
  void setFirstDayOfWeek(int weekday) {
    _prefs.setInt(_firstDayOfWeekKey, weekday);
    state = state.copyWith(
      firstDayOfWeek: weekday,
      displayDate: periodStart(state.viewType, state.selectedDate, weekday),
    );
  }

  /// 월 보기 칸에 보일 일정 수. null이면 칸 높이에 맞춘다
  void setMonthEventsPerDay(int? count) {
    if (count == null) {
      _prefs.remove(_monthEventsPerDayKey);
    } else {
      _prefs.setInt(_monthEventsPerDayKey, count);
    }
    state = state.copyWith(monthEventsPerDay: count);
  }

  /// 보기를 바꾼다. 고른 날이 든 기간을 보인다
  void setViewType(CalendarViewType viewType) {
    state = state.copyWith(
      viewType: viewType,
      displayDate: periodStart(
        viewType,
        state.selectedDate,
        state.firstDayOfWeek,
      ),
    );
  }

  /// 날짜를 고른다(달력 칸 누르기). 보는 기간은 그대로 둔다
  void setSelectedDate(DateTime date) {
    state = state.copyWith(selectedDate: date);
  }

  /// 보이는 기간이 바뀐 것을 반영한다(넘기기 등). [date]가 든 기간의 첫날로 둔다
  void setDisplayDate(DateTime date) {
    state = state.copyWith(
      displayDate: periodStart(state.viewType, date, state.firstDayOfWeek),
    );
  }

  /// [date]를 고르고 그날이 든 기간을 보인다(날짜 고르기)
  void goToDate(DateTime date) {
    state = state.copyWith(
      selectedDate: date,
      displayDate: periodStart(state.viewType, date, state.firstDayOfWeek),
    );
  }

  /// 오늘을 고르고 오늘이 든 기간을 보인다
  void goToToday() => goToDate(DateTime.now());

  /// 이전 기간을 보인다. 고른 날은 그대로 둔다
  void goToPrevious() => _shift(-1);

  /// 다음 기간을 보인다. 고른 날은 그대로 둔다
  void goToNext() => _shift(1);

  void _shift(int step) {
    state = state.copyWith(
      displayDate: shiftPeriod(state.viewType, state.displayDate, step),
    );
  }
}

// ============================================================
// 캘린더 필터 Provider
// ============================================================

/// 캘린더 필터 상태 관리
///
/// 태그 필터, 사용자 필터 등을 관리합니다.
@riverpod
class CalendarFilter extends _$CalendarFilter {
  @override
  CalendarFilterState build() => const CalendarFilterState();

  /// 태그 필터 설정
  void setTagFilter(List<String> tagIds) {
    state = state.copyWith(tagIds: tagIds);
  }

  /// 태그 추가
  void addTagFilter(String tagId) {
    if (!state.tagIds.contains(tagId)) {
      state = state.copyWith(tagIds: [...state.tagIds, tagId]);
    }
  }

  /// 태그 제거
  void removeTagFilter(String tagId) {
    state = state.copyWith(
      tagIds: state.tagIds.where((id) => id != tagId).toList(),
    );
  }

  /// 태그 토글
  void toggleTagFilter(String tagId) {
    if (state.tagIds.contains(tagId)) {
      removeTagFilter(tagId);
    } else {
      addTagFilter(tagId);
    }
  }

  /// 필터 초기화
  void clearFilters() {
    state = const CalendarFilterState();
  }

  /// 취소된 일정 표시 토글
  void toggleShowCancelled() {
    state = state.copyWith(showCancelled: !state.showCancelled);
  }
}

// ============================================================
// 일정 데이터 Provider
// ============================================================

/// 현재 표시 범위의 일정 조회. 내 일정과 다른 사람이 공유한 일정(`is_shared`)을 함께 받는다
///
/// CalendarSettings의 displayDate를 기반으로 적절한 범위의 일정을 조회합니다.
@riverpod
Future<List<ScheduleRead>> currentSchedules(Ref ref) async {
  final settings = ref.watch(calendarSettingsProvider);
  final displayDate = settings.displayDate;
  final api = ref.watch(schedulesApiProvider);

  // 뷰 타입에 따라 조회 범위 결정
  final (startDate, endDate) = visibleDateRange(
    viewType: settings.viewType,
    firstDayOfWeek: settings.firstDayOfWeek,
    displayDate: displayDate,
  );

  final response = await api.readSchedulesV1SchedulesGet(
    startDate: startDate.toUtc(),
    endDate: endDate.toUtc(),
    scope: ResourceScope.all,
  );

  return response;
}

/// 할 일의 마감 일정으로 연결할 수 있는 내 일정. 오늘부터 1년 안의 일정 중 반복하지 않고
/// 할 일과 연결되지 않은 것을 시작 순으로 받는다(서버는 반복 일정과 이미 연결된 일정을 거부한다)
///
/// 테스트: test/features/calendar/presentation/pages/schedule_picker_page_test.dart
@riverpod
Future<List<ScheduleRead>> linkableSchedules(Ref ref) async {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final schedules = await ref
      .watch(schedulesApiProvider)
      .readSchedulesV1SchedulesGet(
        startDate: today.toUtc(),
        endDate: DateTime(today.year + 1, today.month, today.day).toUtc(),
        scope: ResourceScope.mine,
      );
  return schedules
      .where(
        (schedule) =>
            schedule.recurrenceRule == null &&
            schedule.parentId == null &&
            schedule.sourceTodoId == null,
      )
      .toList()
    ..sort((a, b) => a.startTime.compareTo(b.startTime));
}

/// 필터링된 일정 목록
///
/// 현재 일정에 필터를 적용한 결과를 반환합니다.
@riverpod
Future<List<ScheduleRead>> filteredSchedules(Ref ref) async {
  final schedules = await ref.watch(currentSchedulesProvider.future);
  final filter = ref.watch(calendarFilterProvider);

  return schedules.where((schedule) {
    // 태그 필터
    if (filter.tagIds.isNotEmpty) {
      final scheduleTags = schedule.tags.toList();
      final hasMatchingTag = scheduleTags.any(
        (tag) => filter.tagIds.contains(tag.id),
      );
      if (!hasMatchingTag) return false;
    }

    // 취소된 일정 필터
    if (!filter.showCancelled && schedule.state == ScheduleState.cancelled) {
      return false;
    }

    return true;
  }).toList();
}

/// 현재 표시 중인 캘린더 범위의 휴일 조회
///
/// CalendarSettings의 displayDate를 기반으로 필요한 연도의 휴일을 조회합니다.
/// 월간/주간 뷰에서 여러 연도에 걸칠 수 있는 경우를 고려합니다.
@riverpod
Future<List<HolidayItem>> currentHolidays(Ref ref) async {
  final settings = ref.watch(calendarSettingsProvider);
  if (!settings.showHolidays) return const [];
  final displayDate = settings.displayDate;

  // 뷰 타입에 따라 필요한 연도 범위 결정
  final (startDate, endDate) = visibleDateRange(
    viewType: settings.viewType,
    firstDayOfWeek: settings.firstDayOfWeek,
    displayDate: displayDate,
  );

  // 필요한 연도들 추출
  final years = <int>{};
  var currentYear = startDate.year;
  while (currentYear <= endDate.year) {
    years.add(currentYear);
    currentYear++;
  }

  // 모든 연도의 휴일 병합
  final allHolidays = <HolidayItem>[];
  for (final year in years) {
    final yearHolidays = await ref.watch(holidaysProvider(year).future);
    allHolidays.addAll(yearHolidays);
  }

  // 표시 범위 내의 휴일만 필터링
  return allHolidays.where((holiday) {
    final holidayDate = parseHolidayDate(holiday.locdate);
    return holidayDate != null &&
        holidayDate.isAfter(startDate.subtract(const Duration(days: 1))) &&
        holidayDate.isBefore(endDate);
  }).toList();
}

/// 일정 전용 캘린더 데이터 소스 Provider
///
/// 휴일을 제외한 사용자 일정만으로 DataSource를 생성합니다.
/// 휴일은 UI에서 별도로 표시됩니다.
@riverpod
Future<ScheduleCalendarDataSource> scheduleOnlyDataSource(Ref ref) async {
  final schedules = await ref.watch(filteredSchedulesProvider.future);
  return ScheduleCalendarDataSource(schedules);
}
