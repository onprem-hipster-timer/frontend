import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:momeet/features/calendar/domain/schedule_address.dart';
import 'package:momeet/features/calendar/presentation/providers/calendar_providers.dart';
import 'package:momeet/features/calendar/presentation/providers/schedule_detail_providers.dart';
import 'package:momeet/features/todo/presentation/providers/todo_provider.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:momeet/shared/providers/api_providers.dart';

import '../../../../helpers/fake_rest_clients.dart';
import '../../../../helpers/schedule_fixtures.dart';

class MockTodosClient extends Mock implements TodosClient {}

class FakeTodoCreate extends Fake implements TodoCreate {}

class FakeTodoUpdate extends Fake implements TodoUpdate {}

TodoRead _todo() => TodoRead(
  id: 'todo-1',
  title: 'todo',
  todoGroupId: 'g1',
  status: TodoStatus.unscheduled,
  createdAt: DateTime(2025, 1, 1),
);

void main() {
  late MockTodosClient api;

  setUpAll(() {
    registerFallbackValue(FakeTodoCreate());
    registerFallbackValue(FakeTodoUpdate());
  });

  setUp(() {
    api = MockTodosClient();
  });

  ProviderContainer makeContainer() {
    final container = ProviderContainer(
      overrides: [todosApiProvider.overrideWithValue(api)],
    );
    addTearDown(container.dispose);
    return container;
  }

  void stubList() {
    when(
      () => api.readTodosV1TodosGet(
        tagIds: any(named: 'tagIds'),
        todoGroupIds: any(named: 'todoGroupIds'),
        scope: any(named: 'scope'),
        options: any(named: 'options'),
      ),
    ).thenAnswer((_) async => <TodoRead>[]);
  }

  void readTodosCalled(int n) {
    verify(
      () => api.readTodosV1TodosGet(
        tagIds: any(named: 'tagIds'),
        todoGroupIds: any(named: 'todoGroupIds'),
        scope: any(named: 'scope'),
        options: any(named: 'options'),
      ),
    ).called(n);
  }

  group('TodoMutationsNotifier - CUD가 해당 REST API를 호출한다', () {
    test('create', () async {
      stubList();
      when(
        () => api.createTodoV1TodosPost(
          body: any(named: 'body'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((_) async => _todo());

      final container = makeContainer();
      await container
          .read(todoMutationsProvider.notifier)
          .create(TodoCreate(title: 't', todoGroupId: 'g1'));

      verify(
        () => api.createTodoV1TodosPost(
          body: any(named: 'body'),
          options: any(named: 'options'),
        ),
      ).called(1);
    });

    test('update', () async {
      stubList();
      when(
        () => api.updateTodoV1TodosTodoIdPatch(
          todoId: any(named: 'todoId'),
          body: any(named: 'body'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((_) async => _todo());

      final container = makeContainer();
      await container
          .read(todoMutationsProvider.notifier)
          .update('todo-1', TodoUpdate(title: 't2'));

      verify(
        () => api.updateTodoV1TodosTodoIdPatch(
          todoId: 'todo-1',
          body: any(named: 'body'),
          options: any(named: 'options'),
        ),
      ).called(1);
    });

    test('delete', () async {
      stubList();
      when(
        () => api.deleteTodoV1TodosTodoIdDelete(
          todoId: any(named: 'todoId'),
          linkedSchedulePolicy: any(named: 'linkedSchedulePolicy'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((_) async {});

      final container = makeContainer();
      await container.read(todoMutationsProvider.notifier).delete('todo-1');

      verify(
        () => api.deleteTodoV1TodosTodoIdDelete(
          todoId: 'todo-1',
          linkedSchedulePolicy: null,
          options: any(named: 'options'),
        ),
      ).called(1);
    });

    test('delete는 연결 일정 정책을 쿼리로 넘긴다', () async {
      stubList();
      when(
        () => api.deleteTodoV1TodosTodoIdDelete(
          todoId: any(named: 'todoId'),
          linkedSchedulePolicy: any(named: 'linkedSchedulePolicy'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((_) async {});

      final container = makeContainer();
      await container
          .read(todoMutationsProvider.notifier)
          .delete('todo-1', linkedSchedulePolicy: LinkedSchedulePolicy.unlink);

      verify(
        () => api.deleteTodoV1TodosTodoIdDelete(
          todoId: 'todo-1',
          linkedSchedulePolicy: LinkedSchedulePolicy.unlink,
          options: any(named: 'options'),
        ),
      ).called(1);
    });

    test('delete는 연결 타이머 정책을 쿼리로 넘긴다', () async {
      stubList();
      when(
        () => api.deleteTodoV1TodosTodoIdDelete(
          todoId: any(named: 'todoId'),
          linkedSchedulePolicy: any(named: 'linkedSchedulePolicy'),
          linkedTimerPolicy: any(named: 'linkedTimerPolicy'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((_) async {});

      final container = makeContainer();
      await container
          .read(todoMutationsProvider.notifier)
          .delete('todo-1', linkedTimerPolicy: LinkedTimerPolicy.delete);

      verify(
        () => api.deleteTodoV1TodosTodoIdDelete(
          todoId: 'todo-1',
          linkedSchedulePolicy: null,
          linkedTimerPolicy: LinkedTimerPolicy.delete,
          options: any(named: 'options'),
        ),
      ).called(1);
    });
  });

  group('TodoMutationsNotifier - 캐시 갱신', () {
    test('CUD 후 todosProvider가 재조회된다', () async {
      stubList();
      when(
        () => api.deleteTodoV1TodosTodoIdDelete(
          todoId: any(named: 'todoId'),
          linkedSchedulePolicy: any(named: 'linkedSchedulePolicy'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((_) async {});

      final container = makeContainer();
      container.listen(todosProvider(null), (_, _) {});
      await container.read(todosProvider(null).future);
      await container.read(todoMutationsProvider.notifier).delete('todo-1');
      await container.read(todosProvider(null).future);

      readTodosCalled(2);
    });

    group('일정 다시 받기', () {
      late FakeSchedulesClient schedules;
      late int calendarReads;

      /// 달력 일정과 일정 's-1'의 상세를 화면이 보고 있는 것처럼 지켜본다
      Future<ProviderContainer> watching() async {
        stubList();
        when(
          () => api.createTodoV1TodosPost(
            body: any(named: 'body'),
            options: any(named: 'options'),
          ),
        ).thenAnswer((_) async => _todo());
        when(
          () => api.updateTodoV1TodosTodoIdPatch(
            todoId: any(named: 'todoId'),
            body: any(named: 'body'),
            options: any(named: 'options'),
          ),
        ).thenAnswer((_) async => _todo());
        schedules = FakeSchedulesClient([makeSchedule(id: 's-1')]);
        calendarReads = 0;
        final container = ProviderContainer(
          overrides: [
            todosApiProvider.overrideWithValue(api),
            schedulesApiProvider.overrideWithValue(schedules),
            currentSchedulesProvider.overrideWith((ref) async {
              calendarReads++;
              return const [];
            }),
          ],
        );
        addTearDown(container.dispose);
        final detail = scheduleDetailProvider(ScheduleAddress('s-1'));
        container.listen(currentSchedulesProvider, (_, _) {});
        container.listen(detail, (_, _) {});
        await container.read(currentSchedulesProvider.future);
        await container.read(detail.future);
        return container;
      }

      /// 처음 읽은 뒤로 달력 일정과 일정 상세를 다시 받은 횟수
      Future<(int, int)> rereads(ProviderContainer container) async {
        await container.read(currentSchedulesProvider.future);
        await container.read(
          scheduleDetailProvider(ScheduleAddress('s-1')).future,
        );
        return (
          calendarReads - 1,
          schedules.calls.where((call) => call == 'get:s-1').length - 1,
        );
      }

      test('기존 일정을 연결해 만들면 달력 일정과 그 일정의 상세를 다시 받는다', () async {
        final container = await watching();
        await container
            .read(todoMutationsProvider.notifier)
            .create(TodoCreate(title: 't', scheduleId: 's-1'));

        expect(await rereads(container), (1, 1));
      });

      test('기존 일정을 연결하게 고치면 달력 일정과 그 일정의 상세를 다시 받는다', () async {
        final container = await watching();
        await container
            .read(todoMutationsProvider.notifier)
            .update('todo-1', TodoUpdate(scheduleId: 's-1'));

        expect(await rereads(container), (1, 1));
      });

      test('일정을 연결하지 않고 만들거나 고치면 일정은 다시 받지 않는다', () async {
        final container = await watching();
        final mutations = container.read(todoMutationsProvider.notifier);
        await mutations.create(TodoCreate(title: 't'));
        await mutations.update('todo-1', TodoUpdate(title: 't2'));

        expect(await rereads(container), (0, 0));
      });
    });
  });

  group('Mutation - UI operation state', () {
    test('run 성공 시 MutationSuccess가 되고 목록이 갱신된다', () async {
      stubList();
      when(
        () => api.deleteTodoV1TodosTodoIdDelete(
          todoId: any(named: 'todoId'),
          linkedSchedulePolicy: any(named: 'linkedSchedulePolicy'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((_) async {});

      final container = makeContainer();
      container.listen(todosProvider(null), (_, _) {});
      container.listen(deleteTodoMutation, (_, _) {});
      await container.read(todosProvider(null).future);

      await deleteTodoMutation.run(
        container,
        (tsx) => tsx.get(todoMutationsProvider.notifier).delete('todo-1'),
      );

      expect(container.read(deleteTodoMutation).isSuccess, isTrue);
      await container.read(todosProvider(null).future);
      readTodosCalled(2);
    });

    test('run 실패 시 원래 에러를 rethrow하고 MutationError가 된다', () async {
      stubList();
      when(
        () => api.deleteTodoV1TodosTodoIdDelete(
          todoId: any(named: 'todoId'),
          linkedSchedulePolicy: any(named: 'linkedSchedulePolicy'),
          options: any(named: 'options'),
        ),
      ).thenThrow(Exception('delete-failed'));

      final container = makeContainer();
      container.listen(deleteTodoMutation, (_, _) {});

      await expectLater(
        deleteTodoMutation.run(
          container,
          (tsx) => tsx.get(todoMutationsProvider.notifier).delete('todo-1'),
        ),
        throwsA(
          predicate((Object? e) => e.toString().contains('delete-failed')),
        ),
      );

      expect(container.read(deleteTodoMutation).hasError, isTrue);
    });
  });
}
