import 'package:flutter/foundation.dart';

/// 반복 단위. [token]은 RRULE의 FREQ 값이다
enum RecurrenceFreq {
  daily('DAILY'),
  weekly('WEEKLY'),
  monthly('MONTHLY'),
  yearly('YEARLY');

  const RecurrenceFreq(this.token);

  final String token;
}

/// 반복이 끝나는 때
sealed class RecurrenceEnd {
  const RecurrenceEnd();
}

/// 끝없이 반복한다
final class RecurrenceForever extends RecurrenceEnd {
  const RecurrenceForever();

  @override
  bool operator ==(Object other) => other is RecurrenceForever;

  @override
  int get hashCode => (RecurrenceForever).hashCode;
}

/// [date](그 기기 시간대의 날짜)의 마지막 순간까지 반복한다. 서버에는 `recurrence_end`로 보낸다
final class RecurrenceUntil extends RecurrenceEnd {
  RecurrenceUntil(DateTime date)
    : date = DateTime(date.year, date.month, date.day);

  final DateTime date;

  /// 서버에 보낼 `recurrence_end`. 그날 23:59:59를 UTC로 바꾼 값이다
  DateTime get endTime =>
      DateTime(date.year, date.month, date.day, 23, 59, 59).toUtc();

  @override
  bool operator ==(Object other) =>
      other is RecurrenceUntil && other.date == date;

  @override
  int get hashCode => date.hashCode;
}

/// [count]번 반복한다. 규칙의 COUNT로 보낸다
final class RecurrenceCount extends RecurrenceEnd {
  const RecurrenceCount(this.count) : assert(count > 0);

  final int count;

  @override
  bool operator ==(Object other) =>
      other is RecurrenceCount && other.count == count;

  @override
  int get hashCode => count.hashCode;
}

/// 서버에 보내는 반복 칸 두 개(`recurrence_rule`, `recurrence_end`)
typedef RecurrenceFields = ({String? rule, DateTime? end});

/// 일정의 반복. 일정 폼이 고르고 서버의 `recurrence_rule`·`recurrence_end`와 오간다
///
/// 서버는 반복을 UTC 시각의 시작([anchor])에서 펼친다. 그래서 요일(BYDAY)은 UTC 날짜로 옮겨 적고,
/// 같은 요일·날짜가 시작에서 정해지는 반복(매주 그 요일, 매월 그날 등)은 요일·날짜를 적지 않는다.
///
/// 테스트: test/features/calendar/domain/recurrence_test.dart
sealed class ScheduleRecurrence {
  const ScheduleRecurrence();

  /// 서버 값으로 만든다. 폼이 고를 수 없는 규칙은 [RawRecurrence]로 그대로 둔다
  factory ScheduleRecurrence.fromFields(
    String? rule,
    DateTime? end, {
    required DateTime anchor,
  }) {
    if (rule == null || rule.trim().isEmpty) return const NoRecurrence();
    return RepeatRule._tryParse(rule, end, anchor) ?? RawRecurrence(rule, end);
  }

  /// 서버에 보낼 값. [anchor]는 반복의 첫 시작이다
  RecurrenceFields toFields(DateTime anchor);
}

/// 반복하지 않는다
final class NoRecurrence extends ScheduleRecurrence {
  const NoRecurrence();

  @override
  RecurrenceFields toFields(DateTime anchor) => (rule: null, end: null);

  @override
  bool operator ==(Object other) => other is NoRecurrence;

  @override
  int get hashCode => (NoRecurrence).hashCode;
}

/// 폼이 고를 수 없는 규칙. 다른 반복을 고르기 전까지 받은 그대로 둔다
final class RawRecurrence extends ScheduleRecurrence {
  const RawRecurrence(this.rule, this.end);

  final String rule;
  final DateTime? end;

  @override
  RecurrenceFields toFields(DateTime anchor) => (rule: rule, end: end);

  @override
  bool operator ==(Object other) =>
      other is RawRecurrence && other.rule == rule && other.end == end;

  @override
  int get hashCode => Object.hash(rule, end);
}

/// 폼이 고를 수 있는 반복: [interval]마다 [freq]로, 매주면 [weekdays]에 반복하고 [end]에 끝난다
///
/// [weekdays]는 그 기기 시간대의 요일([DateTime.monday]~[DateTime.sunday])이다.
/// 비었거나 시작 요일 하나뿐이면 시작 요일에 반복한다.
final class RepeatRule extends ScheduleRecurrence {
  const RepeatRule(
    this.freq, {
    this.interval = 1,
    this.weekdays = const {},
    this.end = const RecurrenceForever(),
  }) : assert(interval > 0);

  final RecurrenceFreq freq;
  final int interval;
  final Set<int> weekdays;
  final RecurrenceEnd end;

  /// 평일(월~금)
  static const weekdaySet = {
    DateTime.monday,
    DateTime.tuesday,
    DateTime.wednesday,
    DateTime.thursday,
    DateTime.friday,
  };

  RepeatRule copyWith({
    RecurrenceFreq? freq,
    int? interval,
    Set<int>? weekdays,
    RecurrenceEnd? end,
  }) => RepeatRule(
    freq ?? this.freq,
    interval: interval ?? this.interval,
    weekdays: weekdays ?? this.weekdays,
    end: end ?? this.end,
  );

  /// 매주 반복할 요일. 시작 요일만이면 비운다(시작에서 정해진다)
  Set<int> weekdaysFor(DateTime anchor) {
    if (freq != RecurrenceFreq.weekly) return const {};
    final local = anchor.toLocal();
    final onlyStart = weekdays.length == 1 && weekdays.single == local.weekday;
    return onlyStart ? const {} : weekdays;
  }

  @override
  RecurrenceFields toFields(DateTime anchor) {
    final shift = _utcDayShift(anchor);
    final days = weekdaysFor(anchor).toList()..sort();
    final end = this.end;
    final parts = [
      'FREQ=${freq.token}',
      if (interval > 1) 'INTERVAL=$interval',
      if (days.isNotEmpty)
        'BYDAY=${days.map((d) => _dayTokens[(d - 1 + shift) % 7]).join(',')}',
      if (end is RecurrenceCount) 'COUNT=${end.count}',
    ];
    return (
      rule: parts.join(';'),
      end: end is RecurrenceUntil ? end.endTime : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is RepeatRule &&
      other.freq == freq &&
      other.interval == interval &&
      setEquals(other.weekdays, weekdays) &&
      other.end == end;

  @override
  int get hashCode =>
      Object.hash(freq, interval, Object.hashAllUnordered(weekdays), end);

  static RepeatRule? _tryParse(
    String rule,
    DateTime? endField,
    DateTime anchor,
  ) {
    final fields = _splitRule(rule);
    if (fields == null) return null;
    const known = {
      'FREQ',
      'INTERVAL',
      'BYDAY',
      'BYMONTHDAY',
      'BYMONTH',
      'COUNT',
      'UNTIL',
      'WKST',
    };
    if (!known.containsAll(fields.keys)) return null;
    if (fields['WKST'] case final wkst? when wkst != 'MO') return null;

    var freq = RecurrenceFreq.values
        .where((f) => f.token == fields['FREQ'])
        .firstOrNull;
    if (freq == null) return null;
    final interval = _positiveInt(fields['INTERVAL'] ?? '1');
    if (interval == null) return null;

    final utc = anchor.toUtc();
    if (!_byMonthMatches(freq, fields, utc)) return null;

    var weekdays = <int>{};
    if (fields['BYDAY'] case final byDay?) {
      // 매일 + 요일은 매주 그 요일과 같다
      if (freq == RecurrenceFreq.daily && interval == 1) {
        freq = RecurrenceFreq.weekly;
      }
      if (freq != RecurrenceFreq.weekly) return null;
      final shift = _utcDayShift(anchor);
      for (final token in byDay.split(',')) {
        final index = _dayTokens.indexOf(token.trim());
        if (index < 0) return null;
        weekdays.add((index - shift) % 7 + 1);
      }
    }

    final end = _parseEnd(fields, endField);
    if (end == null) return null;
    return RepeatRule(freq, interval: interval, weekdays: weekdays, end: end);
  }

  /// 매월·매년의 날짜(BYMONTHDAY)와 달(BYMONTH)이 시작([utc])에서 정해지는 것과 같은지
  static bool _byMonthMatches(
    RecurrenceFreq freq,
    Map<String, String> fields,
    DateTime utc,
  ) {
    final monthDay = fields['BYMONTHDAY'];
    final month = fields['BYMONTH'];
    if (monthDay == null && month == null) return true;
    final dayOk = monthDay == null || _positiveInt(monthDay) == utc.day;
    return switch (freq) {
      RecurrenceFreq.monthly => month == null && dayOk,
      RecurrenceFreq.yearly =>
        dayOk && (month == null || _positiveInt(month) == utc.month),
      _ => false,
    };
  }

  /// 규칙의 COUNT·UNTIL과 [endField]에서 끝을 읽는다. 함께 쓸 수 없는 조합이면 null
  static RecurrenceEnd? _parseEnd(
    Map<String, String> fields,
    DateTime? endField,
  ) {
    final count = fields['COUNT'];
    final until = fields['UNTIL'];
    if (count != null) {
      // 서버는 COUNT와 UNTIL·recurrence_end가 함께 있으면 먼저 닿는 쪽에서 끝낸다. 끝을 하나만 고르는 이 모델로는 나타낼 수 없다
      if (until != null || endField != null) return null;
      final n = _positiveInt(count);
      return n == null ? null : RecurrenceCount(n);
    }
    if (until != null) {
      final at = _parseUntil(until);
      return at == null ? null : RecurrenceUntil(at.toLocal());
    }
    if (endField != null) return RecurrenceUntil(endField.toLocal());
    return const RecurrenceForever();
  }
}

const _dayTokens = ['MO', 'TU', 'WE', 'TH', 'FR', 'SA', 'SU'];

/// [anchor]의 UTC 날짜가 그 기기 시간대 날짜보다 며칠 뒤인지(-1, 0, 1)
int _utcDayShift(DateTime anchor) {
  final local = anchor.toLocal();
  final utc = anchor.toUtc();
  return DateTime.utc(
    utc.year,
    utc.month,
    utc.day,
  ).difference(DateTime.utc(local.year, local.month, local.day)).inDays;
}

/// `KEY=VALUE;...`를 나눈다. 같은 키가 두 번 있거나 모양이 틀리면 null
Map<String, String>? _splitRule(String rule) {
  var body = rule.trim().toUpperCase();
  if (body.startsWith('RRULE:')) body = body.substring(6);
  final fields = <String, String>{};
  for (final part in body.split(';')) {
    if (part.isEmpty) continue;
    final eq = part.indexOf('=');
    if (eq <= 0) return null;
    final key = part.substring(0, eq).trim();
    if (fields.containsKey(key)) return null;
    fields[key] = part.substring(eq + 1).trim();
  }
  return fields;
}

int? _positiveInt(String value) {
  final n = int.tryParse(value);
  return n != null && n > 0 ? n : null;
}

/// UNTIL 값(`20260301`, `20260301T235959`, 끝에 `Z`가 있을 수 있다). 서버처럼 UTC로 읽는다
DateTime? _parseUntil(String value) {
  final match = RegExp(
    r'^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2}))?Z?$',
  ).firstMatch(value);
  if (match == null) return null;
  int at(int i) => int.parse(match.group(i) ?? '0');
  return DateTime.utc(at(1), at(2), at(3), at(4), at(5), at(6));
}
