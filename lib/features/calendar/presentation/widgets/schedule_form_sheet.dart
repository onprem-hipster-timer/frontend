import 'package:material_ui/material_ui.dart';
import 'package:momeet/shared/ui/ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:momeet/features/calendar/domain/schedule_address.dart';
import 'package:momeet/features/calendar/presentation/providers/calendar_providers.dart';
import 'package:momeet/features/calendar/presentation/providers/schedule_detail_providers.dart';
import 'package:momeet/features/calendar/presentation/utils/schedule_detail_route.dart';
import 'package:momeet/features/calendar/presentation/utils/schedule_edit_runner.dart';
import 'package:momeet/features/calendar/presentation/utils/schedule_form_submit.dart';
import 'package:momeet/features/calendar/presentation/utils/source_todo_policy_dialog.dart';
import 'package:momeet/features/calendar/presentation/widgets/schedule_form_sheet_view.dart';
import 'package:momeet/features/tag/presentation/utils/create_tag_from_picker.dart';
import 'package:momeet/features/todo/presentation/providers/todo_group_providers.dart';
import 'package:momeet/features/visibility/data/pending_resource_visibility.dart';
import 'package:momeet/features/visibility/presentation/widgets/visibility_button.dart';
import 'package:momeet/features/visibility/presentation/widgets/visibility_sheet.dart';
import 'package:momeet/shared/domain/terms.dart';
import 'package:momeet/shared/providers/api_providers.dart';
import 'package:momeet/shared/providers/tag_providers.dart';

/// 일정 생성/수정을 위한 Modal Bottom Sheet 위젯. 칸은 [ScheduleFormSheetView]
///
/// FloatingActionButton을 눌렀을 때 올라오는 Bottom Sheet 내부에서 사용됩니다.
/// 일시·반복·태그·상태·설명·제목을 입력받아 새로운 일정을 생성하거나 기존 일정을 수정합니다.
/// 수정은 바뀐 칸만 보낸다. 반복 일정의 회차면 원본 일정을 읽어 반복·상태를 보이고, 회차의 칸은 회차로,
/// 반복·상태는 원본 일정으로 나눠 회차 먼저 보낸다. 한쪽만 저장하지 못하면 그쪽을 알리고 시트를 둔다.
/// 새로 만들면 '일정 보기'(만든 일정의 상세로 이동)가 있는 알림을 띄운다.
/// 새 일정은 공유 설정 시트로 공유 범위를 미리 고르고, 만든 뒤 그 일정에 보낸다(`PUT /v1/visibility/schedule/{id}`).
/// 보내지 못하면 일정은 둔 채(나만 보기) 알린다.
///
/// 테스트: test/features/calendar/presentation/widgets/schedule_form_sheet_test.dart
class ScheduleFormSheet extends ConsumerStatefulWidget {
  /// 초기 시작 시간 (선택사항)
  final DateTime? initialStartTime;

  /// 초기 종료 시간 (선택사항)
  final DateTime? initialEndTime;

  /// 초기 제목 (선택사항)
  final String? initialTitle;

  /// 수정할 기존 일정 (수정 모드인 경우)
  final ScheduleRead? existingSchedule;

  const ScheduleFormSheet({
    super.key,
    this.initialStartTime,
    this.initialEndTime,
    this.initialTitle,
    this.existingSchedule,
  });

  @override
  ConsumerState<ScheduleFormSheet> createState() => _ScheduleFormSheetState();
}

class _ScheduleFormSheetState extends ConsumerState<ScheduleFormSheet> {
  /// 새 일정에 보낼 공유 설정
  final _visibility = PendingResourceVisibility(ResourceType.schedule);

  /// 만들고 공유 설정을 보내는 동안
  bool _submitting = false;

  /// 고치는 일정이 반복 일정의 회차면 그 원본 일정의 주소
  ScheduleAddress? get _seriesAddress {
    final existing = widget.existingSchedule;
    final parentId = existing?.parentId;
    if (parentId == null || existing?.instanceStart == null) return null;
    return ScheduleAddress(parentId);
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existingSchedule != null;
    final isLoading =
        _submitting ||
        (isEdit
            ? ref.watch(updateScheduleMutation).isPending
            : ref.watch(createScheduleMutation).isPending);

    return ScheduleFormSheetView(
      initialStartTime: widget.initialStartTime,
      initialEndTime: widget.initialEndTime,
      initialTitle: widget.initialTitle,
      existingSchedule: widget.existingSchedule,
      series: switch (_seriesAddress) {
        final address? => ref.watch(scheduleDetailProvider(address)),
        null => null,
      },
      tagGroups: ref.watch(tagTreeProvider),
      onCreateTag: (groupId) =>
          createTagFromPicker(context, ref, groupId: groupId),
      todoGroups: isEdit ? null : ref.watch(todoGroupsProvider),
      busy: isLoading,
      onSubmit: _handleSubmit,
      visibilityLevel: _visibility.level,
      onEditVisibility: isEdit ? null : _editVisibility,
    );
  }

  void _editVisibility() {
    showVisibilitySheet(
      context,
      target: _visibility,
      levels: resourceVisibilityLevels,
      announceSaved: false,
      onSaved: (_) async {
        if (mounted) setState(() {});
      },
    );
  }

  /// 폼 제출 처리
  Future<void> _handleSubmit(ScheduleFormValues values) async {
    // 다시 그리기 전에 연달아 누른 저장은 보내지 않는다
    if (_submitting) return;
    if (widget.existingSchedule case final existing?) {
      await _update(existing, values);
    } else {
      await _create(values);
    }
  }

  /// 바뀐 칸만 보낸다. 일부만 저장하지 못하면 무엇을 저장하지 못했는지 알리고 시트를 둔다
  ///
  /// 할 일과 연결된 일정을 반복 일정으로 바꾸면 할 일의 마감일 처리를 먼저 묻고, 닫으면 보내지 않는다.
  Future<void> _update(ScheduleRead existing, ScheduleFormValues values) async {
    SourceTodoPolicy? sourceTodoPolicy;
    if (convertsLinkedToRecurring(existing, values)) {
      sourceTodoPolicy = await showSourceTodoPolicyDialog(
        context,
        scheduleTitle: existing.title,
        reason: SourceTodoPolicyReason.recurring,
      );
      if (sourceTodoPolicy == null) return;
    }
    if (!mounted) return;
    final navigator = Navigator.of(context);
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    final patches = planScheduleEdit(
      existing,
      values,
      series: switch (_seriesAddress) {
        final address? => ref.read(scheduleDetailProvider(address)).value,
        null => null,
      },
      sourceTodoPolicy: sourceTodoPolicy,
    );

    setState(() => _submitting = true);
    final List<(SchedulePatch, Object)> failed;
    try {
      failed = await sendSchedulePatches(container, patches);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
    if (!mounted) return;

    if (failed.isEmpty) {
      navigator.pop();
      scaffoldMessenger.showAppSnackBar(
        '일정이 수정되었습니다',
        kind: AppNoticeKind.success,
      );
      return;
    }
    final error = failed.first.$2;
    debugPrint('일정 수정 에러: $error');
    showAppSnackBar(
      context,
      schedulePartialFailureMessage(patches, failed) ?? '일정 수정에 실패했습니다: $error',
      kind: AppNoticeKind.error,
    );
  }

  Future<void> _create(ScheduleFormValues values) async {
    // BuildContext를 미리 저장 (async gap 경고 방지)
    final navigator = Navigator.of(context);
    final scaffoldMessenger = ScaffoldMessenger.of(context);
    final scheduleCreate = scheduleCreateFrom(values);

    // 시트를 닫은 뒤에도 알림에서 이동할 수 있게 라우터를 잡아 둔다
    final router = GoRouter.of(context);
    final container = ProviderScope.containerOf(context, listen: false);
    // 보내는 사이 시트가 닫혔으면 다시 닫지 않는다(아래 화면이 닫힌다)
    final route = ModalRoute.of(context);
    setState(() => _submitting = true);
    final ScheduleRead created;
    var shared = true;
    try {
      created = await createScheduleMutation.run(
        container,
        (tsx) => tsx
            .get(scheduleMutationsProvider.notifier)
            .createSchedule(scheduleCreate),
      );
      // 공유 설정을 보내지 못해도 만든 일정은 둔다(나만 보기)
      if (_visibility.level != VisibilityLevel.private) {
        try {
          await _visibility.send(
            container.read(visibilityApiProvider),
            created.id,
          );
          container.invalidate(
            scheduleDetailProvider(ScheduleAddress(created.id)),
          );
          container.invalidate(currentSchedulesProvider);
        } catch (error) {
          debugPrint('일정 공유 설정 저장 에러: $error');
          shared = false;
        }
      }
    } catch (error) {
      debugPrint('일정 생성 에러: $error');
      if (mounted) {
        showAppSnackBar(
          context,
          '일정 생성에 실패했습니다: ${error.toString()}',
          kind: AppNoticeKind.error,
        );
      }
      return;
    } finally {
      if (mounted) setState(() => _submitting = false);
    }

    if (!mounted) return;
    if (route?.isActive ?? false) navigator.pop();
    if (shared) {
      scaffoldMessenger.showAppSnackBar(
        '일정이 생성되었습니다',
        kind: AppNoticeKind.success,
        actionLabel: '일정 보기',
        onAction: () => goToScheduleDetail(router, ScheduleAddress(created.id)),
      );
    } else {
      scaffoldMessenger.showAppSnackBar(
        '${Terms.visibility.withJosa('을', '를')} 저장하지 못했습니다. '
        '나만 보기로 만들었습니다',
        kind: AppNoticeKind.error,
      );
    }
  }
}

/// Modal Bottom Sheet를 보여주는 헬퍼 함수 (일정 생성)
///
/// FloatingActionButton의 onPressed에서 호출하여 사용합니다.
///
/// 사용 예:
/// ```dart
/// FloatingActionButton(
///   onPressed: () => showScheduleFormSheet(context),
///   child: const Icon(Icons.add),
/// )
/// ```
Future<void> showScheduleFormSheet(
  BuildContext context, {
  DateTime? initialStartTime,
  DateTime? initialEndTime,
  DateTime? initialDate, // 특정 날짜 클릭 시 사용
  String? initialTitle,
}) {
  // initialDate가 제공되면 해당 날짜의 다음 정각으로 시작 시간 설정
  DateTime? defaultStartTime = initialStartTime;
  DateTime? defaultEndTime = initialEndTime;

  if (initialDate != null && defaultStartTime == null) {
    final now = DateTime.now();
    final targetDate = initialDate;

    // 클릭한 날짜에 현재 시간의 다음 정각으로 설정
    final nextHour = now.hour < 23 ? now.hour + 1 : now.hour;
    defaultStartTime = DateTime(
      targetDate.year,
      targetDate.month,
      targetDate.day,
      nextHour,
      0,
    );
    defaultEndTime = defaultStartTime.add(const Duration(hours: 1));
  }

  return showAppSheet<void>(
    context,
    builder: (context) => ScheduleFormSheet(
      initialStartTime: defaultStartTime,
      initialEndTime: defaultEndTime,
      initialTitle: initialTitle,
    ),
  );
}

/// Modal Bottom Sheet를 보여주는 헬퍼 함수 (일정 수정)
///
/// 기존 일정 데이터를 받아서 수정 폼을 표시합니다.
///
/// 사용 예:
/// ```dart
/// showScheduleEditSheet(context, existingSchedule);
/// ```
Future<void> showScheduleEditSheet(
  BuildContext context,
  ScheduleRead existingSchedule,
) {
  return showAppSheet<void>(
    context,
    builder: (context) => ScheduleFormSheet(existingSchedule: existingSchedule),
  );
}
