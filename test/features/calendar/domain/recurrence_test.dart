import 'package:flutter_test/flutter_test.dart';
import 'package:momeet/features/calendar/domain/recurrence.dart';

void main() {
  // 2026년 3월 2일은 월요일이다
  final monday = DateTime(2026, 3, 2, 10);
  const tokens = ['MO', 'TU', 'WE', 'TH', 'FR', 'SA', 'SU'];

  /// [local] 시각이 서버(UTC)에서 무슨 요일인지
  String utcToken(DateTime local) => tokens[local.toUtc().weekday - 1];

  ScheduleRecurrence parse(String? rule, {DateTime? end, DateTime? anchor}) =>
      ScheduleRecurrence.fromFields(rule, end, anchor: anchor ?? monday);

  group('규칙 만들기', () {
    test('매일·매월·매년은 단위만 적는다', () {
      for (final (freq, rule) in [
        (RecurrenceFreq.daily, 'FREQ=DAILY'),
        (RecurrenceFreq.monthly, 'FREQ=MONTHLY'),
        (RecurrenceFreq.yearly, 'FREQ=YEARLY'),
      ]) {
        expect(RepeatRule(freq).toFields(monday), (rule: rule, end: null));
      }
    });

    test('매주 시작 요일 하나만 고르면 요일을 적지 않는다', () {
      const byStart = RepeatRule(RecurrenceFreq.weekly);
      const explicit = RepeatRule(
        RecurrenceFreq.weekly,
        weekdays: {DateTime.monday},
      );

      expect(byStart.toFields(monday).rule, 'FREQ=WEEKLY');
      expect(explicit.toFields(monday).rule, 'FREQ=WEEKLY');
    });

    test('간격과 횟수를 INTERVAL·COUNT로 적고, 종료일은 그날 마지막 순간의 UTC로 보낸다', () {
      const counted = RepeatRule(
        RecurrenceFreq.daily,
        interval: 3,
        end: RecurrenceCount(10),
      );
      final dated = RepeatRule(
        RecurrenceFreq.monthly,
        interval: 2,
        end: RecurrenceUntil(DateTime(2026, 12, 31)),
      );

      expect(counted.toFields(monday), (
        rule: 'FREQ=DAILY;INTERVAL=3;COUNT=10',
        end: null,
      ));
      expect(dated.toFields(monday), (
        rule: 'FREQ=MONTHLY;INTERVAL=2',
        end: DateTime(2026, 12, 31, 23, 59, 59).toUtc(),
      ));
    });

    test('요일은 시작 시각이 서버에서 놓이는 날짜 기준으로 옮겨 적는다', () {
      // 자정 직후·정오·자정 직전 모두, 월요일 칸이 시작의 서버 요일이 된다
      for (final hour in [0, 12, 23]) {
        final start = DateTime(2026, 3, 2, hour, 30);
        final rule = RepeatRule(
          RecurrenceFreq.weekly,
          weekdays: {DateTime.monday, DateTime.wednesday},
        ).toFields(start).rule!;
        final wednesday = DateTime(2026, 3, 4, hour, 30);

        expect(
          rule,
          'FREQ=WEEKLY;BYDAY=${utcToken(start)},${utcToken(wednesday)}',
        );
      }
    });
  });

  group('규칙 읽기', () {
    test('없거나 빈 규칙은 반복 안 함이다', () {
      expect(parse(null), const NoRecurrence());
      expect(parse('  '), const NoRecurrence());
    });

    test('만든 규칙을 다시 읽으면 같은 반복이 나온다', () {
      final cases = <RepeatRule>[
        const RepeatRule(RecurrenceFreq.daily),
        const RepeatRule(RecurrenceFreq.weekly),
        const RepeatRule(RecurrenceFreq.monthly),
        const RepeatRule(RecurrenceFreq.yearly),
        const RepeatRule(
          RecurrenceFreq.weekly,
          weekdays: RepeatRule.weekdaySet,
        ),
        const RepeatRule(
          RecurrenceFreq.weekly,
          interval: 2,
          weekdays: {DateTime.tuesday, DateTime.saturday},
          end: RecurrenceCount(6),
        ),
        RepeatRule(
          RecurrenceFreq.yearly,
          interval: 3,
          end: RecurrenceUntil(DateTime(2030, 3, 2)),
        ),
      ];
      for (final hour in [0, 12, 23]) {
        final start = DateTime(2026, 3, 2, hour, 30);
        for (final value in cases) {
          final fields = value.toFields(start);
          expect(
            parse(fields.rule, end: fields.end, anchor: start),
            value,
            reason: '${fields.rule} @ $start',
          );
        }
      }
    });

    test('COUNT는 횟수로, 규칙 안의 UNTIL은 그 날짜까지로 읽는다', () {
      final counted = parse('FREQ=WEEKLY;COUNT=4') as RepeatRule;
      final until = parse('FREQ=DAILY;UNTIL=20260320T235959Z') as RepeatRule;
      final dateOnly = parse('FREQ=DAILY;UNTIL=20260320') as RepeatRule;

      expect(counted.end, const RecurrenceCount(4));
      expect(
        until.end,
        RecurrenceUntil(DateTime.utc(2026, 3, 20, 23, 59, 59).toLocal()),
      );
      expect(
        dateOnly.end,
        RecurrenceUntil(DateTime.utc(2026, 3, 20).toLocal()),
      );
    });

    test('규칙에 끝이 없고 recurrence_end가 있으면 그 날짜까지다', () {
      final end = DateTime(2026, 6, 30, 23, 59, 59).toUtc();

      expect(
        parse('FREQ=WEEKLY', end: end),
        RepeatRule(
          RecurrenceFreq.weekly,
          end: RecurrenceUntil(DateTime(2026, 6, 30)),
        ),
      );
    });

    test('시작과 같은 날짜의 BYMONTHDAY·BYMONTH는 매월·매년으로 읽는다', () {
      final utc = monday.toUtc();

      expect(
        parse('FREQ=MONTHLY;BYMONTHDAY=${utc.day}'),
        const RepeatRule(RecurrenceFreq.monthly),
      );
      expect(
        parse('FREQ=YEARLY;BYMONTH=${utc.month};BYMONTHDAY=${utc.day}'),
        const RepeatRule(RecurrenceFreq.yearly),
      );
    });

    test('매일에 요일을 붙인 규칙은 매주 그 요일로 읽는다', () {
      final rule =
          'FREQ=DAILY;BYDAY=${utcToken(DateTime(2026, 3, 2, 10))},${utcToken(DateTime(2026, 3, 6, 10))}';

      expect(
        parse(rule),
        const RepeatRule(
          RecurrenceFreq.weekly,
          weekdays: {DateTime.monday, DateTime.friday},
        ),
      );
    });

    test('소문자·RRULE 머리말·WKST=MO는 받아들인다', () {
      expect(
        parse('RRULE:freq=daily;interval=2;wkst=MO'),
        const RepeatRule(RecurrenceFreq.daily, interval: 2),
      );
    });

    test('폼으로 고를 수 없는 규칙은 받은 그대로 둔다', () {
      final end = DateTime.utc(2026, 9, 1);
      for (final rule in [
        'FREQ=MONTHLY;BYDAY=2TU',
        'FREQ=MONTHLY;BYDAY=MO;BYSETPOS=1',
        'FREQ=MONTHLY;BYMONTHDAY=1,15',
        'FREQ=MONTHLY;BYMONTHDAY=${monday.toUtc().day + 1}',
        'FREQ=YEARLY;BYMONTH=${monday.toUtc().month % 12 + 1}',
        'FREQ=DAILY;INTERVAL=2;BYDAY=MO',
        'FREQ=HOURLY',
        'FREQ=WEEKLY;WKST=SU',
        'FREQ=DAILY;COUNT=3;UNTIL=20260320',
        'FREQ=DAILY;COUNT=0',
        'FREQ=DAILY;FREQ=WEEKLY',
        'FREQ=DAILY;UNTIL=soon',
        'garbage',
      ]) {
        final value = parse(rule, end: end);
        expect(value, RawRecurrence(rule, end), reason: rule);
        expect(value.toFields(monday), (rule: rule, end: end), reason: rule);
      }
    });

    test('COUNT가 있는 규칙에 recurrence_end도 있으면 받은 그대로 둔다', () {
      final end = DateTime.utc(2026, 9, 1);

      expect(
        parse('FREQ=DAILY;COUNT=3', end: end),
        RawRecurrence('FREQ=DAILY;COUNT=3', end),
      );
    });
  });

  test('반복 안 함은 두 칸 모두 null로 보낸다', () {
    expect(const NoRecurrence().toFields(monday), (rule: null, end: null));
  });
}
