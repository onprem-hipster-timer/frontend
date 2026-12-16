import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:momeet/features/calendar/domain/schedule_address.dart';
import 'package:momeet/features/calendar/presentation/providers/schedule_detail_providers.dart';
import 'package:momeet/features/calendar/presentation/providers/schedule_mutations.dart';
import 'package:momeet/features/todo/presentation/providers/todo_provider.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:momeet/shared/providers/api_providers.dart';

import '../../../../helpers/schedule_fixtures.dart';

class MockSchedulesClient extends Mock implements SchedulesClient {}

class FakeScheduleCreate extends Fake implements ScheduleCreate {}

class FakeScheduleUpdate extends Fake implements ScheduleUpdate {}

void main() {
  late MockSchedulesClient api;

  setUpAll(() {
    registerFallbackValue(FakeScheduleCreate());
    registerFallbackValue(FakeScheduleUpdate());
  });

  setUp(() {
    api = MockSchedulesClient();
  });

  /// 다시 받은 횟수: 다른 일정의 상세와 할 일 목록
  late int detailReads;
  late int todoReads;

  ProviderContainer makeContainer() {
    detailReads = 0;
    todoReads = 0;
    final container = ProviderContainer(
      overrides: [
        schedulesApiProvider.overrideWithValue(api),
        scheduleDetailProvider(ScheduleAddress('other')).overrideWith((
          ref,
        ) async {
          detailReads++;
          return makeSchedule();
        }),
        todosProvider(null).overrideWith((ref) async {
          todoReads++;
          return const [];
        }),
      ],
    );
    container.listen(
      scheduleDetailProvider(ScheduleAddress('other')),
      (_, _) {},
    );
    container.listen(todosProvider(null), (_, _) {});
    addTearDown(container.dispose);
    return container;
  }

  final createData = ScheduleCreate(
    title: 's',
    startTime: DateTime.utc(2026, 1, 1, 9),
    endTime: DateTime.utc(2026, 1, 1, 10),
  );

  ScheduleMutations notifier(ProviderContainer c) =>
      c.read(scheduleMutationsProvider.notifier);

  group('ScheduleMutations - CUD가 REST API를 호출한다 (Mutation 경유)', () {
    test('createSchedule', () async {
      when(
        () => api.createScheduleV1SchedulesPost(body: any(named: 'body')),
      ).thenAnswer((_) async => makeSchedule());

      final c = makeContainer();
      await createScheduleMutation.run(
        c,
        (tsx) => tsx
            .get(scheduleMutationsProvider.notifier)
            .createSchedule(createData),
      );

      verify(
        () => api.createScheduleV1SchedulesPost(body: any(named: 'body')),
      ).called(1);
    });

    test('updateSchedule', () async {
      when(
        () => api.updateScheduleV1SchedulesScheduleIdPatch(
          scheduleId: any(named: 'scheduleId'),
          body: any(named: 'body'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((_) async => makeSchedule());

      final c = makeContainer();
      await updateScheduleMutation.run(
        c,
        (tsx) => tsx
            .get(scheduleMutationsProvider.notifier)
            .updateSchedule(ScheduleAddress('s1'), ScheduleUpdate(title: 's2')),
      );

      verify(
        () => api.updateScheduleV1SchedulesScheduleIdPatch(
          scheduleId: 's1',
          body: any(named: 'body'),
          options: any(named: 'options'),
        ),
      ).called(1);
    });

    test('deleteSchedule', () async {
      when(
        () => api.deleteScheduleV1SchedulesScheduleIdDelete(
          scheduleId: any(named: 'scheduleId'),
          instanceStart: any(named: 'instanceStart'),
          sourceTodoPolicy: any(named: 'sourceTodoPolicy'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((_) async {});

      final c = makeContainer();
      await deleteScheduleMutation.run(
        c,
        (tsx) => tsx
            .get(scheduleMutationsProvider.notifier)
            .deleteSchedule(ScheduleAddress('s1')),
      );

      verify(
        () => api.deleteScheduleV1SchedulesScheduleIdDelete(
          scheduleId: 's1',
          instanceStart: any(named: 'instanceStart'),
          sourceTodoPolicy: null,
          options: any(named: 'options'),
        ),
      ).called(1);
    });

    test('deleteSchedule은 원본 할 일 정책을 쿼리로 넘긴다', () async {
      when(
        () => api.deleteScheduleV1SchedulesScheduleIdDelete(
          scheduleId: any(named: 'scheduleId'),
          instanceStart: any(named: 'instanceStart'),
          sourceTodoPolicy: any(named: 'sourceTodoPolicy'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((_) async {});

      final c = makeContainer();
      await c
          .read(scheduleMutationsProvider.notifier)
          .deleteSchedule(
            ScheduleAddress('s1'),
            sourceTodoPolicy: SourceTodoPolicy.keepDeadline,
          );

      verify(
        () => api.deleteScheduleV1SchedulesScheduleIdDelete(
          scheduleId: 's1',
          instanceStart: any(named: 'instanceStart'),
          sourceTodoPolicy: SourceTodoPolicy.keepDeadline,
          options: any(named: 'options'),
        ),
      ).called(1);
    });

    test('deleteSchedule은 연결 타이머 정책을 쿼리로 넘긴다', () async {
      when(
        () => api.deleteScheduleV1SchedulesScheduleIdDelete(
          scheduleId: any(named: 'scheduleId'),
          instanceStart: any(named: 'instanceStart'),
          sourceTodoPolicy: any(named: 'sourceTodoPolicy'),
          linkedTimerPolicy: any(named: 'linkedTimerPolicy'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((_) async {});

      final c = makeContainer();
      await c
          .read(scheduleMutationsProvider.notifier)
          .deleteSchedule(
            ScheduleAddress('s1'),
            linkedTimerPolicy: LinkedTimerPolicy.unlink,
          );

      verify(
        () => api.deleteScheduleV1SchedulesScheduleIdDelete(
          scheduleId: 's1',
          instanceStart: any(named: 'instanceStart'),
          sourceTodoPolicy: null,
          linkedTimerPolicy: LinkedTimerPolicy.unlink,
          options: any(named: 'options'),
        ),
      ).called(1);
    });

    test('convertToTodo는 할 일 그룹 없이(기본 그룹으로) 바꾼다', () async {
      when(
        () => api.createTodoFromScheduleV1SchedulesScheduleIdTodoPost(
          scheduleId: any(named: 'scheduleId'),
          todoGroupId: any(named: 'todoGroupId'),
        ),
      ).thenAnswer((_) async {});

      final c = makeContainer();
      await convertToTodoMutation.run(
        c,
        (tsx) => tsx
            .get(scheduleMutationsProvider.notifier)
            .convertToTodo(makeSchedule(id: 's1')),
      );

      verify(
        () => api.createTodoFromScheduleV1SchedulesScheduleIdTodoPost(
          scheduleId: 's1',
          todoGroupId: null,
        ),
      ).called(1);
    });

    test('moveSchedule는 updateSchedule API를 호출한다', () async {
      when(
        () => api.updateScheduleV1SchedulesScheduleIdPatch(
          scheduleId: any(named: 'scheduleId'),
          body: any(named: 'body'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((_) async => makeSchedule());

      final c = makeContainer();
      await notifier(c).moveSchedule(
        ScheduleAddress('s1'),
        newStartTime: DateTime.utc(2026, 1, 2, 9),
        newEndTime: DateTime.utc(2026, 1, 2, 10),
      );

      verify(
        () => api.updateScheduleV1SchedulesScheduleIdPatch(
          scheduleId: 's1',
          body: any(named: 'body'),
          options: any(named: 'options'),
        ),
      ).called(1);
    });
  });

  group('고친 뒤 다시 받는 것', () {
    void answerUpdate() => when(
      () => api.updateScheduleV1SchedulesScheduleIdPatch(
        scheduleId: any(named: 'scheduleId'),
        body: any(named: 'body'),
        options: any(named: 'options'),
      ),
    ).thenAnswer((_) async => makeSchedule());

    Future<void> settle(ProviderContainer c) async {
      await c.read(scheduleDetailProvider(ScheduleAddress('other')).future);
      await c.read(todosProvider(null).future);
    }

    test('일정을 고치면 다른 일정의 상세도 다시 받고, 할 일은 다시 받지 않는다', () async {
      answerUpdate();
      final c = makeContainer();
      await settle(c);

      await notifier(
        c,
      ).updateSchedule(ScheduleAddress('s1'), const ScheduleUpdate(title: 't'));
      await settle(c);

      expect(detailReads, 2);
      expect(todoReads, 1);
    });

    test('할 일과의 연결을 끊는 수정이면 할 일 목록도 다시 받는다', () async {
      answerUpdate();
      final c = makeContainer();
      await settle(c);

      await notifier(c).updateSchedule(
        ScheduleAddress('s1'),
        const ScheduleUpdate(recurrenceRule: 'FREQ=DAILY'),
        sourceTodoChanged: true,
      );
      await settle(c);

      expect(todoReads, 2);
    });

    test('할 일도 함께 만들면 할 일 목록을 다시 받고, 아니면 받지 않는다', () async {
      when(
        () => api.createScheduleV1SchedulesPost(body: any(named: 'body')),
      ).thenAnswer((_) async => makeSchedule());
      final c = makeContainer();
      await settle(c);

      await notifier(c).createSchedule(createData);
      await settle(c);
      expect(todoReads, 1);

      await notifier(c).createSchedule(
        createData.copyWith(createTodoOptions: const CreateTodoOptions()),
      );
      await settle(c);
      expect(todoReads, 2);
    });
  });

  group('Mutation - UI operation state', () {
    test('run 성공 시 상태가 MutationSuccess가 된다', () async {
      when(
        () => api.deleteScheduleV1SchedulesScheduleIdDelete(
          scheduleId: any(named: 'scheduleId'),
          instanceStart: any(named: 'instanceStart'),
          sourceTodoPolicy: any(named: 'sourceTodoPolicy'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((_) async {});

      final c = makeContainer();
      c.listen(deleteScheduleMutation, (_, _) {});

      await deleteScheduleMutation.run(
        c,
        (tsx) => tsx
            .get(scheduleMutationsProvider.notifier)
            .deleteSchedule(ScheduleAddress('s1')),
      );

      expect(c.read(deleteScheduleMutation).isSuccess, isTrue);
    });

    test('run 실패 시 원래 에러를 rethrow하고 MutationError가 된다', () async {
      when(
        () => api.deleteScheduleV1SchedulesScheduleIdDelete(
          scheduleId: any(named: 'scheduleId'),
          instanceStart: any(named: 'instanceStart'),
          sourceTodoPolicy: any(named: 'sourceTodoPolicy'),
          options: any(named: 'options'),
        ),
      ).thenThrow(Exception('delete-failed'));

      final c = makeContainer();
      c.listen(deleteScheduleMutation, (_, _) {});

      await expectLater(
        deleteScheduleMutation.run(
          c,
          (tsx) => tsx
              .get(scheduleMutationsProvider.notifier)
              .deleteSchedule(ScheduleAddress('s1')),
        ),
        throwsA(
          predicate((Object? e) => e.toString().contains('delete-failed')),
        ),
      );

      expect(c.read(deleteScheduleMutation).hasError, isTrue);
    });
  });
}
