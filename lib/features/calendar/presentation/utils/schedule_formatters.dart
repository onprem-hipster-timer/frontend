import 'package:material_ui/material_ui.dart';
import 'package:momeet/shared/ui/ui.dart';
import 'package:intl/intl.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:momeet/shared/domain/terms.dart';

// ============================================================
// 날짜 유틸리티
// ============================================================

final _dateFormatFull = DateFormat('yyyy년 MM월 dd일 (E)', 'ko');
final _dateFormatShort = DateFormat('yyyy년 MM월 dd일', 'ko');
final _timeFormat = DateFormat('HH:mm', 'ko');
final _dateTimeFormat = DateFormat('yyyy년 MM월 dd일 HH:mm', 'ko');

bool isSameDay(DateTime date1, DateTime date2) {
  return date1.year == date2.year &&
      date1.month == date2.month &&
      date1.day == date2.day;
}

/// 종일 일정인지. 00:00에 시작해 하루 이상 이어지고, 끝이 그날의 마지막 분(23:59, 끝 포함)이거나
/// 다음 날 00:00(끝 미포함)이면 종일이다. 일정 폼은 23:59로 저장한다.
bool isAllDay(DateTime start, DateTime end) {
  if (start.hour != 0 || start.minute != 0) return false;
  final endsAtLastMinute = end.hour == 23 && end.minute == 59;
  final endsAtMidnight = end.hour == 0 && end.minute == 0;
  if (endsAtLastMinute) {
    return !end.isBefore(start.add(const Duration(hours: 23, minutes: 59)));
  }
  return endsAtMidnight && end.difference(start).inHours >= 24;
}

/// [compareDate]가 일정 기간 [startDate, endDate]에 포함되는지 검사합니다.
///
/// 시작일·종료일과 같은 날이거나, 두 날짜 사이에 걸친 멀티-데이 일정을
/// 캘린더 셀에서 올바르게 판별하기 위해 사용합니다.
bool isIncludeDay(DateTime startDate, DateTime endDate, DateTime compareDate) {
  // 종일/자정 종료 일정은 종료 시각(자정)을 exclusive end로 다루므로,
  // 비교 전에 effective end를 하루 당겨 다음 날 셀에 포함되지 않도록 한다.
  final effectiveEnd = isAllDay(startDate, endDate)
      ? endDate.subtract(const Duration(days: 1))
      : endDate;
  return isSameDay(startDate, compareDate) ||
      isSameDay(effectiveEnd, compareDate) ||
      (startDate.isBefore(compareDate) && effectiveEnd.isAfter(compareDate));
}

String formatScheduleTime(ScheduleRead schedule) {
  final start = schedule.startTime.toLocal();
  final end = schedule.endTime.toLocal();

  if (isAllDay(start, end)) {
    if (isSameDay(start, end.subtract(const Duration(days: 1)))) {
      return '${_dateFormatFull.format(start)} 종일';
    } else {
      return '${_dateFormatShort.format(start)} ~ '
          '${_dateFormatShort.format(end.subtract(const Duration(days: 1)))}';
    }
  }

  if (isSameDay(start, end)) {
    return '${_dateFormatFull.format(start)}\n'
        '${_timeFormat.format(start)} ~ ${_timeFormat.format(end)}';
  } else {
    return '${_dateTimeFormat.format(start)} ~\n'
        '${_dateTimeFormat.format(end)}';
  }
}

// ============================================================
// ScheduleState 매핑
// ============================================================

String getScheduleStatusText(ScheduleState state) => switch (state) {
  ScheduleState.planned => '예정',
  ScheduleState.confirmed => '확정',
  ScheduleState.cancelled => '취소',
  ScheduleState.$unknown => '알 수 없음',
};

/// 상태 배지 색상(계획=경고, 확정=성공, 취소=오류, 알 수 없음=흐림).
Color getScheduleStatusColor(BuildContext context, ScheduleState state) {
  final colors = AppColors.of(context);
  final scheme = Theme.of(context).colorScheme;
  return switch (state) {
    ScheduleState.planned => colors.warning,
    ScheduleState.confirmed => colors.success,
    ScheduleState.cancelled => scheme.error,
    ScheduleState.$unknown => scheme.onSurfaceVariant,
  };
}

// ============================================================
// TimerStatus 매핑
// ============================================================

IconData getTimerStatusIcon(TimerStatus status) => switch (status) {
  TimerStatus.notStarted => Icons.hourglass_empty,
  TimerStatus.running => Icons.play_arrow,
  TimerStatus.paused => Icons.pause,
  TimerStatus.completed => Icons.check_circle,
  TimerStatus.cancelled => Icons.cancel,
  TimerStatus.$unknown => Icons.timer,
};

Color getTimerStatusColor(BuildContext context, TimerStatus status) {
  final scheme = Theme.of(context).colorScheme;
  return switch (status) {
    TimerStatus.notStarted => scheme.outline,
    TimerStatus.running => AppColors.of(context).success,
    TimerStatus.paused => AppColors.of(context).warning,
    TimerStatus.completed => scheme.primary,
    TimerStatus.cancelled || TimerStatus.$unknown => scheme.onSurfaceVariant,
  };
}

String getTimerStatusText(TimerStatus status) => switch (status) {
  TimerStatus.notStarted => '시작 전',
  TimerStatus.running => '진행중',
  TimerStatus.paused => '일시정지',
  TimerStatus.completed => Terms.complete,
  TimerStatus.cancelled => '취소',
  TimerStatus.$unknown => '알 수 없음',
};

// ============================================================
// RFC 5545 RRULE 파서
// ============================================================

/// "FREQ=WEEKLY;BYDAY=MO,WE;COUNT=5" → "매주 (월, 수), 5회"
///
/// 일정의 시작을 모를 때 규칙만 풀어 쓴다. 횟수(COUNT)·끝 날짜(UNTIL)는 뒤에 덧붙이고,
/// 매월·매년의 날짜(BYMONTHDAY·BYMONTH)는 날짜로 쓴다. 모르는 단위면 규칙을 그대로 돌려준다.
String parseRecurrenceRule(String rule) {
  final upper = rule.toUpperCase();

  final freqMatch = RegExp(r'FREQ=(\w+)').firstMatch(upper);
  if (freqMatch == null) return rule;

  final freq = freqMatch.group(1);
  final interval = RegExp(r'INTERVAL=(\d+)').firstMatch(upper)?.group(1) ?? '1';
  final intervalNum = int.tryParse(interval) ?? 1;

  final byDay = RegExp(r'BYDAY=([A-Z0-9,+-]+)').firstMatch(upper)?.group(1);
  final monthDay = RegExp(r'BYMONTHDAY=([0-9,-]+)').firstMatch(upper)?.group(1);
  final month = RegExp(r'BYMONTH=([0-9,]+)').firstMatch(upper)?.group(1);
  final dayText = monthDay == null
      ? (byDay == null ? '' : ' ${_translateDays(byDay)}요일')
      : ' ${monthDay.split(',').join(', ')}일';
  final monthText = month == null ? '' : ' ${month.split(',').join(', ')}월';

  final String base;
  switch (freq) {
    case 'DAILY':
      base = intervalNum > 1 ? '$intervalNum일마다' : '매일';
    case 'WEEKLY':
      final days = byDay != null ? ' (${_translateDays(byDay)})' : '';
      base = intervalNum > 1 ? '$intervalNum주마다$days' : '매주$days';
    case 'MONTHLY':
      base = '${intervalNum > 1 ? '$intervalNum개월마다' : '매월'}$dayText';
    case 'YEARLY':
      base = '${intervalNum > 1 ? '$intervalNum년마다' : '매년'}$monthText$dayText';
    default:
      return rule;
  }
  return '$base${_recurrenceEndText(upper)}';
}

/// 규칙의 COUNT는 ", 5회", UNTIL은 ", 2026년 3월 31일까지"
String _recurrenceEndText(String upper) {
  final count = RegExp(r'COUNT=(\d+)').firstMatch(upper)?.group(1);
  if (count != null) return ', $count회';
  final until = RegExp(
    r'UNTIL=(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2}))?',
  ).firstMatch(upper);
  if (until == null) return '';
  int at(int i) => int.parse(until.group(i) ?? '0');
  final local = DateTime.utc(
    at(1),
    at(2),
    at(3),
    at(4),
    at(5),
    at(6),
  ).toLocal();
  return ', ${local.year}년 ${local.month}월 ${local.day}일까지';
}

String _translateDays(String byDay) {
  const dayMap = {
    'MO': '월',
    'TU': '화',
    'WE': '수',
    'TH': '목',
    'FR': '금',
    'SA': '토',
    'SU': '일',
  };
  const ordinals = {
    '1': '첫째 ',
    '2': '둘째 ',
    '3': '셋째 ',
    '4': '넷째 ',
    '-1': '마지막 ',
  };
  return byDay
      .split(',')
      .map((d) {
        final match = RegExp(r'^([+-]?\d*)([A-Z]{2})$').firstMatch(d.trim());
        if (match == null) return d;
        final ordinal = match.group(1)!.replaceFirst('+', '');
        final day = dayMap[match.group(2)] ?? match.group(2)!;
        if (ordinal.isEmpty) return day;
        return '${ordinals[ordinal] ?? '$ordinal번째 '}$day';
      })
      .join(', ');
}
