import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/tag/presentation/widgets/tag_picker_view.dart';
import 'package:momeet/shared/domain/tag_group_with_tags.dart';
import 'package:momeet/shared/ui/ui.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:momeet/features/calendar/domain/recurrence.dart';
import 'package:momeet/features/calendar/presentation/utils/recurrence_labels.dart';
import 'package:momeet/features/calendar/presentation/utils/schedule_form_submit.dart';
import 'package:momeet/features/calendar/presentation/utils/schedule_formatters.dart'
    as fmt;
import 'package:momeet/features/calendar/presentation/widgets/schedule_recurrence_fields.dart';
import 'package:momeet/features/calendar/presentation/widgets/schedule_state_chips.dart';
import 'package:momeet/features/calendar/presentation/widgets/schedule_todo_fields.dart';
import 'package:momeet/features/calendar/presentation/widgets/schedule_time_range_fields.dart';
import 'package:momeet/features/visibility/presentation/widgets/visibility_tile.dart';

/// 일정 생성/수정을 위한 Modal Bottom Sheet 위젯
///
/// FloatingActionButton을 눌렀을 때 올라오는 Bottom Sheet 내부에서 사용됩니다.
/// 일시(시작/종료)와 종일, 반복, 태그, 상태(수정만), 할 일도 만들기([todoGroups]를 줄 때), 공유 범위, 설명, 제목 순으로 입력받아 새로운 일정을 생성하거나 기존 일정을 수정합니다.
/// 고르기 쉬운 칸을 위에, 글을 쓰는 칸을 아래에 둔다. 칸과 시간을 검사한 뒤 다듬은 제목·설명과 고른 시간으로 [onSubmit]을 부르고, [busy]인 동안은 버튼에 진행 표시를 둔다.
/// 반복 일정의 회차를 고치면 반복·상태 칸에 모든 반복 일정에 적용된다고 늘 보인다.
/// 태그는 [tagGroups]에서 고르고, 할 일과 연결된 일정은 할 일의 태그를 따르므로 태그 칸이 없다.
/// [onEditVisibility]를 주면 칸 맨 아래에 고른 공유 범위 [visibilityLevel]의 줄을 두고, 누르면 그것을 부른다.
class ScheduleFormSheetView extends StatefulWidget {
  /// 초기 시작 시간 (선택사항)
  final DateTime? initialStartTime;

  /// 초기 종료 시간 (선택사항)
  final DateTime? initialEndTime;

  /// 초기 제목 (선택사항)
  final String? initialTitle;

  /// 수정할 기존 일정 (수정 모드인 경우)
  final ScheduleRead? existingSchedule;

  /// [existingSchedule]가 반복 일정의 회차면 그 원본 일정. 반복·상태 칸은 이것을 보이고 고친다
  final AsyncValue<ScheduleRead>? series;

  final AsyncValue<List<TagGroupWithTags>> tagGroups;

  /// 새 태그를 만든다. 태그 그룹 줄에서 누르면 그 그룹 id, 아니면 null
  final ValueChanged<String?> onCreateTag;

  /// 함께 만들 할 일을 넣을 목록들. 주면 '할 일도 만들기' 스위치를 둔다(새 일정)
  final AsyncValue<List<TodoGroupRead>>? todoGroups;

  final bool busy;
  final ValueChanged<ScheduleFormValues> onSubmit;

  final VisibilityLevel? visibilityLevel;
  final VoidCallback? onEditVisibility;

  const ScheduleFormSheetView({
    super.key,
    this.initialStartTime,
    this.initialEndTime,
    this.initialTitle,
    this.existingSchedule,
    this.series,
    required this.tagGroups,
    required this.onCreateTag,
    this.todoGroups,
    required this.busy,
    required this.onSubmit,
    this.visibilityLevel,
    this.onEditVisibility,
  });

  @override
  State<ScheduleFormSheetView> createState() => _ScheduleFormSheetViewState();
}

class _ScheduleFormSheetViewState extends State<ScheduleFormSheetView> {
  final _formKey = GlobalKey<FormState>();
  late final _titleController = TextEditingController(
    text: widget.existingSchedule?.title ?? widget.initialTitle,
  );
  late final _descriptionController = TextEditingController(
    text: widget.existingSchedule?.description,
  );

  late var _range = _initialRange(widget);

  /// 반복 일정의 회차를 고친다. 반복·상태는 원본 일정([ScheduleFormSheetView.series])의 것이다
  late final _isOccurrence = widget.existingSchedule?.parentId != null;

  /// 고른 반복. 회차에서 원본 일정을 아직 받지 못했으면 null
  late ScheduleRecurrence? _recurrence = _initialRecurrence(widget);

  /// 앱이 반복·종료 칸을 고친 횟수. 바뀌면 그 칸을 잠깐 밝힌다
  var _ruleFlash = 0;
  var _endFlash = 0;

  /// 고른 상태. 새 일정은 상태 칸이 없다(서버가 예정으로 만든다). 회차는 원본 일정의 상태다
  late var _state = _isOccurrence
      ? widget.series?.value?.state
      : widget.existingSchedule?.state;

  /// 할 일도 만들지와 넣을 목록(null이면 기본 목록)
  var _createTodo = false;
  String? _todoGroupId;

  /// 고른 태그. 할 일과 연결된 일정이면 태그 칸이 없다(null)
  late final Set<String>? _tagIds =
      widget.existingSchedule?.sourceTodoId != null
      ? null
      : {...?widget.existingSchedule?.tags.map((tag) => tag.id)};

  /// 반복의 첫 시작. 회차면 원본 일정의 시작이다
  DateTime get _anchor => _isOccurrence
      ? widget.series?.value?.startTime ?? _range.start
      : _range.start;

  @override
  void didUpdateWidget(ScheduleFormSheetView oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 원본 일정을 처음 받으면 그 반복·상태로 채운다
    final series = widget.series?.value;
    if (_isOccurrence && series != null && oldWidget.series?.value == null) {
      _recurrence ??= _initialRecurrence(widget);
      _state ??= series.state;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existingSchedule != null;
    final seriesNote = _isOccurrence ? '모든 반복 일정에 적용' : null;
    return AppFormSheet(
      title: isEdit ? '일정 수정' : '새 일정',
      formKey: _formKey,
      actions: AppFormActionBar(
        submitLabel: isEdit ? '수정' : '저장',
        onSubmit: _submit,
        busy: widget.busy,
      ),
      children: [
        ScheduleTimeRangeFields(value: _range, onChanged: _changeRange),
        if (_recurrence != null || _isOccurrence)
          ScheduleRecurrenceFields(
            value: _recurrence,
            anchor: _anchor,
            onChanged: _changeRecurrence,
            helperText: seriesNote,
            errorText: widget.series?.hasError ?? false
                ? '반복을 불러오지 못했습니다'
                : null,
            ruleFlash: _ruleFlash,
            endFlash: _endFlash,
          ),
        if (_tagIds case final tagIds?)
          TagPickerView(
            tagGroups: widget.tagGroups,
            selectedTagIds: tagIds,
            onToggle: (id, selected) =>
                setState(() => selected ? tagIds.add(id) : tagIds.remove(id)),
            onCreateTag: widget.onCreateTag,
          ),
        if (isEdit)
          ScheduleStateChips(
            selected: _state,
            onChanged: (state) => setState(() => _state = state),
            helperText: seriesNote,
          ),
        if (widget.todoGroups case final groups?)
          ScheduleTodoFields(
            on: _createTodo,
            onChanged: (on) => setState(() => _createTodo = on),
            blocked: _recurrence is! NoRecurrence,
            groups: groups,
            groupId: _todoGroupId,
            onGroupChanged: (id) => setState(() => _todoGroupId = id),
          ),
        if (widget.onEditVisibility case final onTap?)
          VisibilityTile(level: widget.visibilityLevel, onTap: onTap),
        _ScheduleTextFields(
          title: _titleController,
          description: _descriptionController,
        ),
      ],
    );
  }

  /// 반복을 고른다. 반복 일정에는 할 일을 함께 만들 수 없어 '할 일도 만들기'를 끈다
  void _changeRecurrence(ScheduleRecurrence value) {
    setState(() {
      _recurrence = value;
      if (value is! NoRecurrence) _createTodo = false;
    });
  }

  /// 시간을 바꾼다. 반복이 시작을 따라 바뀌거나 끝 날짜를 밀면 그 칸을 밝힌다.
  /// 회차의 시간은 그 날짜에만 적용되므로 반복은 그대로 둔다
  void _changeRange(ScheduleTimeRange range) {
    setState(() {
      final recurrence = _recurrence;
      if (recurrence != null && !_isOccurrence) {
        final next = recurrenceForNewStart(
          recurrence,
          _range.start,
          range.start,
        );
        _recurrence = next.value;
        if (next.labelChanged) _ruleFlash++;
        if (next.endPushed) _endFlash++;
      }
      _range = range;
    });
  }

  /// 칸과 시간을 검사한 뒤 [ScheduleFormSheetView.onSubmit]을 부른다
  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    if (!_range.allDay && _range.end.isBefore(_range.start)) {
      showAppSnackBar(
        context,
        '종료 시간은 시작 시간보다 늦어야 합니다',
        kind: AppNoticeKind.error,
      );
      return;
    }
    widget.onSubmit((
      title: _titleController.text.trim(),
      description: _descriptionController.text.trim(),
      range: _range,
      recurrence: _recurrence,
      tagIds: _tagIds,
      state: _state,
      createTodo: _createTodo,
      todoGroupId: _todoGroupId,
    ));
  }
}

/// 처음 시간. 수정이면 그 일정의 시간, 새 일정이면 받은 시간이나 지금(15분 단위로 내림)부터 1시간.
/// 그날 00:00부터 마지막 날 23:59까지면 종일로 연다
ScheduleTimeRange _initialRange(ScheduleFormSheetView widget) {
  final DateTime start;
  final DateTime end;
  if (widget.existingSchedule case final schedule?) {
    start = schedule.startTime.toLocal();
    end = schedule.endTime.toLocal();
  } else {
    final now = DateTime.now();
    start =
        widget.initialStartTime ??
        DateTime(
          now.year,
          now.month,
          now.day,
          now.hour,
          (now.minute ~/ 15) * 15,
        );
    end = widget.initialEndTime ?? start.add(const Duration(hours: 1));
  }
  return (start: start, end: end, allDay: fmt.isAllDay(start, end));
}

/// 처음 반복. 회차면 원본 일정의 반복이고, 아직 받지 못했으면 null
ScheduleRecurrence? _initialRecurrence(ScheduleFormSheetView widget) {
  final existing = widget.existingSchedule;
  if (existing == null) return const NoRecurrence();
  final source = existing.parentId == null ? existing : widget.series?.value;
  if (source == null) return null;
  return ScheduleRecurrence.fromFields(
    source.recurrenceRule,
    source.recurrenceEnd,
    anchor: source.startTime,
  );
}

/// 설명과 제목 칸. 제목은 비울 수 없다
class _ScheduleTextFields extends StatelessWidget {
  const _ScheduleTextFields({required this.title, required this.description});

  final TextEditingController title;
  final TextEditingController description;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppFormSheet.fieldSpacing,
      children: [
        TextFormField(
          controller: description,
          decoration: const InputDecoration(
            labelText: '설명 (선택사항)',
            hintText: '일정에 대한 메모를 작성하세요',
            prefixIcon: Icon(Icons.notes),
            alignLabelWithHint: true,
          ),
          maxLines: 3,
          textInputAction: TextInputAction.newline,
        ),
        TextFormField(
          controller: title,
          decoration: const InputDecoration(
            labelText: '제목',
            hintText: '일정 제목을 입력하세요',
            prefixIcon: Icon(Icons.title),
          ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return '제목을 입력해주세요';
            }
            return null;
          },
          textInputAction: TextInputAction.done,
        ),
      ],
    );
  }
}
