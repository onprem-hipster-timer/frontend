import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:momeet/features/calendar/domain/schedule_address.dart';
import 'package:momeet/features/calendar/presentation/providers/schedule_mutations.dart';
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

  ProviderContainer makeContainer() {
    final container = ProviderContainer(
      overrides: [schedulesApiProvider.overrideWithValue(api)],
    );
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
