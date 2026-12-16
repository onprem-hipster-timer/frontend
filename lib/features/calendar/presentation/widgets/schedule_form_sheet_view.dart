import 'package:flutter_riverpod/flutter_riverpod.dart' show AsyncValue;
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
  // Form 관리
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;

  late ScheduleTimeRange _range;

  /// 고른 반복. 반복 일정의 회차는 원본을 고쳐야 하므로 고르지 않는다(null)
  ScheduleRecurrence? _recurrence;

  /// 앱이 반복·종료 칸을 고친 횟수. 바뀌면 그 칸을 잠깐 밝힌다
  var _ruleFlash = 0;
  var _endFlash = 0;

  /// 고른 상태. 새 일정은 상태 칸이 없다(서버가 예정으로 만든다)
  late var _state = widget.existingSchedule?.parentId == null
      ? widget.existingSchedule?.state
      : null;

  /// 할 일도 만들지와 넣을 목록(null이면 기본 목록)
  var _createTodo = false;
  String? _todoGroupId;

  /// 고른 태그. 할 일과 연결된 일정이면 태그 칸이 없다(null)
  late final Set<String>? _tagIds =
      widget.existingSchedule?.sourceTodoId != null
      ? null
      : {...?widget.existingSchedule?.tags.map((tag) => tag.id)};

  @override
  void initState() {
    super.initState();

    _titleController = TextEditingController(text: widget.initialTitle);
    _descriptionController = TextEditingController();

    // 기존 일정 데이터가 있으면 사용, 없으면 초기값 설정
    if (widget.existingSchedule != null) {
      final schedule = widget.existingSchedule!;

      // 폼 데이터 초기화
      _titleController.text = schedule.title;
      _descriptionController.text = schedule.description ?? '';

      final start = schedule.startTime.toLocal();
      final end = schedule.endTime.toLocal();
      _range = (start: start, end: end, allDay: fmt.isAllDay(start, end));
      if (schedule.parentId == null) {
        _recurrence = ScheduleRecurrence.fromFields(
          schedule.recurrenceRule,
          schedule.recurrenceEnd,
          anchor: schedule.startTime,
        );
      }
    } else {
      // 새 일정 생성 모드
      final now = DateTime.now();
      final roundedNow = DateTime(
        now.year,
        now.month,
        now.day,
        now.hour,
        (now.minute ~/ 15) * 15, // 15분 단위로 반올림
      );

      final start = widget.initialStartTime ?? roundedNow;
      final end = widget.initialEndTime ?? start.add(const Duration(hours: 1));
      // 받은 시각이 그날 00:00부터 마지막 날 23:59까지면 종일로 연다
      _range = (start: start, end: end, allDay: fmt.isAllDay(start, end));
      _recurrence = const NoRecurrence();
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
    return AppFormSheet(
      title: widget.existingSchedule != null ? '일정 수정' : '새 일정',
      formKey: _formKey,
      actions: AppFormActionBar(
        submitLabel: widget.existingSchedule != null ? '수정' : '저장',
        onSubmit: _submit,
        busy: widget.busy,
      ),
      children: [
        ScheduleTimeRangeFields(value: _range, onChanged: _changeRange),
        if (_recurrence != null)
          ScheduleRecurrenceFields(
            value: _recurrence,
            anchor: _range.start,
            onChanged: _changeRecurrence,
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
        if (_state != null)
          ScheduleStateChips(
            selected: _state,
            onChanged: (state) => setState(() => _state = state),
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

  /// 시간을 바꾼다. 반복이 시작을 따라 바뀌거나 끝 날짜를 밀면 그 칸을 밝힌다
  void _changeRange(ScheduleTimeRange range) {
    setState(() {
      final recurrence = _recurrence;
      if (recurrence != null) {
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
    // 폼 유효성 검사
    if (!_formKey.currentState!.validate()) {
      return;
    }

    // 시간 유효성 검사 (종일이 아닌 경우)
    if (!_range.allDay && _range.end.isBefore(_range.start)) {
      _showErrorSnackBar('종료 시간은 시작 시간보다 늦어야 합니다');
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

  /// 에러 스낵바 표시
  void _showErrorSnackBar(String message) {
    showAppSnackBar(context, message, kind: AppNoticeKind.error);
  }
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
