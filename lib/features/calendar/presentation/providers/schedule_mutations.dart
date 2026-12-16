import 'dart:async';
import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod/experimental/mutation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:momeet/shared/providers/api_providers.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:momeet/features/calendar/domain/schedule_address.dart';
import 'package:momeet/features/calendar/presentation/providers/calendar_providers.dart';
import 'package:momeet/features/calendar/presentation/providers/schedule_detail_providers.dart';
import 'package:momeet/features/todo/presentation/providers/todo_provider.dart';

part 'schedule_mutations.g.dart';

// ============================================================
// 일정 Mutation Provider (생성/수정/삭제)
// ============================================================

/// 일정 CUD side-effect + 관련 provider invalidation을 담당하는 command Notifier.
///
/// UI 작업 상태(pending/error/success)는 아래의 [Mutation]들이 담당한다(#66 전역 반영).
/// 항상 `mutation.run(ref, (tsx) => tsx.get(scheduleMutationsProvider.notifier)
/// .xxx())` 형태로 호출되며, tsx.get이 run 동안 이 notifier를 alive로 유지하므로
/// 호출 화면이 먼저 dispose돼도 invalidate가 정상 실행된다(ref.mounted 가드 불필요).
@riverpod
class ScheduleMutations extends _$ScheduleMutations {
  @override
  void build() {}

  /// 새로운 일정 생성
  ///
  /// [data] 생성할 일정 정보
  /// 성공 시 일정 목록을 새로고침하고 만든 일정을 돌려준다.
  Future<ScheduleRead> createSchedule(ScheduleCreate data) async {
    try {
      final api = ref.read(schedulesApiProvider);
      final createdSchedule = await api.createScheduleV1SchedulesPost(
        body: data,
      );
      ref.invalidate(currentSchedulesProvider);
      // 함께 만든 할 일은 기본 그룹이 이때 처음 생길 수 있어 할 일 목록 전체를 무효화한다
      if (data.createTodoOptions != null) ref.invalidate(todosProvider);
      debugPrint('일정이 성공적으로 생성되었습니다: ${createdSchedule.id}');
      return createdSchedule;
    } catch (error) {
      debugPrint('일정 생성 실패: $error');
      rethrow;
    }
  }

  /// 일정 수정
  ///
  /// [address] 수정할 일정
  /// [data] 수정할 일정 정보
  /// [sourceTodoChanged] 할 일과의 연결을 끊는 수정이면 true (할 일의 마감일이 바뀐다)
  ///
  /// 반복 일정의 원본을 고치면 회차도 바뀌므로 일정 상세는 모두 다시 받는다.
  Future<void> updateSchedule(
    ScheduleAddress address,
    ScheduleUpdate data, {
    RequestOptions? options,
    bool sourceTodoChanged = false,
  }) async {
    try {
      final api = ref.read(schedulesApiProvider);
      final updatedSchedule = await api
          .updateScheduleV1SchedulesScheduleIdPatch(
            scheduleId: address.id,
            instanceStart: address.instanceStart,
            body: data,
            options: options,
          );
      ref.invalidate(currentSchedulesProvider);
      ref.invalidate(scheduleDetailProvider);
      if (sourceTodoChanged) ref.invalidate(todosProvider);
      debugPrint('일정이 성공적으로 수정되었습니다: ${updatedSchedule.id}');
    } catch (error) {
      debugPrint('일정 수정 실패: $error');
      rethrow;
    }
  }

  /// 일정 삭제
  ///
  /// [address] 삭제할 일정
  /// [sourceTodoPolicy] 할 일 마감일에서 만들어진 일정이면 필수 (없으면 서버가 422)
  /// [linkedTimerPolicy] 연결된 타이머가 있으면 필수 (없으면 서버가 422)
  Future<void> deleteSchedule(
    ScheduleAddress address, {
    SourceTodoPolicy? sourceTodoPolicy,
    LinkedTimerPolicy? linkedTimerPolicy,
  }) async {
    try {
      final api = ref.read(schedulesApiProvider);
      await api.deleteScheduleV1SchedulesScheduleIdDelete(
        scheduleId: address.id,
        instanceStart: address.instanceStart,
        sourceTodoPolicy: sourceTodoPolicy,
        linkedTimerPolicy: linkedTimerPolicy,
      );
      ref.invalidate(currentSchedulesProvider);
      debugPrint('일정이 성공적으로 삭제되었습니다: $address');
    } catch (error) {
      debugPrint('일정 삭제 실패: $error');
      rethrow;
    }
  }

  /// 일정 → 할 일 변환. 할 일은 기본 할 일 그룹에 들어간다
  ///
  /// [schedule] 변환할 일정
  Future<void> convertToTodo(ScheduleRead schedule) async {
    final scheduleId = schedule.id;
    try {
      final api = ref.read(schedulesApiProvider);
      await api.createTodoFromScheduleV1SchedulesScheduleIdTodoPost(
        scheduleId: scheduleId,
      );
      ref.invalidate(scheduleDetailProvider(ScheduleAddress.of(schedule)));
      ref.invalidate(currentSchedulesProvider);
      // 기본 그룹이 이때 처음 만들어질 수 있고 할 일 목록은 그룹별이라 family 전체를 무효화한다.
      ref.invalidate(todosProvider);
      debugPrint('일정이 TODO로 변환되었습니다: $scheduleId');
    } catch (error) {
      debugPrint('TODO 변환 실패: $error');
      rethrow;
    }
  }

  /// 일정 이동 (드래그 앤 드롭용)
  ///
  /// [address] 이동할 일정
  /// [newStartTime] 새로운 시작 시간
  /// [newEndTime] 새로운 종료 시간
  Future<void> moveSchedule(
    ScheduleAddress address, {
    required DateTime newStartTime,
    required DateTime newEndTime,
  }) async {
    final scheduleUpdate = ScheduleUpdate(
      startTime: newStartTime.toUtc(),
      endTime: newEndTime.toUtc(),
    );

    await updateSchedule(address, scheduleUpdate);
  }

  /// 일정 리사이즈 (시간 조절용)
  ///
  /// [address] 리사이즈할 일정
  /// [newStartTime] 새로운 시작 시간 (null이면 기존 유지)
  /// [newEndTime] 새로운 종료 시간
  Future<void> resizeSchedule(
    ScheduleAddress address, {
    DateTime? newStartTime,
    required DateTime newEndTime,
  }) async {
    final scheduleUpdate = ScheduleUpdate(
      startTime: newStartTime?.toUtc(),
      endTime: newEndTime.toUtc(),
    );

    await updateSchedule(address, scheduleUpdate);
  }
}

// ============================================================
// Mutations (UI operation state)
// ============================================================

/// 일정 CUD의 UI 작업 상태(pending/error/success)를 담는 Mutation들.
///
/// 사용 예: `await deleteScheduleMutation.run(ref, (tsx) =>
/// tsx.get(scheduleMutationsProvider.notifier).deleteSchedule(address));`
final createScheduleMutation = Mutation<ScheduleRead>(label: 'createSchedule');
final updateScheduleMutation = Mutation<void>(label: 'updateSchedule');
final deleteScheduleMutation = Mutation<void>(label: 'deleteSchedule');
final convertToTodoMutation = Mutation<void>(label: 'convertScheduleToTodo');
