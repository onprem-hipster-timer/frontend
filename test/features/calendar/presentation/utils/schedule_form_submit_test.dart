import 'package:flutter_test/flutter_test.dart';
import 'package:momeet/features/calendar/domain/recurrence.dart';
import 'package:momeet/features/calendar/domain/schedule_address.dart';
import 'package:momeet/features/calendar/presentation/utils/schedule_edit_runner.dart';
import 'package:momeet/features/calendar/presentation/utils/schedule_form_submit.dart';
import 'package:momeet/shared/api/rest/export.dart';

import '../../../../helpers/schedule_fixtures.dart';

void main() {
  final start = DateTime(2026, 3, 2, 10);
  final end = DateTime(2026, 3, 2, 11);

  ScheduleFormValues values({
    String title = '회의',
    String description = '',
    DateTime? from,
    DateTime? to,
    ScheduleRecurrence? recurrence = const NoRecurrence(),
    Set<String>? tagIds,
    ScheduleState? state,
    bool createTodo = false,
    String? todoGroupId,
  }) => (
    title: title,
    description: description,
    range: (start: from ?? start, end: to ?? end, allDay: false),
    recurrence: recurrence,
    tagIds: tagIds,
    state: state,
    createTodo: createTodo,
    todoGroupId: todoGroupId,
  );

  group('새 일정', () {
    test('반복과 태그를 함께 보내고, 상태는 서버 기본값(예정)이다', () {
      final body = scheduleCreateFrom(
        values(
          recurrence: RepeatRule(
            RecurrenceFreq.weekly,
            end: RecurrenceUntil(DateTime(2026, 5, 31)),
          ),
          tagIds: {'tag-1'},
        ),
      );

      expect(body.recurrenceRule, 'FREQ=WEEKLY');
      expect(body.recurrenceEnd, DateTime(2026, 5, 31, 23, 59, 59).toUtc());
      expect(body.tagIds, ['tag-1']);
      expect(body.state, ScheduleState.planned);
      expect(body.toJson()['state'], 'PLANNED');
    });

    test('할 일도 만들기를 켜면 고른 할 일 목록을 보내고, 목록을 고르지 않으면 그룹 없이 보낸다', () {
      final picked = scheduleCreateFrom(
        values(createTodo: true, todoGroupId: 'group-2'),
      );
      final byDefault = scheduleCreateFrom(values(createTodo: true));

      expect(
        picked.createTodoOptions,
        const CreateTodoOptions(todoGroupId: 'group-2'),
      );
      expect(byDefault.createTodoOptions, const CreateTodoOptions());
    });

    test('반복이 있으면 할 일도 만들기가 켜져 있어도 할 일 옵션을 보내지 않는다', () {
      final body = scheduleCreateFrom(
        values(
          recurrence: const RepeatRule(RecurrenceFreq.daily),
          createTodo: true,
        ),
      );

      expect(body.recurrenceRule, 'FREQ=DAILY');
      expect(body.createTodoOptions, isNull);
      expect(body.toJson().containsKey('create_todo_options'), isFalse);
    });

    test('태그를 고르지 않으면 태그 칸을 보내지 않는다', () {
      expect(scheduleCreateFrom(values(tagIds: {})).tagIds, isNull);
    });
  });

  group('일정 고치기', () {
    ScheduleRead plain({
      String? rule,
      DateTime? recurrenceEnd,
      String? sourceTodoId,
      List<TagRead> tags = const [],
    }) => makeSchedule(
      id: 'schedule-1',
      title: '회의',
      startTime: start.toUtc(),
      endTime: end.toUtc(),
      recurrenceRule: rule,
      sourceTodoId: sourceTodoId,
      tags: tags,
    ).copyWith(recurrenceEnd: recurrenceEnd);

    test('바꾼 칸이 없으면 보낼 것이 없다', () {
      expect(
        planScheduleEdit(
          plain(tags: [makeTag(id: 'tag-1')]),
          values(tagIds: {'tag-1'}, state: ScheduleState.planned),
        ),
        isEmpty,
      );
    });

    test('태그를 모두 빼면 빈 목록을 보낸다', () {
      final patch = planScheduleEdit(
        plain(tags: [makeTag(id: 'tag-1')]),
        values(tagIds: {}),
      ).single;

      expect(patch.body, const ScheduleUpdate(tagIds: []));
      expect(patch.body.toJson()['tag_ids'], isEmpty);
    });

    test('상태와 반복을 바꾸면 그 일정 한 곳으로 함께 보낸다', () {
      final patch = planScheduleEdit(
        plain(),
        values(
          state: ScheduleState.confirmed,
          recurrence: const RepeatRule(
            RecurrenceFreq.daily,
            end: RecurrenceCount(5),
          ),
        ),
      ).single;

      expect(patch.address, ScheduleAddress('schedule-1'));
      expect(patch.body.state, ScheduleState.confirmed);
      expect(patch.body.recurrenceRule, 'FREQ=DAILY;COUNT=5');
      expect(patch.nullFields, ['recurrence_end']);
    });

    test('반복을 없애면 빈 글자가 아니라 null로 두 칸을 비운다', () {
      final patch = planScheduleEdit(
        plain(rule: 'FREQ=WEEKLY', recurrenceEnd: DateTime.utc(2026, 6, 1)),
        values(recurrence: const NoRecurrence()),
      ).single;

      expect(patch.body.recurrenceRule, isNull);
      expect(patch.nullFields, ['recurrence_rule', 'recurrence_end']);
      expect(patch.body.toJson().containsKey('recurrence_rule'), isFalse);
    });

    test('끝을 날짜에서 횟수로 바꾸면 recurrence_end를 null로 함께 보낸다', () {
      final until = DateTime(2026, 6, 1, 23, 59, 59).toUtc();
      final patch = planScheduleEdit(
        plain(rule: 'FREQ=WEEKLY', recurrenceEnd: until),
        values(
          recurrence: const RepeatRule(
            RecurrenceFreq.weekly,
            end: RecurrenceCount(4),
          ),
        ),
      ).single;

      expect(patch.body.recurrenceRule, 'FREQ=WEEKLY;COUNT=4');
      expect(patch.nullFields, ['recurrence_end']);
    });

    test('고를 수 없는 규칙을 그대로 두면 반복을 보내지 않는다', () {
      const rule = 'FREQ=MONTHLY;BYDAY=2TU';

      expect(
        planScheduleEdit(
          plain(rule: rule),
          values(recurrence: const RawRecurrence(rule, null), title: '회의'),
        ),
        isEmpty,
      );
    });

    test('반복을 모르면(원본을 받지 못함) 반복을 건드리지 않는다', () {
      expect(
        planScheduleEdit(plain(rule: 'FREQ=DAILY'), values(recurrence: null)),
        isEmpty,
      );
    });

    test('할 일과 연결된 일정을 반복으로 바꿀 때만 마감일 처리를 함께 보낸다', () {
      final linked = plain(sourceTodoId: 'todo-1');
      final toRecurring = values(
        recurrence: const RepeatRule(RecurrenceFreq.daily),
      );
      final retitled = values(title: '다른 회의');

      expect(convertsLinkedToRecurring(linked, toRecurring), isTrue);
      expect(convertsLinkedToRecurring(linked, retitled), isFalse);
      expect(convertsLinkedToRecurring(plain(), toRecurring), isFalse);
      expect(
        planScheduleEdit(
          linked,
          toRecurring,
          sourceTodoPolicy: SourceTodoPolicy.keepDeadline,
        ).single.body.sourceTodoPolicy,
        SourceTodoPolicy.keepDeadline,
      );
      expect(
        planScheduleEdit(
          linked,
          retitled,
          sourceTodoPolicy: SourceTodoPolicy.keepDeadline,
        ).single.body.sourceTodoPolicy,
        isNull,
      );
    });
  });

  group('반복 일정의 회차 고치기', () {
    final instanceStart = DateTime.utc(2026, 3, 9, 1);
    final series = makeSchedule(
      id: 'series-1',
      title: '주간 회의',
      startTime: start.toUtc(),
      endTime: end.toUtc(),
      recurrenceRule: 'FREQ=WEEKLY',
    );
    final occurrence = makeSchedule(
      id: 'occurrence-9',
      title: '주간 회의',
      startTime: instanceStart,
      endTime: instanceStart.add(const Duration(hours: 1)),
    ).copyWith(parentId: 'series-1', instanceStart: instanceStart);

    ScheduleFormValues occurrenceValues({
      String title = '주간 회의',
      ScheduleRecurrence recurrence = const RepeatRule(RecurrenceFreq.weekly),
      ScheduleState state = ScheduleState.planned,
    }) => values(
      title: title,
      from: instanceStart.toLocal(),
      to: instanceStart.add(const Duration(hours: 1)).toLocal(),
      recurrence: recurrence,
      state: state,
    );

    test('회차의 제목은 회차로, 상태는 원본으로 나눠 회차 먼저 보낸다', () {
      final patches = planScheduleEdit(
        occurrence,
        occurrenceValues(title: '이번 주만 회의', state: ScheduleState.cancelled),
        series: series,
      );

      expect(patches.map((p) => p.part), [
        ScheduleEditPart.own,
        ScheduleEditPart.series,
      ]);
      expect(
        patches.first.address,
        ScheduleAddress('series-1', instanceStart: instanceStart),
      );
      expect(patches.first.body, const ScheduleUpdate(title: '이번 주만 회의'));
      expect(patches.last.address, ScheduleAddress('series-1'));
      expect(
        patches.last.body,
        const ScheduleUpdate(state: ScheduleState.cancelled),
      );
    });

    test('반복만 바꾸면 원본에만 보내고, 요일은 원본의 시작에서 정한다', () {
      final patch = planScheduleEdit(
        occurrence,
        occurrenceValues(recurrence: const RepeatRule(RecurrenceFreq.monthly)),
        series: series,
      ).single;

      expect(patch.part, ScheduleEditPart.series);
      expect(patch.address, ScheduleAddress('series-1'));
      expect(patch.body.recurrenceRule, 'FREQ=MONTHLY');
    });

    test('원본을 받지 못했으면 회차의 칸만 보낸다', () {
      final patch = planScheduleEdit(
        occurrence,
        values(
          title: '이번 주만 회의',
          from: instanceStart.toLocal(),
          to: instanceStart.add(const Duration(hours: 1)).toLocal(),
          recurrence: null,
        ),
      ).single;

      expect(patch.part, ScheduleEditPart.own);
    });

    test('일부만 저장하지 못하면 저장하지 못한 쪽을 알린다', () {
      final patches = planScheduleEdit(
        occurrence,
        occurrenceValues(title: '이번 주만 회의', state: ScheduleState.cancelled),
        series: series,
      );
      final error = Exception('서버 오류');

      expect(
        schedulePartialFailureMessage(patches, [(patches.last, error)]),
        '상태를 저장하지 못했습니다. 이 날짜의 변경은 저장했습니다',
      );
      expect(
        schedulePartialFailureMessage(patches, [(patches.first, error)]),
        '이 날짜의 변경을 저장하지 못했습니다. 상태는 저장했습니다',
      );
      expect(
        schedulePartialFailureMessage(patches, [
          (patches.first, error),
          (patches.last, error),
        ]),
        isNull,
      );
    });
  });
}
