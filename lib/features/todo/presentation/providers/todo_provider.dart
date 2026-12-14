// Todo Feature - Providers
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod/experimental/mutation.dart';
import 'package:momeet/core/network/explicit_null_interceptor.dart';
import 'package:momeet/features/calendar/presentation/providers/calendar_providers.dart';
import 'package:momeet/features/calendar/presentation/providers/schedule_detail_providers.dart';
import 'package:momeet/shared/providers/api_providers.dart';
import 'package:momeet/shared/api/rest/export.dart';

import '../utils/todo_tree_builder.dart';

// ============================================================
// Todo 목록 조회 Provider
// ============================================================

/// Todo 목록 조회 Provider
///
/// 선택적으로 그룹 ID로 필터링할 수 있습니다.
final todosProvider = FutureProvider.family<List<TodoRead>, String?>((
  ref,
  groupId,
) async {
  final api = ref.watch(todosApiProvider);

  final response = await api.readTodosV1TodosGet(
    todoGroupIds: groupId != null ? [groupId] : null,
    tagIds: null,
  );

  return response;
});

/// 할 일 하나. 볼 때마다 새로 받는다
final todoByIdProvider = FutureProvider.autoDispose.family<TodoRead, String>(
  (ref, todoId) =>
      ref.watch(todosApiProvider).readTodoV1TodosTodoIdGet(todoId: todoId),
);

/// 모든 Todo 조회 (그룹 필터 없음)
final allTodosProvider = FutureProvider<List<TodoRead>>((ref) async {
  return ref.watch(todosProvider(null).future);
});

// ============================================================
// Todo 트리 구조 Provider
// ============================================================

/// Todo 트리 구조 Provider
///
/// 평면 목록을 계층형 트리로 변환합니다.
final todoTreeProvider = FutureProvider.family<TodoTree, String?>((
  ref,
  groupId,
) async {
  final todos = await ref.watch(todosProvider(groupId).future);
  return buildTodoTree(todos);
});

/// 모든 Todo의 트리 구조
final allTodoTreeProvider = FutureProvider<TodoTree>((ref) async {
  return ref.watch(todoTreeProvider(null).future);
});

// ============================================================
// Todo Mutations Provider (생성/수정/삭제)
// ============================================================

/// Todo 뮤테이션 Notifier
///
/// 생성, 수정, 삭제 작업을 처리하고 목록을 자동으로 갱신합니다.
/// Todo CUD side-effect + 목록 invalidation을 담당하는 command Notifier.
///
/// UI 작업 상태(pending/error/success)는 이 클래스가 아니라 아래의 [Mutation]들이
/// 담당한다(#66 전역 반영). 항상 `mutation.run(ref, (tsx) =>
/// tsx.get(todoMutationsProvider.notifier).xxx())` 형태로 호출되며, tsx.get이 run
/// 동안 이 notifier를 alive로 유지하므로 호출 화면이 먼저 dispose돼도 invalidate가
/// 정상 실행된다. 그래서 메서드마다 ref.mounted 가드가 필요 없다.
class TodoMutationsNotifier extends Notifier<void> {
  @override
  void build() {}

  /// 새 Todo 생성
  Future<TodoRead> create(TodoCreate data) async {
    final api = ref.read(todosApiProvider);
    final response = await api.createTodoV1TodosPost(body: data);
    ref.invalidate(todosProvider);
    if (data.scheduleId != null) _invalidateSchedules();
    return response;
  }

  /// 기존 일정을 연결하면 그 일정(수정이면 전에 연결된 일정도)의 연결이 바뀌므로 일정을 다시 받는다
  void _invalidateSchedules() {
    ref.invalidate(currentSchedulesProvider);
    ref.invalidate(scheduleDetailProvider);
  }

  /// Todo 수정
  Future<TodoRead> update(
    String todoId,
    TodoUpdate data, {
    RequestOptions? options,
  }) async {
    final api = ref.read(todosApiProvider);
    final response = await api.updateTodoV1TodosTodoIdPatch(
      todoId: todoId,
      body: data,
      options: options,
    );
    ref.invalidate(todosProvider);
    if (data.scheduleId != null) _invalidateSchedules();
    return response;
  }

  /// Todo 삭제
  /// 삭제. 연결된 캘린더 일정이 있으면 [linkedSchedulePolicy], 연결된 타이머가 있으면
  /// [linkedTimerPolicy]가 필요하다(없으면 서버가 422).
  Future<void> delete(
    String todoId, {
    LinkedSchedulePolicy? linkedSchedulePolicy,
    LinkedTimerPolicy? linkedTimerPolicy,
  }) async {
    final api = ref.read(todosApiProvider);
    await api.deleteTodoV1TodosTodoIdDelete(
      todoId: todoId,
      linkedSchedulePolicy: linkedSchedulePolicy,
      linkedTimerPolicy: linkedTimerPolicy,
    );
    ref.invalidate(todosProvider);
  }

  /// 부모 변경 (드래그 앤 드롭)
  ///
  /// [newParentId]가 null이면 루트로 이동합니다.
  Future<TodoRead> changeParent(String todoId, String? newParentId) async {
    return update(
      todoId,
      TodoUpdate(parentId: newParentId),
      options: newParentId == null ? explicitNulls(['parent_id']) : null,
    );
  }

  /// 상태 변경
  Future<TodoRead> changeStatus(String todoId, TodoStatus newStatus) async {
    return update(todoId, TodoUpdate(status: newStatus));
  }
}

/// Todo 뮤테이션 Provider (작업 실행 + 목록 invalidation; UI 상태는 아래 Mutation)
final todoMutationsProvider = NotifierProvider<TodoMutationsNotifier, void>(
  TodoMutationsNotifier.new,
);

// ============================================================
// Mutations (UI operation state)
// ============================================================

/// Todo CUD의 UI 작업 상태(pending/error/success)를 담는 Mutation들.
///
/// 사용 예: `await createTodoMutation.run(ref, (tsx) =>
/// tsx.get(todoMutationsProvider.notifier).create(data));`
/// 상태 구독: `ref.watch(createTodoMutation).isPending`
final createTodoMutation = Mutation<TodoRead>(label: 'createTodo');
final updateTodoMutation = Mutation<TodoRead>(label: 'updateTodo');
final deleteTodoMutation = Mutation<void>(label: 'deleteTodo');

// ============================================================
// UI 상태 Providers
// ============================================================

/// 확장된 노드 ID 집합 Notifier
class ExpandedTodoIdsNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() => {};

  void add(String id) {
    state = {...state, id};
  }

  void remove(String id) {
    final newSet = Set<String>.from(state);
    newSet.remove(id);
    state = newSet;
  }

  void toggle(String id) {
    if (state.contains(id)) {
      remove(id);
    } else {
      add(id);
    }
  }

  void clear() {
    state = {};
  }

  void addAll(Iterable<String> ids) {
    state = {...state, ...ids};
  }
}

/// 확장된 노드 ID 집합 Provider
final expandedTodoIdsProvider =
    NotifierProvider<ExpandedTodoIdsNotifier, Set<String>>(
      ExpandedTodoIdsNotifier.new,
    );

/// 선택된 Todo ID Notifier
class SelectedTodoIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void select(String? id) {
    state = id;
  }

  void clear() {
    state = null;
  }
}

/// 선택된 Todo ID Provider
final selectedTodoIdProvider =
    NotifierProvider<SelectedTodoIdNotifier, String?>(
      SelectedTodoIdNotifier.new,
    );

/// 드래그 중인 Todo ID Notifier
class DraggingTodoIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  void setDragging(String? id) {
    state = id;
  }

  void clear() {
    state = null;
  }
}

/// 현재 드래그 중인 Todo ID Provider
final draggingTodoIdProvider =
    NotifierProvider<DraggingTodoIdNotifier, String?>(
      DraggingTodoIdNotifier.new,
    );
