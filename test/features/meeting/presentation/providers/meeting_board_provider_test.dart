import 'dart:async';

import 'package:dio/dio.dart'
    show DioException, DioExceptionType, RequestOptions, Response;
import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momeet/core/auth/auth_user.dart';
import 'package:momeet/features/meeting/domain/meeting_board.dart';
import 'package:momeet/features/meeting/domain/meeting_brush.dart';
import 'package:momeet/features/meeting/domain/meeting_grid.dart';
import 'package:momeet/features/meeting/domain/my_availability.dart';
import 'package:momeet/features/meeting/presentation/providers/meeting_autosave.dart';
import 'package:momeet/features/meeting/presentation/providers/meeting_providers.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:timezone/data/latest.dart' as tz;

import '../../meeting_fixtures.dart';

/// 서울 2027년 3월 1일 [hour]시 [minute]분의 UTC 시각
DateTime seoul(int hour, [int minute = 0]) =>
    DateTime.utc(2027, 3, 1, hour - 9, minute);

const wait = Duration(seconds: 1);

final provider = meetingBoardProvider('meeting-1');

/// 받은 저장 본문을 (시작, 끝) 목록으로
List<(DateTime, DateTime)> slotsOf(List<TimeSlotCreate> body) => [
  for (final slot in body) (slot.startTime.toUtc(), slot.endTime.toUtc()),
];

/// 3월 1일 열의 [rows]줄 칸(6시부터 30분)
List<MeetingCell> cells(MeetingBoardState state, Iterable<int> rows) => [
  for (final row in rows) state.board.grid.at(0, row)!,
];

const available = MeetingAnswer.available;
const unavailable = MeetingAnswer.unavailable;
const unanswered = MeetingAnswer.unanswered;

/// 3월 1일 열의 [rows]줄 칸을 [answer]로
Map<MeetingCell, MeetingAnswer> answers(
  MeetingBoardState state,
  Iterable<int> rows,
  MeetingAnswer answer,
) => {for (final cell in cells(state, rows)) cell: answer};

void main() {
  setUpAll(tz.initializeTimeZones);

  late FakeMeetingsClient meetings;

  setUp(() {
    meetings = FakeMeetingsClient(meeting: makeMeeting())
      ..availability = [
        availabilityOf('a', name: '민수', slots: [(seoul(6), seoul(8))]),
      ];
  });

  /// 화면처럼 provider를 듣는 컨테이너와 그 구독을 만들고 불러올 때까지 기다린다
  (ProviderContainer, ProviderSubscription<AsyncValue<MeetingBoardState>>) open(
    FakeAsync async, {
    String? name = '지현',
  }) {
    final container = ProviderContainer(
      overrides: meetingOverrides(meetings: meetings, name: name),
    );
    final subscription = container.listen(provider, (_, _) {});
    async.flushMicrotasks();
    return (container, subscription);
  }

  MeetingBoardState read(ProviderContainer container) =>
      container.read(provider).requireValue;

  test('미팅과 모든 참여자의 가능 시간을 불러와 다른 참여자가 되는 칸을 센다', () {
    fakeAsync((async) {
      final (container, _) = open(async);
      final state = read(container);

      expect(state.status, MeetingSaveStatus.idle);
      expect(state.board.me, isNull);
      expect(state.board.othersAt(state.board.grid.at(0, 0)!), {'a'});
      expect(meetings.availabilityReads, 1);
      container.dispose();
    });
  });

  test('처음 칠하면 기다렸다가 계정 이름으로 참여하고 맞닿은 칸을 한 구간으로 저장한다', () {
    fakeAsync((async) {
      final (container, _) = open(async);
      final notifier = container.read(provider.notifier);
      notifier.paint(answers(read(container), [6, 7, 8], available));

      expect(read(container).status, MeetingSaveStatus.saving);
      expect(
        read(container).board.answerAt(read(container).board.grid.at(0, 7)!),
        available,
      );
      expect(meetings.participations, isEmpty);

      async.elapse(wait);
      expect(meetings.participations, ['지현']);
      expect(meetings.puts.single.$1, 'participant-user-1');
      expect(slotsOf(meetings.puts.single.$2), [(seoul(9), seoul(10, 30))]);
      expect(read(container).status, MeetingSaveStatus.saved);
      expect(read(container).board.me?.displayName, '지현');
      expect(meetings.availabilityReads, 2, reason: '저장한 뒤 다시 받는다');
      container.dispose();
    });
  });

  /// 받은 저장 본문 중 [kind] 구간
  List<(DateTime, DateTime)> kindOf(
    List<TimeSlotCreate> body,
    TimeSlotKind kind,
  ) => slotsOf([
    for (final slot in body)
      if (slot.kind == kind) slot,
  ]);

  /// 3월 1일 열의 [rows]줄을 [brush]로 한 번 칠한 결과(화면의 붓질과 같다)
  Map<MeetingCell, MeetingAnswer> stroke(
    MeetingBoardState state,
    Iterable<int> rows,
    MeetingAnswer brush, {
    bool clear = false,
  }) => brushStroke(
    state.board.answerAt,
    cells(state, rows),
    brush,
    clear: clear,
  );

  test('한 날에 두 붓을 섞어 칠하면 칠한 칸만 종류마다 합쳐 겹치지 않게 저장하고 나머지는 보내지 않는다', () {
    fakeAsync((async) {
      final (container, _) = open(async);
      final notifier = container.read(provider.notifier);
      notifier.paint(stroke(read(container), [0, 1, 4], available));
      notifier.paint(stroke(read(container), [2, 3, 10], unavailable));
      async.elapse(wait);

      final body = meetings.puts.single.$2;
      expect(kindOf(body, TimeSlotKind.available), [
        (seoul(6), seoul(7)),
        (seoul(8), seoul(8, 30)),
      ]);
      expect(kindOf(body, TimeSlotKind.unavailable), [
        (seoul(7), seoul(8)),
        (seoul(11), seoul(11, 30)),
      ]);
      expect(body.map((slot) => slot.toJson()['kind']).toSet(), {
        'available',
        'unavailable',
      });
      container.dispose();
    });
  });

  test('불가능만 칠한 날도 칠한 칸만 unavailable로 저장하고 그날 나머지를 채우지 않는다', () {
    fakeAsync((async) {
      final (container, _) = open(async);
      container
          .read(provider.notifier)
          .paint(stroke(read(container), [1, 2], unavailable));
      async.elapse(wait);

      final body = meetings.puts.single.$2;
      expect(kindOf(body, TimeSlotKind.unavailable), [
        (seoul(6, 30), seoul(7, 30)),
      ]);
      expect(kindOf(body, TimeSlotKind.available), isEmpty);
      container.dispose();
    });
  });

  test('가능 칸을 불가능으로 덮어쓰고 지운 칸은 빼서 저장한다', () {
    fakeAsync((async) {
      meetings.availability.add(
        availabilityOf(
          'participant-user-1',
          userId: 'user-1',
          slots: [(seoul(6), seoul(8))],
        ),
      );
      final (container, _) = open(async);
      final notifier = container.read(provider.notifier);
      notifier.paint(stroke(read(container), [1], unavailable));
      notifier.paint(stroke(read(container), [3], available, clear: true));
      async.elapse(wait);

      final body = meetings.puts.single.$2;
      expect(kindOf(body, TimeSlotKind.available), [
        (seoul(6), seoul(6, 30)),
        (seoul(7), seoul(7, 30)),
      ]);
      expect(kindOf(body, TimeSlotKind.unavailable), [
        (seoul(6, 30), seoul(7)),
      ]);
      container.dispose();
    });
  });

  test('다른 곳에서 저장한 빈틈 있는 불가능 날도 칠한 그대로 보이고 그대로 보낸다', () {
    fakeAsync((async) {
      meetings.availability.add(
        availabilityOf(
          'participant-user-1',
          userId: 'user-1',
          unavailable: [(seoul(9), seoul(10))],
        ),
      );
      final (container, _) = open(async);
      final board = read(container).board;
      expect(board.answerAt(board.grid.at(0, 0)!), unanswered);
      expect(board.answerAt(board.grid.at(0, 6)!), unavailable);
      container.read(provider.notifier).paint({
        board.grid.at(1, 0)!: available,
      });
      async.elapse(wait);

      final body = meetings.puts.single.$2;
      expect(kindOf(body, TimeSlotKind.unavailable), [(seoul(9), seoul(10))]);
      expect(kindOf(body, TimeSlotKind.available), [
        (DateTime.utc(2027, 3, 1, 21), DateTime.utc(2027, 3, 1, 21, 30)),
      ]);
      container.dispose();
    });
  });

  test('겹친다고 거절되면(422) 저장하지 못한 상태로 두고, 저장하기가 다시 참여하지 않고 같은 본문을 다시 보낸다', () {
    fakeAsync((async) {
      final request = RequestOptions(
        path: '/v1/meetings/meeting-1/availability',
      );
      meetings.putError = DioException(
        requestOptions: request,
        type: DioExceptionType.badResponse,
        response: Response(requestOptions: request, statusCode: 422),
      );
      final (container, _) = open(async);
      final notifier = container.read(provider.notifier);
      notifier.paint(answers(read(container), [0], unavailable));
      async.elapse(wait);

      expect(read(container).status, MeetingSaveStatus.failed);
      expect(
        read(container).board.answerAt(read(container).board.grid.at(0, 0)!),
        unavailable,
      );

      bool? saved;
      notifier.finishSaving().then((value) => saved = value);
      async.flushMicrotasks();
      expect(saved, isTrue);
      expect(meetings.participations, hasLength(1));
      expect(meetings.puts, hasLength(2));
      expect(meetings.puts.last.$2, meetings.puts.first.$2);
      expect(read(container).status, MeetingSaveStatus.saved);
      container.dispose();
    });
  });

  test('계정 이름이 없으면 참여자로 참여한다', () {
    fakeAsync((async) {
      final (container, _) = open(async, name: null);
      container
          .read(provider.notifier)
          .paint(answers(read(container), [0], available));
      async.elapse(wait);

      expect(meetings.participations, ['참여자']);
      container.dispose();
    });
  });

  test('이미 참여했으면 다시 참여하지 않고 저장된 시각 위에 칠한 칸을 더해 보낸다', () {
    fakeAsync((async) {
      meetings.availability.add(
        availabilityOf(
          'participant-user-1',
          userId: 'user-1',
          slots: [(seoul(6), seoul(7)), (seoul(20), seoul(21))],
        ),
      );
      final (container, _) = open(async);
      container
          .read(provider.notifier)
          .paint(answers(read(container), [2], available));
      async.elapse(wait);

      expect(meetings.participations, isEmpty);
      expect(slotsOf(meetings.puts.single.$2), [
        (seoul(6), seoul(7, 30)),
        (seoul(20), seoul(21)),
      ], reason: '격자 밖(20시)의 저장된 시각은 그대로 둔다');
      container.dispose();
    });
  });

  test('잇달아 칠하고 지우면 마지막으로 바꾼 뒤 한 번만, 최종 칸으로 저장한다', () {
    fakeAsync((async) {
      final (container, _) = open(async);
      final notifier = container.read(provider.notifier);
      for (final row in [0, 1, 2, 3]) {
        notifier.paint(answers(read(container), [row], available));
        async.elapse(const Duration(milliseconds: 200));
      }
      notifier.paint(answers(read(container), [1], unanswered));
      async.elapse(wait);

      expect(meetings.participations, hasLength(1));
      expect(meetings.puts, hasLength(1));
      expect(slotsOf(meetings.puts.single.$2), [
        (seoul(6), seoul(6, 30)),
        (seoul(7), seoul(8)),
      ]);
      container.dispose();
    });
  });

  test('칠한 칸을 모두 지우면 빈 목록을 저장한다', () {
    fakeAsync((async) {
      meetings.availability.add(
        availabilityOf(
          'participant-user-1',
          userId: 'user-1',
          slots: [(seoul(6), seoul(7))],
        ),
      );
      final (container, _) = open(async);
      container
          .read(provider.notifier)
          .paint(answers(read(container), [0, 1], unanswered));
      async.elapse(wait);

      expect(meetings.puts.single.$2, isEmpty);
      container.dispose();
    });
  });

  test('저장하지 못하면 칠한 칸을 남겨 두고, 저장하기가 참여부터 이어서 저장한다', () {
    fakeAsync((async) {
      meetings.participateError = StateError('끊김');
      final (container, _) = open(async);
      final notifier = container.read(provider.notifier);
      notifier.paint(answers(read(container), [0], available));
      async.elapse(wait);

      expect(read(container).status, MeetingSaveStatus.failed);
      expect(meetings.puts, isEmpty);
      expect(
        read(container).board.answerAt(read(container).board.grid.at(0, 0)!),
        available,
      );

      bool? saved;
      notifier.finishSaving().then((value) => saved = value);
      async.flushMicrotasks();
      expect(saved, isTrue);
      expect(meetings.participations, ['지현', '지현']);
      expect(slotsOf(meetings.puts.single.$2), [(seoul(6), seoul(6, 30))]);
      expect(read(container).status, MeetingSaveStatus.saved);
      container.dispose();
    });
  });

  test('참여한 뒤 저장만 실패하면 다시 시도할 때 다시 참여하지 않는다', () {
    fakeAsync((async) {
      meetings.putError = StateError('끊김');
      final (container, _) = open(async);
      final notifier = container.read(provider.notifier);
      notifier.paint(answers(read(container), [0], available));
      async.elapse(wait);
      expect(read(container).status, MeetingSaveStatus.failed);

      notifier.paint(answers(read(container), [1], available));
      async.elapse(wait);

      expect(meetings.participations, hasLength(1));
      expect(slotsOf(meetings.puts.last.$2), [(seoul(6), seoul(7))]);
      expect(read(container).status, MeetingSaveStatus.saved);
      container.dispose();
    });
  });

  test('다시 받기가 실패해도 저장은 저장됨이다', () {
    fakeAsync((async) {
      final (container, _) = open(async);
      meetings.availabilityError = Exception('끊김');
      container
          .read(provider.notifier)
          .paint(answers(read(container), [0], available));
      async.elapse(wait);

      expect(read(container).status, MeetingSaveStatus.saved);
      expect(read(container).board.me, isNotNull);
      container.dispose();
    });
  });

  test('저장하기 전에 화면을 떠나도 기다리던 저장을 보내고, 끝나면 값을 버린다', () {
    fakeAsync((async) {
      final (container, subscription) = open(async);
      container
          .read(provider.notifier)
          .paint(answers(read(container), [0], available));
      subscription.close();
      async.flushMicrotasks();
      expect(container.exists(provider), isTrue);

      async.elapse(wait);
      expect(meetings.puts, hasLength(1));
      async.elapse(wait);
      expect(container.exists(provider), isFalse);
      container.dispose();
    });
  });

  test('저장하지 못한 채 떠나면 값을 버리지 않고 돌아와서 저장하기로 다시 보낼 수 있다', () {
    fakeAsync((async) {
      meetings.putError = StateError('끊김');
      final (container, subscription) = open(async);
      container
          .read(provider.notifier)
          .paint(answers(read(container), [0], available));
      async.elapse(wait);
      subscription.close();
      async.elapse(wait);

      expect(container.exists(provider), isTrue);
      final back = container.listen(provider, (_, _) {});
      expect(back.read().requireValue.status, MeetingSaveStatus.failed);
      expect(meetings.availabilityReads, 1, reason: '다시 불러오지 않는다');

      bool? saved;
      container
          .read(provider.notifier)
          .finishSaving()
          .then((value) => saved = value);
      async.flushMicrotasks();
      expect(saved, isTrue);
      expect(meetings.puts, hasLength(2));
      expect(read(container).status, MeetingSaveStatus.saved);
      container.dispose();
    });
  });

  test('이 모임에서 이름을 바꾸면 참여 요청을 새 이름으로 다시 보내고 참여자 이름이 바뀐다', () {
    fakeAsync((async) {
      meetings.availability.add(
        availabilityOf('participant-user-1', name: '지현', userId: 'user-1'),
      );
      final (container, _) = open(async);
      unawaited(container.read(provider.notifier).rename('  새 이름 '));
      async.flushMicrotasks();

      expect(meetings.participations, ['새 이름']);
      final board = read(container).board;
      expect(board.me?.displayName, '새 이름');
      expect(board.nameOf('participant-user-1'), '새 이름');
      container.dispose();
    });
  });

  test('아직 참여하지 않았을 때 칠한 칸은 계정 이름으로 사람 수에 든다', () {
    fakeAsync((async) {
      final (container, _) = open(async);
      container
          .read(provider.notifier)
          .paint(answers(read(container), [0], available));

      final board = read(container).board;
      expect(board.peopleAt(board.grid.at(0, 0)!), {
        'a',
        MeetingBoard.pendingSelfId,
      });
      container.dispose();
    });
  });

  group('입력과 한눈에 보기', () {
    test('내 답이 없으면 입력으로 시작한다', () {
      fakeAsync((async) {
        final (container, _) = open(async);

        expect(read(container).editing, isTrue);
        container.dispose();
      });
    });

    test('불가능만 답해 두었어도 한눈에 보기로 시작한다', () {
      fakeAsync((async) {
        meetings.availability.add(
          availabilityOf(
            'me',
            userId: 'user-1',
            unavailable: [(seoul(6), seoul(7))],
          ),
        );
        final (container, _) = open(async);

        expect(read(container).editing, isFalse);
        container.dispose();
      });
    });

    test('입력으로 바꿨다가 한눈에 보기로 돌아가도 칸과 저장 상태는 그대로다', () {
      fakeAsync((async) {
        meetings.availability.add(
          availabilityOf('me', userId: 'user-1', slots: [(seoul(6), seoul(7))]),
        );
        final (container, _) = open(async);
        final notifier = container.read(provider.notifier);
        final before = read(container);

        notifier.edit();
        expect(read(container).editing, isTrue);
        notifier.view();

        final after = read(container);
        expect(after.editing, isFalse);
        expect(after.board, same(before.board));
        expect(after.status, MeetingSaveStatus.idle);
        expect(meetings.puts, isEmpty);
        container.dispose();
      });
    });

    test('한눈에 보기에서 되돌리면 되돌린 칸을 저장하며 입력으로 바꾸고, 되돌릴 것이 없으면 그대로 둔다', () {
      fakeAsync((async) {
        final (container, _) = open(async);
        final notifier = container.read(provider.notifier);
        notifier.undo();
        expect(read(container).editing, isTrue, reason: '처음에는 입력이다');

        notifier.paint(answers(read(container), [0], available));
        async.elapse(wait);
        notifier.view();
        notifier.undo();

        expect(read(container).editing, isTrue);
        expect(
          read(container).board.answerAt(cells(read(container), [0]).single),
          unanswered,
        );

        notifier.view();
        notifier.undo();
        expect(read(container).editing, isFalse);
        container.dispose();
      });
    });
  });

  group('다시 불러와도 입력과 한눈에 보기는 그대로', () {
    /// 내(user-1) 답이 있는 모임
    void mine() => meetings.availability.add(
      availabilityOf('me', userId: 'user-1', slots: [(seoul(6), seoul(7))]),
    );

    /// 모임 설정을 저장한 뒤처럼 미팅을 다시 받는다
    void refetch(ProviderContainer container, FakeAsync async) {
      final before = meetings.reads.length;
      container.invalidate(meetingProvider('meeting-1'));
      async.elapse(Duration.zero);
      expect(meetings.reads.length, before + 1, reason: '미팅을 다시 받았다');
      expect(container.read(provider).isLoading, isFalse);
    }

    test('답해 둔 채 칠하는 중에 미팅을 다시 받으면 칠하는 중 그대로다', () {
      fakeAsync((async) {
        mine();
        final (container, _) = open(async);
        container.read(provider.notifier).edit();

        refetch(container, async);

        expect(read(container).editing, isTrue);
        container.dispose();
      });
    });

    test('모두의 시간을 보는 중에 미팅을 다시 받으면 보는 중 그대로다', () {
      fakeAsync((async) {
        final (container, _) = open(async);
        container.read(provider.notifier).view();

        refetch(container, async);

        expect(read(container).editing, isFalse);
        container.dispose();
      });
    });

    test('처음 한 칸을 칠해 저장한 뒤 미팅을 다시 받아도 칠하는 중 그대로다', () {
      fakeAsync((async) {
        final (container, _) = open(async);
        final notifier = container.read(provider.notifier);
        notifier.paint(answers(read(container), [0], available));
        async.elapse(wait);
        async.flushMicrotasks();
        expect(meetings.puts, hasLength(1));

        refetch(container, async);

        expect(read(container).board.answered, isTrue);
        expect(read(container).editing, isTrue);
        container.dispose();
      });
    });

    test('같은 사람이 이름만 바꾸면 칠하는 중 그대로다', () {
      fakeAsync((async) {
        mine();
        final session = ValueNotifier<AuthUser?>(meetingUser());
        final container = ProviderContainer(
          overrides: meetingOverrides(meetings: meetings, session: session),
        );
        container.listen(provider, (_, _) {});
        async.flushMicrotasks();
        container.read(provider.notifier).edit();

        session.value = meetingUser(name: '새 이름');
        async.elapse(Duration.zero);
        expect(container.read(provider).isLoading, isFalse);

        expect(read(container).editing, isTrue);
        container.dispose();
      });
    });

    test('다른 사람으로 바뀌면 그 사람의 답으로 처음처럼 정한다', () {
      fakeAsync((async) {
        mine();
        meetings.availability.add(
          availabilityOf('b', userId: 'user-2', slots: [(seoul(8), seoul(9))]),
        );
        final session = ValueNotifier<AuthUser?>(meetingUser());
        final container = ProviderContainer(
          overrides: meetingOverrides(meetings: meetings, session: session),
        );
        container.listen(provider, (_, _) {});
        async.flushMicrotasks();
        container.read(provider.notifier).edit();

        session.value = AuthUser(
          id: 'user-2',
          email: 'b@example.com',
          emailVerified: true,
          name: '서연',
        );
        async.elapse(Duration.zero);
        expect(container.read(provider).isLoading, isFalse);

        expect(read(container).editing, isFalse, reason: '서연은 답해 두었다');
        container.dispose();
      });
    });
  });

  group('주인의 참여자 빼기', () {
    setUp(() {
      meetings.availability = [
        availabilityOf('a', name: '민수', slots: [(seoul(6), seoul(8))]),
        availabilityOf(
          'g',
          name: '하준',
          guest: true,
          slots: [(seoul(6), seoul(8))],
        ),
      ];
    });

    List<String> shown(ProviderContainer container) => [
      for (final p in read(container).board.participants) p.id,
    ];

    Set<String> others(ProviderContainer container) {
      final board = read(container).board;
      return board.othersAt(board.grid.at(0, 0)!);
    }

    test('빼면 바로 화면에서 빠지고 요청은 확정할 때까지 보내지 않는다', () {
      fakeAsync((async) {
        final (container, _) = open(async);
        container.read(provider.notifier).remove('a');

        expect(shown(container), ['g']);
        expect(others(container), {'g'});
        async.elapse(const Duration(minutes: 1));
        expect(meetings.removedParticipants, isEmpty);
        container.dispose();
      });
    });

    test('되돌리면 다시 보이고 요청을 보내지 않으며, 그 뒤 확정해도 보내지 않는다', () {
      fakeAsync((async) {
        final (container, _) = open(async);
        final notifier = container.read(provider.notifier)..remove('a');

        notifier.undoRemove('a');
        expect(shown(container), ['a', 'g']);
        unawaited(notifier.confirmRemove('a'));
        async.flushMicrotasks();

        expect(meetings.removedParticipants, isEmpty);
        container.dispose();
      });
    });

    test('확정하면 참여자 id로 한 번만 보내고 다시 받은 뒤에도 빠져 있다', () {
      fakeAsync((async) {
        final (container, _) = open(async);
        final notifier = container.read(provider.notifier)..remove('g');

        unawaited(notifier.confirmRemove('g'));
        unawaited(notifier.confirmRemove('g'));
        async.flushMicrotasks();

        expect(meetings.removedParticipants, ['g'], reason: '게스트도 참여자 id로 뺀다');
        expect(meetings.availabilityReads, 2, reason: '뺀 뒤 다시 받는다');
        expect(shown(container), ['a']);
        container.dispose();
      });
    });

    test('보내지 못하면 다시 보이고 오류를 넘긴다', () {
      fakeAsync((async) {
        meetings.removeError = StateError('끊김');
        final (container, _) = open(async);
        final notifier = container.read(provider.notifier)..remove('a');

        Object? error;
        notifier.confirmRemove('a').catchError((Object e) => error = e);
        async.flushMicrotasks();

        expect(error, isA<StateError>());
        expect(shown(container), ['a', 'g']);
        expect(others(container), {'a', 'g'});
        container.dispose();
      });
    });

    test('이미 없는 참여자(404)면 뺀 것으로 본다', () {
      fakeAsync((async) {
        meetings.removeError = notFound('MeetingParticipantNotFoundError');
        final (container, _) = open(async);
        final notifier = container.read(provider.notifier)..remove('a');

        Object? error;
        notifier.confirmRemove('a').catchError((Object e) => error = e);
        async.flushMicrotasks();

        expect(error, isNull);
        expect(shown(container), ['g']);
        container.dispose();
      });
    });

    test('둘을 잇달아 빼면 각각 되돌리거나 보낸다', () {
      fakeAsync((async) {
        final (container, _) = open(async);
        final notifier = container.read(provider.notifier)
          ..remove('a')
          ..remove('g');
        expect(shown(container), isEmpty);
        expect(read(container).board.othersTotal, 0);

        unawaited(notifier.confirmRemove('a'));
        notifier.undoRemove('g');
        async.flushMicrotasks();

        expect(meetings.removedParticipants, ['a']);
        expect(shown(container), ['g']);
        container.dispose();
      });
    });

    test('빼기를 기다리는 동안 화면을 떠나도 값을 버리지 않고, 확정해 보낸 뒤에 버린다', () {
      fakeAsync((async) {
        final gate = meetings.removeGate = Completer<void>();
        final (container, subscription) = open(async);
        final notifier = container.read(provider.notifier)..remove('a');
        subscription.close();
        async.elapse(const Duration(minutes: 1));
        expect(container.exists(provider), isTrue);

        unawaited(notifier.confirmRemove('a'));
        async.flushMicrotasks();
        expect(meetings.removedParticipants, ['a']);
        expect(container.exists(provider), isTrue, reason: '보내는 중');

        gate.complete();
        async.flushMicrotasks();
        async.elapse(wait);
        expect(container.exists(provider), isFalse);
        container.dispose();
      });
    });

    test('되돌린 뒤 떠나면 값을 버린다', () {
      fakeAsync((async) {
        final (container, subscription) = open(async);
        container.read(provider.notifier)
          ..remove('a')
          ..undoRemove('a');
        subscription.close();
        async.elapse(wait);

        expect(container.exists(provider), isFalse);
        container.dispose();
      });
    });

    test('빼기를 기다리는 동안 칠한 것을 저장해도 빼기는 그대로 기다린다', () {
      fakeAsync((async) {
        final (container, subscription) = open(async);
        final notifier = container.read(provider.notifier)
          ..remove('a')
          ..paint(answers(read(container), [0], available));
        subscription.close();
        async.elapse(wait);

        expect(meetings.puts, hasLength(1));
        expect(container.exists(provider), isTrue, reason: '빼기를 기다린다');
        expect(shown(container), ['g', 'participant-user-1']);
        unawaited(notifier.confirmRemove('a'));
        async.flushMicrotasks();
        expect(meetings.removedParticipants, ['a']);
        container.dispose();
      });
    });
  });

  group('되돌리기', () {
    /// 3월 1일 열 [row]줄 칸의 내 답
    MeetingAnswer answerAt(ProviderContainer container, int row) {
      final board = read(container).board;
      return board.answerAt(board.grid.at(0, row)!);
    }

    test('되돌리면 칠하기 전 칸으로 바꿔 칠한 것처럼 저장하고, 다시 하면 칠한 칸으로 저장한다', () {
      fakeAsync((async) {
        final (container, _) = open(async);
        final notifier = container.read(provider.notifier);
        notifier.paint(answers(read(container), [0, 1], available));
        async.elapse(wait);
        expect(slotsOf(meetings.puts.single.$2), [(seoul(6), seoul(7))]);

        notifier.undo();
        expect(answerAt(container, 0), unanswered);
        expect(answerAt(container, 1), unanswered);
        expect(read(container).status, MeetingSaveStatus.saving);
        async.elapse(wait);
        expect(meetings.puts, hasLength(2));
        expect(meetings.puts.last.$2, isEmpty);
        expect(read(container).status, MeetingSaveStatus.saved);

        notifier.redo();
        expect(answerAt(container, 0), available);
        expect(answerAt(container, 1), available);
        async.elapse(wait);
        expect(meetings.puts, hasLength(3));
        expect(slotsOf(meetings.puts.last.$2), [(seoul(6), seoul(7))]);
        container.dispose();
      });
    });

    test('두 번 칠하면 나중에 칠한 것부터 한 번에 하나씩 되돌린다', () {
      fakeAsync((async) {
        final (container, _) = open(async);
        final notifier = container.read(provider.notifier);
        notifier.paint(answers(read(container), [0], available));
        notifier.paint(answers(read(container), [0, 1], unavailable));

        notifier.undo();
        expect(answerAt(container, 0), available);
        expect(answerAt(container, 1), unanswered);

        notifier.undo();
        expect(answerAt(container, 0), unanswered);
        container.dispose();
      });
    });

    test('되돌리거나 다시 할 것이 없으면 아무것도 바꾸지 않고 저장하지 않는다', () {
      fakeAsync((async) {
        final (container, _) = open(async);
        final before = read(container);

        container.read(provider.notifier)
          ..undo()
          ..redo();
        async.elapse(wait);

        expect(read(container), same(before));
        expect(meetings.puts, isEmpty);
        container.dispose();
      });
    });

    test('게스트에서 옮겨 온 시간으로 내 칸이 바뀌면 그 전에 칠한 것은 되돌리지 않는다', () {
      fakeAsync((async) {
        final (container, _) = open(async);
        final notifier = container.read(provider.notifier);
        notifier.paint(answers(read(container), [0], available));

        notifier
          ..applyImported(
            availabilityOf(
              'participant-user-1',
              userId: 'user-1',
              slots: [(seoul(9), seoul(10))],
            ),
          )
          ..undo();

        expect(answerAt(container, 6), available, reason: '옮겨 온 시간');
        expect(answerAt(container, 0), available);
        container.dispose();
      });
    });

    test('가능 시간을 다시 받으면(reload) 그 전에 칠한 것은 되돌리지 않는다', () {
      fakeAsync((async) {
        final (container, _) = open(async);
        final notifier = container.read(provider.notifier);
        notifier.paint(answers(read(container), [0], available));
        unawaited(notifier.reload());
        async.flushMicrotasks();

        notifier.undo();

        expect(answerAt(container, 0), available);
        container.dispose();
      });
    });

    test('모임을 다시 불러오는 사이에 이전 격자에 칠한 것은 새 격자에서 되돌리지 않는다', () {
      fakeAsync((async) {
        final (container, _) = open(async);
        final gate = meetings.availabilityGate = Completer<void>();
        meetings.meeting = makeMeeting(
          mode: MeetingMode.daily,
          startTime: '00:00:00',
          endTime: '00:00:00',
        );
        container.invalidate(meetingProvider('meeting-1'));
        async.elapse(Duration.zero);

        // 다시 불러오는 동안에는 이전 격자가 남아 칠할 수 있다
        container
            .read(provider.notifier)
            .paint(answers(read(container), [0], available));
        gate.complete();
        async.flushMicrotasks();
        expect(read(container).board.grid.mode, MeetingMode.daily);

        container.read(provider.notifier).undo();

        expect(read(container).board.mine.edits, isEmpty);
        container.dispose();
      });
    });

    test('화면을 떠나면 기록을 버려 돌아와서 되돌려도 바뀌지 않는다', () {
      fakeAsync((async) {
        meetings.putError = StateError('끊김');
        final (container, subscription) = open(async);
        container
            .read(provider.notifier)
            .paint(answers(read(container), [0], available));
        async.elapse(wait);
        subscription.close();
        async.elapse(wait);

        final back = container.listen(provider, (_, _) {});
        container.read(provider.notifier).undo();
        async.elapse(wait);

        expect(back.read().requireValue.status, MeetingSaveStatus.failed);
        expect(answerAt(container, 0), available);
        expect(meetings.puts, hasLength(1));
        container.dispose();
      });
    });
  });
}
