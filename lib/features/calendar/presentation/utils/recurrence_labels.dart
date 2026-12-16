import 'package:momeet/features/calendar/domain/recurrence.dart';
import 'package:momeet/features/calendar/presentation/utils/schedule_formatters.dart';

/// 반복 고르기의 선택지. 요일·날짜는 일정의 시작에서 정해진다
enum RecurrencePreset { none, daily, weekly, monthly, yearly, weekdays, custom }

const _dayNames = ['월', '화', '수', '목', '금', '토', '일'];

/// [value]가 어느 선택지인지. 선택지로 나타낼 수 없으면 [RecurrencePreset.custom]
RecurrencePreset presetOf(ScheduleRecurrence value, DateTime anchor) {
  final RepeatRule rule;
  switch (value) {
    case NoRecurrence():
      return RecurrencePreset.none;
    case RawRecurrence():
      return RecurrencePreset.custom;
    case RepeatRule():
      rule = value;
  }
  if (rule.interval != 1) return RecurrencePreset.custom;
  final days = rule.weekdaysFor(anchor);
  return switch (rule.freq) {
    RecurrenceFreq.daily => RecurrencePreset.daily,
    RecurrenceFreq.weekly when days.isEmpty => RecurrencePreset.weekly,
    RecurrenceFreq.weekly when _sameSet(days, RepeatRule.weekdaySet) =>
      RecurrencePreset.weekdays,
    RecurrenceFreq.monthly => RecurrencePreset.monthly,
    RecurrenceFreq.yearly => RecurrencePreset.yearly,
    _ => RecurrencePreset.custom,
  };
}

/// [preset]을 골랐을 때의 반복. 끝은 [end]를 이어 쓴다. 직접 설정은 따로 고르므로 null
ScheduleRecurrence? presetValue(RecurrencePreset preset, RecurrenceEnd end) =>
    switch (preset) {
      RecurrencePreset.none => const NoRecurrence(),
      RecurrencePreset.daily => RepeatRule(RecurrenceFreq.daily, end: end),
      RecurrencePreset.weekly => RepeatRule(RecurrenceFreq.weekly, end: end),
      RecurrencePreset.monthly => RepeatRule(RecurrenceFreq.monthly, end: end),
      RecurrencePreset.yearly => RepeatRule(RecurrenceFreq.yearly, end: end),
      RecurrencePreset.weekdays => RepeatRule(
        RecurrenceFreq.weekly,
        weekdays: RepeatRule.weekdaySet,
        end: end,
      ),
      RecurrencePreset.custom => null,
    };

/// 선택지 이름. 요일·날짜는 [anchor](일정의 시작)에서 가져온다
String presetLabel(RecurrencePreset preset, DateTime anchor) {
  final at = anchor.toLocal();
  return switch (preset) {
    RecurrencePreset.none => '반복 안 함',
    RecurrencePreset.daily => '매일',
    RecurrencePreset.weekly => '매주 ${_dayNames[at.weekday - 1]}요일',
    RecurrencePreset.monthly => '매월 ${at.day}일',
    RecurrencePreset.yearly => '매년 ${at.month}월 ${at.day}일',
    RecurrencePreset.weekdays => '평일(월~금)',
    RecurrencePreset.custom => '직접 설정',
  };
}

/// 반복 칸에 보일 글. 선택지면 그 이름, 아니면 규칙을 풀어 쓴다
String recurrenceLabel(ScheduleRecurrence value, DateTime anchor) {
  final preset = presetOf(value, anchor);
  return switch (value) {
    RepeatRule() when preset == RecurrencePreset.custom => _ruleSummary(
      value,
      anchor.toLocal(),
    ),
    RawRecurrence(:final rule) => parseRecurrenceRule(rule),
    _ => presetLabel(preset, anchor),
  };
}

/// 종료 칸에 보일 글
String recurrenceEndLabel(RecurrenceEnd end) => switch (end) {
  RecurrenceForever() => '계속 반복',
  RecurrenceUntil(:final date) => '${date.year}년 ${date.month}월 ${date.day}일까지',
  RecurrenceCount(:final count) => '$count회',
};

/// 일정 상세에 보일 반복. 끝이 있으면 덧붙인다
String recurrenceSummary(ScheduleRecurrence value, DateTime anchor) {
  final label = recurrenceLabel(value, anchor);
  return switch (value) {
    RepeatRule(:final end) when end is! RecurrenceForever =>
      '$label, ${recurrenceEndLabel(end)}',
    _ => label,
  };
}

/// 요일 이름을 월요일부터 가운뎃점으로 잇는다
String weekdayNames(Iterable<int> weekdays) =>
    (weekdays.toList()..sort()).map((d) => _dayNames[d - 1]).join('·');

/// 짧은 요일 이름(월~일)
String weekdayName(int weekday) => _dayNames[weekday - 1];

String _ruleSummary(RepeatRule rule, DateTime at) {
  final n = rule.interval;
  final days = rule.weekdaysFor(at);
  return switch (rule.freq) {
    RecurrenceFreq.daily => n == 1 ? '매일' : '$n일마다',
    RecurrenceFreq.weekly =>
      '${n == 1 ? '매주' : '$n주마다'} '
          '${days.isEmpty ? '${weekdayName(at.weekday)}요일' : weekdayNames(days)}',
    RecurrenceFreq.monthly => '${n == 1 ? '매월' : '$n개월마다'} ${at.day}일',
    RecurrenceFreq.yearly =>
      '${n == 1 ? '매년' : '$n년마다'} ${at.month}월 ${at.day}일',
  };
}

bool _sameSet(Set<int> a, Set<int> b) =>
    a.length == b.length && a.containsAll(b);

/// 시작을 [from]에서 [to]로 옮긴 뒤의 반복
///
/// 끝 날짜가 새 시작 날짜보다 이르면 시작 날짜로 민다([endPushed]). 시작에서 요일·날짜를 가져오는
/// 반복은 그대로 새 시작을 따르고, 그래서 반복 칸의 글이 바뀌면 [labelChanged]다.
({ScheduleRecurrence value, bool labelChanged, bool endPushed})
recurrenceForNewStart(ScheduleRecurrence value, DateTime from, DateTime to) {
  final labelChanged =
      value is! NoRecurrence &&
      recurrenceLabel(value, from) != recurrenceLabel(value, to);
  final local = to.toLocal();
  final startDay = DateTime(local.year, local.month, local.day);
  if (value case RepeatRule(
    end: RecurrenceUntil(:final date),
  ) when date.isBefore(startDay)) {
    return (
      value: value.copyWith(end: RecurrenceUntil(startDay)),
      labelChanged: labelChanged,
      endPushed: true,
    );
  }
  return (value: value, labelChanged: labelChanged, endPushed: false);
}
