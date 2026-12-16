import 'package:flutter/foundation.dart';
import 'package:momeet/features/calendar/domain/recurrence.dart';
import 'package:momeet/features/calendar/domain/schedule_address.dart';
import 'package:momeet/features/calendar/presentation/widgets/schedule_time_range_fields.dart';
import 'package:momeet/shared/api/rest/export.dart';

/// 일정 폼에서 고른 값
///
/// [description]이 비었으면 설명이 없다. 폼에 칸이 없거나 아직 값을 모르면 null이다:
/// [recurrence]·[state]는 반복 일정의 회차에서 원본 일정을 받지 못했을 때(새 일정의 [state]도),
/// [tagIds]는 할 일과 연결된 일정일 때다. [createTodo]면 [todoGroupId](null이면 기본 그룹)에 할 일도 만든다.
typedef ScheduleFormValues = ({
  String title,
  String description,
  ScheduleTimeRange range,
  ScheduleRecurrence? recurrence,
  Set<String>? tagIds,
  ScheduleState? state,
  bool createTodo,
  String? todoGroupId,
});

/// 새 일정으로 보낼 값. 반복이 있으면 할 일을 함께 만들지 않는다(서버가 둘을 함께 받지 않는다)
ScheduleCreate scheduleCreateFrom(ScheduleFormValues values) {
  final recurrence = (values.recurrence ?? const NoRecurrence()).toFields(
    values.range.start,
  );
  final tagIds = values.tagIds;
  return ScheduleCreate(
    title: values.title,
    startTime: values.range.start.toUtc(),
    endTime: values.range.end.toUtc(),
    description: values.description.isEmpty ? null : values.description,
    recurrenceRule: recurrence.rule,
    recurrenceEnd: recurrence.end?.toUtc(),
    tagIds: tagIds == null || tagIds.isEmpty ? null : tagIds.toList(),
    createTodoOptions: values.createTodo && recurrence.rule == null
        ? CreateTodoOptions(todoGroupId: values.todoGroupId)
        : null,
  );
}

/// 수정 요청 하나가 고치는 부분
enum ScheduleEditPart {
  /// 그 일정(반복 일정의 회차면 그 회차)의 제목·설명·시간·태그
  own,

  /// 반복 일정 전체의 반복·상태
  series,
}

/// 일정 하나에 보낼 수정. [nullFields]는 비우려고 null로 보내는 칸이다
@immutable
class SchedulePatch {
  const SchedulePatch({
    required this.part,
    required this.address,
    required this.body,
    this.nullFields = const [],
  });

  final ScheduleEditPart part;
  final ScheduleAddress address;
  final ScheduleUpdate body;
  final List<String> nullFields;
}

/// 할 일과 연결된 일정을 반복 일정으로 바꾸는지. 그러면 할 일의 마감일 처리를 물어야 한다
bool convertsLinkedToRecurring(
  ScheduleRead existing,
  ScheduleFormValues values,
) {
  final recurrence = values.recurrence;
  if (existing.sourceTodoId == null || existing.recurrenceRule != null) {
    return false;
  }
  return recurrence != null &&
      recurrence.toFields(values.range.start).rule != null;
}

/// [existing]을 [values]로 고치는 요청들. 바뀐 칸만 담고, 보낼 것이 없으면 비어 있다
///
/// 반복 일정의 회차([existing]에 `parentId`가 있음)면 회차의 칸은 회차 주소로, 반복·상태는 원본 일정
/// [series] 주소로 나눠 회차 먼저 보낸다. 그 밖에는 [existing] 한 곳으로 보낸다.
/// 반복을 고치면 `recurrence_rule`과 `recurrence_end`를 함께 보내고, 비우는 칸은 null로 보낸다.
/// [sourceTodoPolicy]는 할 일과 연결된 일정을 반복 일정으로 바꿀 때 함께 보낸다.
List<SchedulePatch> planScheduleEdit(
  ScheduleRead existing,
  ScheduleFormValues values, {
  ScheduleRead? series,
  SourceTodoPolicy? sourceTodoPolicy,
}) {
  final parentId = existing.parentId;
  final isOccurrence = parentId != null && existing.instanceStart != null;
  final seriesSource = isOccurrence ? series : existing;
  final own = _ownChanges(existing, values);
  final shared = seriesSource == null
      ? null
      : _seriesChanges(
          seriesSource,
          values,
          anchor: isOccurrence ? seriesSource.startTime : values.range.start,
          sourceTodoPolicy: sourceTodoPolicy,
        );

  if (!isOccurrence) {
    final body = own.body.copyWith(
      recurrenceRule: shared?.body.recurrenceRule,
      recurrenceEnd: shared?.body.recurrenceEnd,
      state: shared?.body.state,
      sourceTodoPolicy: shared?.body.sourceTodoPolicy,
    );
    final nullFields = [...own.nullFields, ...?shared?.nullFields];
    if (body == const ScheduleUpdate() && nullFields.isEmpty) return const [];
    return [
      SchedulePatch(
        part: ScheduleEditPart.own,
        address: ScheduleAddress(existing.id),
        body: body,
        nullFields: nullFields,
      ),
    ];
  }
  return [
    if (own.body != const ScheduleUpdate() || own.nullFields.isNotEmpty)
      SchedulePatch(
        part: ScheduleEditPart.own,
        address: ScheduleAddress.of(existing),
        body: own.body,
        nullFields: own.nullFields,
      ),
    if (shared != null &&
        (shared.body != const ScheduleUpdate() || shared.nullFields.isNotEmpty))
      SchedulePatch(
        part: ScheduleEditPart.series,
        address: ScheduleAddress(parentId),
        body: shared.body,
        nullFields: shared.nullFields,
      ),
  ];
}

typedef _Changes = ({ScheduleUpdate body, List<String> nullFields});

/// 제목·설명·시간·태그 중 바뀐 칸. 시간은 시작이나 끝이 바뀌면 둘 다 보낸다
_Changes _ownChanges(ScheduleRead existing, ScheduleFormValues values) {
  final description = values.description;
  final descriptionChanged = description != (existing.description ?? '');
  final range = values.range;
  final timeChanged =
      !range.start.isAtSameMomentAs(existing.startTime) ||
      !range.end.isAtSameMomentAs(existing.endTime);
  final tagIds = values.tagIds;
  final tagsChanged =
      tagIds != null &&
      !setEquals(tagIds, {for (final tag in existing.tags) tag.id});
  return (
    body: ScheduleUpdate(
      title: values.title == existing.title ? null : values.title,
      description: descriptionChanged && description.isNotEmpty
          ? description
          : null,
      startTime: timeChanged ? range.start.toUtc() : null,
      endTime: timeChanged ? range.end.toUtc() : null,
      tagIds: tagsChanged ? tagIds.toList() : null,
    ),
    nullFields: [if (descriptionChanged && description.isEmpty) 'description'],
  );
}

/// 반복·상태 중 바뀐 칸. [anchor]는 반복의 새 첫 시작이다
_Changes _seriesChanges(
  ScheduleRead series,
  ScheduleFormValues values, {
  required DateTime anchor,
  SourceTodoPolicy? sourceTodoPolicy,
}) {
  final state = values.state;
  final recurrence = values.recurrence;
  final before = ScheduleRecurrence.fromFields(
    series.recurrenceRule,
    series.recurrenceEnd,
    anchor: series.startTime,
  );
  // 고르지 않았어도 시작을 옮기면 요일을 다시 적어야 할 수 있다
  final recurrenceChanged =
      recurrence != null &&
      (recurrence != before ||
          recurrence.toFields(anchor) != before.toFields(series.startTime));
  final fields = recurrence?.toFields(anchor);
  return (
    body: ScheduleUpdate(
      state: state != null && state != series.state ? state : null,
      recurrenceRule: recurrenceChanged ? fields!.rule : null,
      recurrenceEnd: recurrenceChanged ? fields!.end?.toUtc() : null,
      sourceTodoPolicy: recurrenceChanged && fields!.rule != null
          ? sourceTodoPolicy
          : null,
    ),
    nullFields: [
      if (recurrenceChanged && fields!.rule == null) 'recurrence_rule',
      if (recurrenceChanged && fields!.end == null) 'recurrence_end',
    ],
  );
}
