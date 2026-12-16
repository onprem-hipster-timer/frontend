import 'package:flutter_test/flutter_test.dart';
import 'package:momeet/features/calendar/domain/recurrence.dart';
import 'package:momeet/features/calendar/presentation/utils/schedule_form_submit.dart';
import 'package:momeet/shared/api/rest/export.dart';

import '../../../../helpers/schedule_fixtures.dart';

void main() {
  ScheduleFormValues values({
    required DateTime from,
    required DateTime to,
    ScheduleRecurrence? recurrence,
    String title = '회의',
  }) => (
    title: title,
    description: '',
    range: (start: from, end: to, allDay: false),
    recurrence: recurrence,
    tagIds: <String>{},
    state: ScheduleState.planned,
    createTodo: false,
    todoGroupId: null,
  );

  const monWed = RepeatRule(
    RecurrenceFreq.weekly,
    weekdays: {DateTime.monday, DateTime.wednesday},
  );

  test('월·수 반복 일정의 시작을 자정 근처로 옮기면 서버 요일이 바뀐 만큼 규칙을 다시 보낸다', () {
    final oldStart = DateTime(2026, 3, 2, 12);
    for (final hour in [0, 23]) {
      final newStart = DateTime(2026, 3, 2, hour, 30);
      final existing = makeSchedule(
        id: 's',
        title: '회의',
        startTime: oldStart.toUtc(),
        endTime: oldStart.add(const Duration(hours: 1)).toUtc(),
        recurrenceRule: monWed.toFields(oldStart).rule,
      );
      final patches = planScheduleEdit(
        existing,
        values(
          from: newStart,
          to: newStart.add(const Duration(hours: 1)),
          recurrence: monWed,
        ),
      );
      final expected = monWed.toFields(newStart).rule;
      final sentRule = patches.single.body.recurrenceRule;
      if (expected != existing.recurrenceRule) {
        expect(sentRule, expected, reason: 'hour $hour');
      } else {
        expect(sentRule, isNull, reason: 'hour $hour');
      }
    }
  });

  test('월·수 반복의 한 날짜를 자정 근처로 옮겨도 원본에는 보내지 않는다', () {
    final seriesStart = DateTime(2026, 3, 2, 12);
    final series = makeSchedule(
      id: 'series-1',
      title: '회의',
      startTime: seriesStart.toUtc(),
      endTime: seriesStart.add(const Duration(hours: 1)).toUtc(),
      recurrenceRule: monWed.toFields(seriesStart).rule,
    );
    final instanceStart = DateTime(2026, 3, 4, 12).toUtc();
    final occurrence = makeSchedule(
      id: 'occ',
      title: '회의',
      startTime: instanceStart,
      endTime: instanceStart.add(const Duration(hours: 1)),
    ).copyWith(parentId: 'series-1', instanceStart: instanceStart);
    final parsed = ScheduleRecurrence.fromFields(
      series.recurrenceRule,
      null,
      anchor: seriesStart,
    );
    for (final hour in [0, 23]) {
      final moved = DateTime(2026, 3, 4, hour, 30);
      final patches = planScheduleEdit(
        occurrence,
        values(
          from: moved,
          to: moved.add(const Duration(hours: 1)),
          recurrence: parsed,
        ),
        series: series,
      );
      expect(patches.map((p) => p.part), [
        ScheduleEditPart.own,
      ], reason: 'hour $hour');
    }
  });

  test('횟수로 끝나는 반복을 계속 반복으로 바꾸면 COUNT를 뺀 규칙을 보낸다', () {
    final start = DateTime(2026, 3, 2, 12);
    final existing = makeSchedule(
      id: 's',
      title: '회의',
      startTime: start.toUtc(),
      endTime: start.add(const Duration(hours: 1)).toUtc(),
      recurrenceRule: 'FREQ=WEEKLY;COUNT=4',
    );
    final patch = planScheduleEdit(
      existing,
      values(
        from: start,
        to: start.add(const Duration(hours: 1)),
        recurrence: const RepeatRule(RecurrenceFreq.weekly),
      ),
    ).single;
    expect(patch.body.recurrenceRule, 'FREQ=WEEKLY');
  });
}
