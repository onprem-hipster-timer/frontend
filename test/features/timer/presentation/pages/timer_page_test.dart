import 'dart:async';
import 'package:momeet/core/providers/retry_policy.dart';
import 'dart:math' as math;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:momeet/shared/ui/ui.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:momeet/core/network/server_clock.dart';
import 'package:momeet/core/providers/auth_provider.dart';
import 'package:momeet/features/timer/presentation/pages/timer_page.dart';
import 'package:momeet/features/timer/presentation/widgets/timer_dashboard.dart';
import 'package:momeet/features/timer/presentation/widgets/digital_clock.dart';
import 'package:momeet/features/timer/presentation/widgets/current_task_display.dart';
import 'package:momeet/features/timer/presentation/widgets/timer_history_list.dart';
import 'package:momeet/features/timer/presentation/widgets/timer_history_item.dart';
import 'package:momeet/features/timer/presentation/widgets/shared_timer_item.dart';
import 'package:momeet/features/timer/presentation/providers/break_timer_provider.dart';
import 'package:momeet/features/timer/presentation/providers/timer_providers.dart';
import 'package:momeet/features/timer/presentation/widgets/timer_dial.dart';
import 'package:momeet/features/timer/presentation/widgets/timer_dial_painter.dart';
import 'package:momeet/features/timer/presentation/widgets/timer_share_sheet.dart';
import 'package:momeet/features/visibility/presentation/widgets/visibility_button.dart';
import 'package:momeet/features/todo/presentation/providers/todo_provider.dart';
import 'package:momeet/features/todo/presentation/widgets/todo_status_selector_view.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:momeet/shared/domain/timer_elapsed.dart';
import 'package:momeet/shared/api/ws/timer_ws_messages.dart';
import 'package:momeet/shared/providers/api_providers.dart';
import 'package:momeet/shared/providers/friend_providers.dart';
import 'package:momeet/shared/widgets/scaffold_with_nav.dart';

import '../../../../helpers/fake_timer_repository.dart';
import '../../../../helpers/pump_app.dart';
import '../../../../helpers/timer_fixtures.dart';
import '../../../../helpers/timer_gallery_finders.dart';
import '../../../../helpers/start_timer_sheet_driver.dart';
import 'package:momeet/shared/domain/terms.dart';

final _confirmTitle = '${Terms.timer} ${Terms.complete}';
final _confirmContent =
    '${Terms.timer.withJosa('을', '를')} ${Terms.complete}하시겠습니까?\n${Terms.complete}한 ${Terms.timer.withJosa('은', '는')} 다시 시작할 수 없습니다.\n잠시 멈추려면 일시정지를 이용해 주세요.';

/// 타이머를 완료한 뒤의 알림
final _completedNotice =
    '${Terms.timer.withJosa('을', '를')} ${Terms.complete}했습니다';

/// 진행 중인 타이머가 없을 때의 대시보드 문구
final _noRunningTimer = '진행 중인 ${Terms.timer.withJosa('이', '가')} 없습니다';

void main() {
  TimerWsTimerEvent activity({
    String action = 'start',
    String? displayName,
    String? timerTitle,
  }) {
    return TimerWsTimerEvent(
      id: 'msg-1',
      type: 'timer.updated',
      fromUser: 'friend-1',
      timestamp: DateTime.utc(2026, 11, 6),
      payload: TimerWsEventPayload(
        action: action,
        actorName: displayName,
        timer: makeTimer(
          id: 'timer-1',
          status: TimerStatus.running,
        ).copyWith(title: timerTitle),
      ),
    );
  }

  // ============================================================
  // friendActivityMessage — 문구 매핑 (순수 함수)
  // ============================================================
  group('friendActivityMessage', () {
    group('actor_name 처리', () {
      test('actor_name이 있으면 이름이 문구에 반영된다', () {
        final msg = friendActivityMessage(activity(displayName: '홍길동'));
        expect(msg, contains('홍길동님이'));
      });

      test('actor_name이 null이면 "친구" fallback을 쓴다', () {
        final msg = friendActivityMessage(activity());
        expect(msg, startsWith('친구님이'));
      });

      test('actor_name이 빈 문자열이면 "친구" fallback을 쓴다', () {
        final msg = friendActivityMessage(activity(displayName: '   '));
        expect(msg, startsWith('친구님이'));
      });
    });

    group('action별 문구', () {
      test('start', () {
        expect(
          friendActivityMessage(activity(action: 'start', displayName: '철수')),
          '철수님이 타이머를 시작했습니다',
        );
      });

      test('pause', () {
        expect(
          friendActivityMessage(activity(action: 'pause', displayName: '철수')),
          '철수님이 타이머를 일시정지했습니다',
        );
      });

      test('resume', () {
        expect(
          friendActivityMessage(activity(action: 'resume', displayName: '철수')),
          '철수님이 타이머를 재개했습니다',
        );
      });

      test('stop', () {
        expect(
          friendActivityMessage(activity(action: 'stop', displayName: '철수')),
          '철수님이 타이머를 완료했습니다',
        );
      });
    });

    group('그 외 action — generic fallback', () {
      test('update는 generic fallback으로 처리된다', () {
        expect(
          friendActivityMessage(activity(action: 'update', displayName: '철수')),
          '철수님의 타이머 상태가 변경되었습니다',
        );
      });

      test('delete는 generic fallback으로 처리된다', () {
        expect(
          friendActivityMessage(activity(action: 'delete', displayName: '철수')),
          '철수님의 타이머 상태가 변경되었습니다',
        );
      });

      test('알 수 없는 action은 generic fallback으로 처리된다', () {
        expect(
          friendActivityMessage(
            activity(action: 'whatever', displayName: '철수'),
          ),
          '철수님의 타이머 상태가 변경되었습니다',
        );
      });
    });

    test('timerTitle이 있으면 "<제목> 타이머"로 표시된다', () {
      final msg = friendActivityMessage(
        activity(displayName: '철수', timerTitle: '집중'),
      );
      expect(msg, '철수님이 집중 타이머를 시작했습니다');
    });
  });

  // ============================================================
  // TimerPage — 친구 활동 수신 시 SnackBar 표시 (provider 동작)
  // ============================================================
  group('친구 활동 SnackBar', () {
    late StreamController<TimerWsTimerEvent> controller;

    setUp(() => controller = StreamController<TimerWsTimerEvent>());
    tearDown(() => controller.close());

    Widget buildPage() {
      return pumpApp(
        const TimerPage(),
        overrides: [
          // UI-scoped 알림 스트림을 제어 가능한 컨트롤러로 대체
          timerFriendActivityProvider.overrideWith((ref) => controller.stream),
          // 실제 REST/WS·주기 타이머 호출을 막기 위한 대체
          activeTimerProvider.overrideWithValue(const AsyncData(null)),
          timerHistoryProvider.overrideWith(
            (ref) => Future.value(<TimerRead>[]),
          ),
          timerTickerProvider.overrideWith(
            (ref) => Stream.value(Duration.zero),
          ),
          // 휴식은 로그인한 사용자와 내 활성 타이머 목록을 본다
          currentUserProvider.overrideWithValue(null),
          myActiveTimersProvider.overrideWithBuild(
            (ref, _) => const <TimerRead>[],
          ),
        ],
      );
    }

    testWidgets('친구 활동 이벤트 수신 시 SnackBar가 문구와 함께 표시된다', (tester) async {
      await tester.pumpWidget(buildPage());
      await tester.pump();

      controller.add(activity(action: 'start', displayName: '영희'));
      await tester.pump(); // 스트림 이벤트 전달
      await tester.pump(); // SnackBar 등장 프레임

      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('영희님이 타이머를 시작했습니다'), findsOneWidget);
    });

    testWidgets('actor_name이 없으면 SnackBar에 "친구" fallback이 표시된다', (
      tester,
    ) async {
      await tester.pumpWidget(buildPage());
      await tester.pump();

      controller.add(activity(action: 'pause'));
      await tester.pump();
      await tester.pump();

      expect(find.text('친구님이 타이머를 일시정지했습니다'), findsOneWidget);
    });

    testWidgets('친구 타이머의 시간 종료(expire)는 알리지 않고 이어 온 정지만 알린다', (tester) async {
      await tester.pumpWidget(buildPage());
      await tester.pump();

      // 시간이 끝난 타이머를 완료하면 서버는 expire, stop을 차례로 보낸다
      controller.add(
        activity(action: 'expire', displayName: '철수', timerTitle: '집중'),
      );
      controller.add(
        activity(action: 'stop', displayName: '철수', timerTitle: '집중'),
      );
      await tester.pump();
      await tester.pump();

      expect(find.byType(SnackBar), findsOneWidget);
      expect(find.text('철수님이 집중 타이머를 완료했습니다'), findsOneWidget);

      // 정지 알림이 사라진 뒤에도 시간 종료 알림은 뜨지 않는다
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
    });
  });

  // ============================================================
  // TimerPage — 완료 확인 모달 (대시보드 + 히스토리)
  // ============================================================
  group('TimerPage 완료 확인', () {
    testWidgets('완료 버튼을 탭하면 확인 다이얼로그를 표시한다', (tester) async {
      final timer = makeTimer(id: 'timer-1', status: TimerStatus.running);
      final controller = _FakeTimerController();

      await _pumpTimerPage(tester, timer: timer, controller: controller);

      await tester.tap(_dashboardFabByIcon(Icons.check));
      await tester.pumpAndSettle();

      expect(find.text(_confirmTitle), findsOneWidget);
      expect(find.text(_confirmContent), findsOneWidget);
      expect(find.widgetWithText(TextButton, '취소'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, '완료'), findsOneWidget);
    });

    testWidgets('취소를 탭하면 다이얼로그를 닫고 정지하지 않는다', (tester) async {
      final timer = makeTimer(id: 'timer-1', status: TimerStatus.running);
      final controller = _FakeTimerController();

      await _pumpTimerPage(tester, timer: timer, controller: controller);

      await tester.tap(_dashboardFabByIcon(Icons.check));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, '취소'));
      await tester.pumpAndSettle();

      expect(find.text(_confirmTitle), findsNothing);
      expect(controller.stopCalled, isFalse);
    });

    testWidgets('완료를 탭하면 정지하고 새 타이머 시작 액션을 표시한다', (tester) async {
      final timer = makeTimer(id: 'timer-1', status: TimerStatus.running);
      final controller = _FakeTimerController();

      await _pumpTimerPage(tester, timer: timer, controller: controller);

      await tester.tap(_dashboardFabByIcon(Icons.check));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, '완료'));
      await tester.pumpAndSettle();

      expect(controller.stopCalled, isTrue);
      // 확인 시점에 캡처한 활성 타이머 id로 정지해야 한다 (async race 방지).
      expect(controller.stoppedTimerId, 'timer-1');
      expect(find.text(_completedNotice), findsOneWidget);
      expect(find.text('새 타이머 시작'), findsOneWidget);
    });

    testWidgets('RUNNING 상태에서 일시정지는 큰 FAB이고 완료는 작은 FAB이다', (tester) async {
      final timer = makeTimer(id: 'timer-1', status: TimerStatus.running);
      final controller = _FakeTimerController();

      await _pumpTimerPage(tester, timer: timer, controller: controller);

      final completeSize = tester.getSize(_dashboardFabByIcon(Icons.check));
      final pauseSize = tester.getSize(_dashboardFabByIcon(Icons.pause));

      expect(pauseSize.width, greaterThan(completeSize.width));
      expect(pauseSize.height, greaterThan(completeSize.height));
    });

    testWidgets('대시보드와 타이머 목록의 완료 버튼은 툴팁이 완료다', (tester) async {
      final timer = makeTimer(id: 'timer-1', status: TimerStatus.running);
      final controller = _FakeTimerController();

      await _pumpTimerPage(tester, timer: timer, controller: controller);

      expect(find.byTooltip('완료'), findsNWidgets(2));
      expect(find.byTooltip('정지'), findsNothing);
    });

    testWidgets('일시정지는 확인 없이 바로 보낸다', (tester) async {
      final controller = _FakeTimerController();

      await _pumpTimerPage(
        tester,
        timer: makeTimer(id: 'timer-1', status: TimerStatus.running),
        controller: controller,
      );
      await tester.tap(_dashboardFabByIcon(Icons.pause));
      await tester.pump();

      expect(_popups, findsNothing);
      expect(controller.paused, isTrue);
    });

    testWidgets('재개는 확인 없이 바로 보낸다', (tester) async {
      final controller = _FakeTimerController();

      await _pumpTimerPage(
        tester,
        timer: makeTimer(id: 'timer-1', status: TimerStatus.paused),
        controller: controller,
      );
      await tester.tap(_dashboardFabByIcon(Icons.play_arrow));
      await tester.pump();

      expect(_popups, findsNothing);
      expect(controller.resumed, isTrue);
    });

    testWidgets('히스토리 목록 완료 버튼도 확인 다이얼로그를 거친다', (tester) async {
      final timer = makeTimer(id: 'timer-1', status: TimerStatus.running);
      final controller = _FakeTimerController();

      await _pumpTimerPage(tester, timer: timer, controller: controller);

      await tester.tap(_historyCompleteButton());
      await tester.pumpAndSettle();

      expect(find.text(_confirmTitle), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, '취소'));
      await tester.pumpAndSettle();

      expect(controller.stopCalled, isFalse);
    });
  });

  // ============================================================
  // TimerPage — 남은 시간 (대시보드 + 타이머 목록)
  // ============================================================
  group('명령 중 표시', () {
    Future<void> pumpLoading(
      WidgetTester tester, {
      required TimerRead? timer,
      List<TimerRead>? history,
      Map<String, TimerRead> views = const {},
    }) async {
      await tester.pumpWidget(
        pumpApp(
          const TimerPage(),
          overrides: [
            ..._timerOverrides(
              timer: timer,
              history: history ?? [?timer],
              controller: _LoadingTimerController(),
            ),
            timerViewsProvider.overrideWith(() => _FixedViews(views)),
          ],
        ),
      );
      await tester.pump();
      await tester.pump();
    }

    testWidgets('새 타이머를 시작하는 동안 시작 버튼 안에 진행 표시를 두고 다시 열지 않는다', (tester) async {
      await pumpLoading(tester, timer: null);

      final fab = find.byType(FloatingActionButton);
      expect(fab, findsOneWidget);
      expect(
        find.descendant(
          of: fab,
          matching: find.byType(CircularProgressIndicator),
        ),
        findsOneWidget,
      );
      expect(tester.widget<FloatingActionButton>(fab).onPressed, isNull);
    });

    testWidgets('활성 타이머가 있으면 컨트롤러 상태와 무관하게 버튼을 그대로 둔다', (tester) async {
      await pumpLoading(
        tester,
        timer: makeTimer(id: 'timer-1', status: TimerStatus.running),
      );

      expect(_dashboardFabByIcon(Icons.pause), findsOneWidget);
      expect(_dashboardFabByIcon(Icons.check), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byTooltip('일시정지'), findsOneWidget);
    });

    testWidgets('타이머 목록은 명령 응답 전 값을 목록보다 먼저 보인다', (tester) async {
      final listed = makeTimer(id: 'timer-1', status: TimerStatus.running);
      await pumpLoading(
        tester,
        timer: null,
        history: [listed],
        views: {'timer-1': listed.copyWith(status: TimerStatus.paused)},
      );

      expect(
        find.descendant(
          of: _historyItem('timer-1'),
          matching: find.text('일시정지'),
        ),
        findsOneWidget,
      );
      expect(find.byTooltip('재개'), findsOneWidget);
      expect(find.byTooltip('일시정지'), findsNothing);
    });

    testWidgets('목록 값이 더 나중이면 목록 값을 보인다', (tester) async {
      final listed = makeTimer(
        id: 'timer-1',
        status: TimerStatus.running,
      ).copyWith(updatedAt: DateTime.utc(2026, 1, 1, 0, 5));
      await pumpLoading(
        tester,
        timer: null,
        history: [listed],
        views: {
          'timer-1': listed.copyWith(
            status: TimerStatus.paused,
            updatedAt: DateTime.utc(2026, 1, 1),
          ),
        },
      );

      expect(find.byTooltip('일시정지'), findsOneWidget);
      expect(find.byTooltip('재개'), findsNothing);
    });
  });

  group('남은 시간 표시', () {
    testWidgets('대시보드는 할당 시간에서 경과 시간을 뺀 남은 시간을 보여 준다', (tester) async {
      final timer = makeTimer(
        id: 'timer-1',
        status: TimerStatus.paused,
        allocatedDuration: 25 * 60,
        elapsedTime: 5 * 60,
      );

      await _pumpTimerPage(
        tester,
        timer: timer,
        controller: _FakeTimerController(),
      );

      expect(_clockText(tester), '00:20:00');
      expect(find.text('시간 종료'), findsNothing);
    });

    testWidgets('남은 시간이 0이면 00:00:00과 시간 종료를 보여 주고 모달은 띄우지 않는다', (
      tester,
    ) async {
      final timer = makeTimer(
        id: 'timer-1',
        status: TimerStatus.running,
        allocatedDuration: 60,
        elapsedTime: 90,
      );

      await _pumpTimerPage(
        tester,
        timer: timer,
        controller: _FakeTimerController(),
      );

      expect(_clockText(tester), '00:00:00');
      expect(find.text('시간 종료'), findsOneWidget);
      expect(_popups, findsNothing);
      final clock = tester.widget<Text>(
        find.descendant(
          of: find.byType(DigitalClock),
          matching: find.byType(Text),
        ),
      );
      final colors = Theme.of(tester.element(find.byType(DigitalClock)));
      expect(clock.style?.color, colors.colorScheme.error);
    });

    testWidgets('타이머 목록의 진행 중 항목은 남은 시간, 완료 항목은 경과 시간이다', (tester) async {
      final active = makeTimer(
        id: 'timer-1',
        status: TimerStatus.paused,
        allocatedDuration: 25 * 60,
        elapsedTime: 5 * 60,
      );
      final completed = makeTimer(
        id: 'timer-2',
        status: TimerStatus.completed,
        allocatedDuration: 25 * 60,
        elapsedTime: 10 * 60,
      );

      await _pumpTimerPage(
        tester,
        timer: active,
        history: [active, completed],
        controller: _FakeTimerController(),
      );

      expect(
        find.descendant(
          of: _historyItem('timer-1'),
          matching: find.text('00:20:00'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _historyItem('timer-2'),
          matching: find.text('00:10:00'),
        ),
        findsOneWidget,
      );
    });
    testWidgets('타이머 목록의 완료 항목은 allocated_duration을 넘은 저장 경과 시간을 그대로 보여 준다', (
      tester,
    ) async {
      final completed = makeTimer(
        id: 'timer-2',
        status: TimerStatus.completed,
        allocatedDuration: 1500,
        elapsedTime: 1633,
      );

      await _pumpTimerPage(
        tester,
        timer: null,
        history: [completed],
        controller: _FakeTimerController(),
      );

      expect(
        find.descendant(
          of: _historyItem('timer-2'),
          matching: find.text('00:27:13'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('타이머 목록의 일시정지 항목은 저장값이 allocated_duration을 넘어도 남은 시간 0이다', (
      tester,
    ) async {
      final paused = makeTimer(
        id: 'timer-1',
        status: TimerStatus.paused,
        allocatedDuration: 1500,
        elapsedTime: 1633,
      );

      await _pumpTimerPage(
        tester,
        timer: paused,
        history: [paused],
        controller: _FakeTimerController(),
      );

      expect(
        find.descendant(
          of: _historyItem('timer-1'),
          matching: find.text('00:00:00'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: _historyItem('timer-1'),
          matching: find.byTooltip('5분 연장'),
        ),
        findsOneWidget,
      );
    });
  });

  group('시간 종료', () {
    final expired = makeTimer(
      id: 'timer-1',
      status: TimerStatus.paused,
      allocatedDuration: 25 * 60,
      elapsedTime: 25 * 60,
    );

    void expectExtendOnly() {
      expect(find.text('시간 종료'), findsOneWidget);
      final extend = _dashboardFabByIcon(Icons.add);
      expect(extend, findsOneWidget);
      expect(
        find.descendant(of: extend, matching: find.byTooltip('5분 연장')),
        findsOneWidget,
      );
      expect(_dashboardFabByIcon(Icons.check), findsOneWidget);
      expect(_dashboardFabByIcon(Icons.pause), findsNothing);
      expect(_dashboardFabByIcon(Icons.play_arrow), findsNothing);
    }

    testWidgets('시간이 끝나 일시정지된 타이머는 완료와 5분 연장만 보여 주고 연장을 누르면 5분 늘린다', (
      tester,
    ) async {
      final controller = _FakeTimerController();

      await _pumpTimerPage(tester, timer: expired, controller: controller);

      expectExtendOnly();

      await tester.tap(_dashboardFabByIcon(Icons.add));
      await tester.pump();

      expect(controller.extendedBy, const Duration(minutes: 5));
      expect(controller.extendedTimerId, 'timer-1');
      expect(controller.resumed, isFalse);
    });

    testWidgets('실행 중인데 남은 시간이 0이면 완료와 5분 연장만 보여 준다', (tester) async {
      final timer = makeTimer(
        id: 'timer-1',
        status: TimerStatus.running,
        startedAt: DateTime.utc(2026, 11, 5, 23, 59),
        allocatedDuration: 60,
        elapsedTime: 0,
      );

      await _pumpTimerPage(
        tester,
        timer: timer,
        controller: _FakeTimerController(),
      );

      expectExtendOnly();
    });

    testWidgets('타이머 목록의 시간이 끝난 항목은 재개 대신 5분 연장을 보여 준다', (tester) async {
      final controller = _FakeTimerController();

      await _pumpTimerPage(tester, timer: expired, controller: controller);

      final item = _historyItem('timer-1');
      final extend = find.descendant(
        of: item,
        matching: find.widgetWithIcon(IconButton, Icons.add),
      );
      expect(extend, findsOneWidget);
      expect(
        find.descendant(of: item, matching: find.byTooltip('5분 연장')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: item, matching: find.byIcon(Icons.play_arrow)),
        findsNothing,
      );

      await tester.tap(extend);
      await tester.pump();

      expect(controller.extendedTimerId, 'timer-1');
      expect(controller.extendedBy, const Duration(minutes: 5));
    });

    testWidgets('연장 응답을 기다리는 사이 완료하면 늘린 뒤 정지를 보내고 정지 응답을 받아야 완료를 알린다', (
      tester,
    ) async {
      final clock = DateTime.utc(2026, 11, 9, 10, 30);
      final repository = FakeTimerRepository()
        ..listActive = () async => [expired];
      await tester.pumpWidget(
        pumpApp(
          const TimerPage(),
          overrides: [
            allTodosProvider.overrideWith((ref) async => const <TodoRead>[]),
            timerFriendActivityProvider.overrideWith(
              (ref) => const Stream<TimerWsTimerEvent>.empty(),
            ),
            timerRepositoryProvider.overrideWithValue(repository),
            timerWsClientProvider.overrideWithValue(null),
            currentUserProvider.overrideWithValue(null),
            serverClockProvider.overrideWithValue(
              ServerClock(deviceNow: () => clock),
            ),
            timerHistoryProvider.overrideWith((ref) async => <TimerRead>[]),
            timerTickerProvider.overrideWith((ref) {
              final active = ref.watch(activeTimerProvider).value;
              return Stream.value(
                active == null
                    ? Duration.zero
                    : displayRemaining(active, clock),
              );
            }),
          ],
        ),
      );
      await tester.pumpAndSettle();

      // 늘리기(PATCH)가 바로 끝나지 않는다
      final patched = Completer<void>();
      repository.gate = patched.future;
      await tester.tap(_dashboardFabByIcon(Icons.add));
      await tester.pump();

      final stopped = Completer<void>();
      repository.gate = stopped.future;
      await tester.tap(_dashboardFabByIcon(Icons.check));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, '완료'));
      await tester.pumpAndSettle();

      expect(repository.calls, ['list', 'update:timer-1']);
      expect(find.text(_completedNotice), findsNothing);

      patched.complete();
      await tester.pump();

      expect(repository.calls, ['list', 'update:timer-1', 'stop:timer-1']);
      expect(find.text(_completedNotice), findsNothing);

      stopped.complete();
      await tester.pump();
      await tester.pump();

      expect(find.text(_completedNotice), findsOneWidget);
      expect(repository.calls, ['list', 'update:timer-1', 'stop:timer-1']);
      expect(_dashboardFabByIcon(Icons.play_arrow), findsOneWidget);
    });
  });

  // ============================================================
  // TimerPage — 연결된 Todo의 상태 (일시정지 후 바로 바꾸기)
  // ============================================================
  group('연결된 Todo 상태', () {
    late _MockTodosClient todosApi;

    setUpAll(() => registerFallbackValue(TodoUpdate()));

    setUp(() {
      todosApi = _MockTodosClient();
      when(
        () => todosApi.updateTodoV1TodosTodoIdPatch(
          todoId: any(named: 'todoId'),
          body: any(named: 'body'),
          timezone: any(named: 'timezone'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((_) async => makeTodo().copyWith(status: TodoStatus.done));
    });

    TimerRead withTodo(TimerStatus status) => makeTimer(
      id: 'timer-1',
      status: status,
    ).copyWith(todoId: 'todo-1', todo: makeTodo());

    Future<_FakeTimerController> pump(
      WidgetTester tester,
      TimerRead timer,
    ) async {
      final controller = _FakeTimerController();
      await _pumpTimerPage(
        tester,
        timer: timer,
        controller: controller,
        overrides: [todosApiProvider.overrideWithValue(todosApi)],
      );
      return controller;
    }

    testWidgets('일시정지면 Todo 상태 선택기를 보여 주고 완료를 고르면 Todo만 바꾼다', (tester) async {
      final controller = await pump(tester, withTodo(TimerStatus.paused));

      await tester.tap(find.byType(TodoStatusSelectorView));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(PopupMenuItem<TodoStatus>),
          matching: find.text(TodoStatus.done.label),
        ),
      );
      await tester.pumpAndSettle();

      final body =
          verify(
                () => todosApi.updateTodoV1TodosTodoIdPatch(
                  todoId: 'todo-1',
                  body: captureAny(named: 'body'),
                  timezone: any(named: 'timezone'),
                  options: any(named: 'options'),
                ),
              ).captured.single
              as TodoUpdate;
      expect(body.status, TodoStatus.done);
      expect(controller.stopCalled, isFalse);
      expect(_popups, findsNothing);
    });

    testWidgets('예정됨을 고르면 타이머 이벤트 없이 바로 예정됨으로 보여 주고 Todo 목록을 다시 읽는다', (
      tester,
    ) async {
      final scheduled = makeTodo().copyWith(status: TodoStatus.scheduled);
      when(
        () => todosApi.updateTodoV1TodosTodoIdPatch(
          todoId: any(named: 'todoId'),
          body: any(named: 'body'),
          timezone: any(named: 'timezone'),
          options: any(named: 'options'),
        ),
      ).thenAnswer((_) async => scheduled);
      // 실시간 이벤트 없이 REST로 받은 활성 타이머만 가진다
      final repository = FakeTimerRepository()
        ..listActive = () async => [withTodo(TimerStatus.paused)];
      var todoListReads = 0;

      await tester.pumpWidget(
        pumpApp(
          const TimerPage(),
          overrides: [
            timerFriendActivityProvider.overrideWith(
              (ref) => const Stream<TimerWsTimerEvent>.empty(),
            ),
            timerRepositoryProvider.overrideWithValue(repository),
            timerWsClientProvider.overrideWithValue(null),
            currentUserProvider.overrideWithValue(null),
            timerHistoryProvider.overrideWith((ref) async => <TimerRead>[]),
            timerTickerProvider.overrideWith(
              (ref) => Stream.value(const Duration(minutes: 60)),
            ),
            timerControllerProvider.overrideWith(_FakeTimerController.new),
            todosApiProvider.overrideWithValue(todosApi),
            todosProvider.overrideWith((ref, groupId) async {
              todoListReads++;
              return <TodoRead>[];
            }),
          ],
        ),
      );
      await tester.pumpAndSettle();
      // 열려 있는 Todo 목록
      ProviderScope.containerOf(
        tester.element(find.byType(TimerPage)),
      ).listen(todosProvider(null), (_, _) {});
      await tester.pumpAndSettle();
      expect(todoListReads, 1);

      await tester.tap(find.byType(TodoStatusSelectorView));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(PopupMenuItem<TodoStatus>),
          matching: find.text(TodoStatus.scheduled.label),
        ),
      );
      await tester.pumpAndSettle();

      final icon = tester.widget<Icon>(
        find.descendant(
          of: find.byType(TodoStatusSelectorView),
          matching: find.byIcon(TodoStatus.scheduled.icon),
        ),
      );
      expect(
        icon.color,
        TodoStatus.scheduled.color(tester.element(find.byType(TimerPage))),
      );
      expect(todoListReads, 2);
      expect(repository.calls, ['list']);
    });

    testWidgets('실행 중이면 Todo 상태 아이콘만 보여 준다', (tester) async {
      await pump(tester, withTodo(TimerStatus.running));

      expect(find.byType(TodoStatusSelectorView), findsNothing);
      final icon = tester.widget<Icon>(
        find.descendant(
          of: find.byType(CurrentTaskDisplay),
          matching: find.byIcon(TodoStatus.unscheduled.icon),
        ),
      );
      expect(
        icon.color,
        TodoStatus.unscheduled.color(tester.element(find.byType(TimerPage))),
      );
    });

    testWidgets('연결된 Todo가 없으면 상태를 보여 주지 않는다', (tester) async {
      await pump(tester, makeTimer(id: 'timer-1', status: TimerStatus.paused));

      expect(find.byType(TodoStatusSelectorView), findsNothing);
      expect(
        find.descendant(
          of: find.byType(CurrentTaskDisplay),
          matching: find.byIcon(TodoStatus.unscheduled.icon),
        ),
        findsNothing,
      );
    });
  });

  // ============================================================
  // TimerPage — 새 타이머 시트의 집중 시간
  // ============================================================
  group('새 타이머 시트의 집중 시간', () {
    testWidgets('기본은 25분이고 그대로 시작하면 25분으로 시작한다', (tester) async {
      final controller = _FakeTimerController();

      await _pumpTimerPage(tester, timer: null, controller: controller);
      await tester.tap(_dashboardFabByIcon(Icons.play_arrow));
      await tester.pumpAndSettle();

      final chip = tester.widget<ChoiceChip>(StartSheet.presetChip(25));
      expect(chip.selected, isTrue);

      await tester.startFromSheet();

      expect(controller.startedAllocatedDurationSeconds, 25 * 60);
    });

    testWidgets('고른 집중 시간으로 시작한다', (tester) async {
      final controller = _FakeTimerController();

      await _pumpTimerPage(tester, timer: null, controller: controller);
      await tester.tap(_dashboardFabByIcon(Icons.play_arrow));
      await tester.pumpAndSettle();

      for (final minutes in [15, 25, 45, 60]) {
        expect(StartSheet.presetChip(minutes), findsOneWidget);
      }

      await tester.choosePreset(45);
      await tester.startFromSheet();

      expect(controller.startedAllocatedDurationSeconds, 45 * 60);
    });

    testWidgets('분을 입력하면 그 시간으로 시작하고 고른 칩은 풀린다', (tester) async {
      final controller = _FakeTimerController();

      await _pumpTimerPage(tester, timer: null, controller: controller);
      await tester.tap(_dashboardFabByIcon(Icons.play_arrow));
      await tester.pumpAndSettle();

      await tester.enterText(StartSheet.minutesField, '50');
      await tester.pump();

      final chips = tester.widgetList<ChoiceChip>(find.byType(ChoiceChip));
      expect(chips.where((chip) => chip.selected), isEmpty);

      await tester.startFromSheet();

      expect(controller.startedAllocatedDurationSeconds, 50 * 60);
    });

    for (final (text, seconds) in [('007', 7 * 60), ('600', 600 * 60)]) {
      testWidgets('분 "$text"도 그 값으로 시작한다', (tester) async {
        final controller = _FakeTimerController();

        await _pumpTimerPage(tester, timer: null, controller: controller);
        await tester.tap(_dashboardFabByIcon(Icons.play_arrow));
        await tester.pumpAndSettle();

        await tester.enterText(StartSheet.minutesField, text);
        await tester.pump();
        await tester.startFromSheet();

        expect(controller.startedAllocatedDurationSeconds, seconds);
      });
    }

    testWidgets('칩을 고르면 분 칸을 채우고, 그 뒤에 입력한 분으로 시작한다', (tester) async {
      final controller = _FakeTimerController();

      await _pumpTimerPage(tester, timer: null, controller: controller);
      await tester.tap(_dashboardFabByIcon(Icons.play_arrow));
      await tester.pumpAndSettle();

      await tester.choosePreset(45);
      expect(
        tester.widget<TextField>(StartSheet.minutesField).controller?.text,
        '45',
      );

      await tester.enterText(StartSheet.minutesField, '50');
      await tester.pump();
      await tester.startFromSheet();

      expect(controller.startedAllocatedDurationSeconds, 50 * 60);
    });

    testWidgets('분이 비었거나 1~600 밖이면 시작할 수 없다', (tester) async {
      final controller = _FakeTimerController();

      await _pumpTimerPage(tester, timer: null, controller: controller);
      await tester.tap(_dashboardFabByIcon(Icons.play_arrow));
      await tester.pumpAndSettle();

      for (final text in ['', '0', '601']) {
        await tester.enterText(StartSheet.minutesField, text);
        await tester.pump();

        expect(tester.canStartFromSheet(), isFalse, reason: text);
        expect(find.text('1~600분'), findsOneWidget, reason: text);
      }

      await tester.startFromSheet();

      expect(controller.startedAllocatedDurationSeconds, isNull);
      expect(StartSheet.sheet, findsOneWidget);
    });
  });

  group('새 타이머 시트의 할 일 연결', () {
    testWidgets('할 일을 골라 시작하면 그 할 일을 연결하고 할 일 제목으로 시작한다', (tester) async {
      final controller = _FakeTimerController();
      final todo = makeTodo().copyWith(title: '보고서 쓰기');

      await _pumpTimerPage(
        tester,
        timer: null,
        controller: controller,
        todos: [todo],
      );
      await tester.tap(_dashboardFabByIcon(Icons.play_arrow));
      await tester.pumpAndSettle();
      await tester.tap(StartSheet.todoField);
      await tester.pumpAndSettle();
      await tester.tapPickerItem('보고서 쓰기');
      await tester.startFromSheet();

      expect(controller.startedTodoId, todo.id);
      expect(controller.startedTitle, '보고서 쓰기');
      expect(controller.startedAllocatedDurationSeconds, 25 * 60);
      expect(find.text('타이머를 시작했습니다'), findsOneWidget);
    });

    testWidgets('할 일을 고르지 않으면 연결 없이 시작한다', (tester) async {
      final controller = _FakeTimerController();

      await _pumpTimerPage(
        tester,
        timer: null,
        controller: controller,
        todos: [makeTodo().copyWith(title: '보고서 쓰기')],
      );
      await tester.tap(_dashboardFabByIcon(Icons.play_arrow));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: StartSheet.todoField,
          matching: find.text('연결 안 함'),
        ),
        findsOneWidget,
      );
      await tester.enterText(StartSheet.titleField, '집중');
      await tester.startFromSheet();

      expect(controller.started, isTrue);
      expect(controller.startedTodoId, isNull);
      expect(controller.startedTitle, '집중');
    });

    group('여러 할 일', () {
      final report = makeTodo(id: 'todo-1').copyWith(title: '보고서 쓰기');
      final meeting = makeTodo(id: 'todo-2').copyWith(title: '회의 준비');
      final review = makeTodo(id: 'todo-3').copyWith(title: '코드 리뷰');

      /// 새 타이머 시트에서 [labels] 할 일을 체크해 고르고 [minutes]분 칩을 골라 시작한다
      Future<void> startWith(
        WidgetTester tester,
        List<String> labels, {
        int minutes = 45,
      }) async {
        await tester.tap(_dashboardFabByIcon(Icons.play_arrow));
        await tester.pumpAndSettle();
        await tester.tap(StartSheet.todoField);
        await tester.pumpAndSettle();
        for (final label in labels) {
          await tester.tap(StartSheet.checkbox(label));
          await tester.pump();
        }
        await tester.tap(StartSheet.confirmPicks);
        await tester.pumpAndSettle();
        await tester.tap(StartSheet.presetChip(minutes));
        await tester.pump();
        await tester.startFromSheet();
      }

      testWidgets('둘 이상 고르면 할 일마다 같은 시간으로 한꺼번에 시작하고 알린다', (tester) async {
        final controller = _FakeTimerController();
        await _pumpTimerPage(
          tester,
          timer: null,
          controller: controller,
          todos: [report, meeting, review],
        );

        await startWith(tester, ['회의 준비', '보고서 쓰기']);

        expect(controller.started, isFalse);
        expect(controller.startedTodos, [meeting, report]);
        expect(controller.startedDuration, const Duration(minutes: 45));
        expect(find.text('타이머를 시작했습니다'), findsOneWidget);
      });

      testWidgets('일부가 실패하면 시작하지 못한 할 일을 알린다', (tester) async {
        final controller = _FakeTimerController()
          ..failedTodoIds = {'todo-2', 'todo-3'};
        await _pumpTimerPage(
          tester,
          timer: null,
          controller: controller,
          todos: [report, meeting, review],
        );

        await startWith(tester, ['보고서 쓰기', '회의 준비', '코드 리뷰']);

        expect(controller.startedTodos, [report, meeting, review]);
        expect(find.text('타이머 시작 실패: 회의 준비, 코드 리뷰'), findsOneWidget);
        expect(find.text('타이머를 시작했습니다'), findsNothing);
      });
    });
  });

  group('새 타이머 시트의 할 일 연결 경계', () {
    final report = makeTodo().copyWith(title: '보고서 쓰기');
    final todoField = StartSheet.todoField;

    Future<void> openStart(WidgetTester tester) async {
      await tester.tap(_dashboardFabByIcon(Icons.play_arrow));
      await tester.pumpAndSettle();
    }

    Future<void> chooseReport(WidgetTester tester) async {
      await tester.ensureVisible(todoField);
      await tester.pumpAndSettle();
      await tester.tap(todoField);
      await tester.pumpAndSettle();
      await tester.tapPickerItem('보고서 쓰기');
    }

    Future<void> confirm(WidgetTester tester) async {
      final start = StartSheet.startButton;
      await tester.ensureVisible(start);
      await tester.pumpAndSettle();
      await tester.tap(start);
      await tester.pumpAndSettle();
    }

    testWidgets('할 일을 고른 채 분을 잘못 넣으면 시작할 수 없고, 고치면 그 할 일로 시작한다', (
      tester,
    ) async {
      final controller = _FakeTimerController();
      await _pumpTimerPage(
        tester,
        timer: null,
        controller: controller,
        todos: [report],
      );
      await openStart(tester);
      await chooseReport(tester);

      await tester.enterText(StartSheet.minutesField, '0');
      await tester.pump();
      expect(tester.canStartFromSheet(), isFalse);

      await tester.enterText(StartSheet.minutesField, '30');
      await tester.pump();
      await confirm(tester);

      expect(controller.startedTodoId, report.id);
      expect(controller.startedTitle, '보고서 쓰기');
      expect(controller.startedAllocatedDurationSeconds, 30 * 60);
    });

    testWidgets('할 일을 고르고 취소한 뒤 다시 열면 연결과 작업명이 비어 있다', (tester) async {
      final controller = _FakeTimerController();
      await _pumpTimerPage(
        tester,
        timer: null,
        controller: controller,
        todos: [report],
      );
      await openStart(tester);
      await chooseReport(tester);
      await tester.cancelStartSheet();

      await openStart(tester);

      expect(
        find.descendant(of: todoField, matching: find.text('연결 안 함')),
        findsOneWidget,
      );
      expect(
        tester.widget<TextField>(StartSheet.titleField).controller?.text,
        isEmpty,
      );
      expect(controller.started, isFalse);
    });

    testWidgets('할 일을 연결해 시작하다 실패하면 실패를 알린다', (tester) async {
      final controller = _FailingStartController();
      await _pumpTimerPage(
        tester,
        timer: null,
        controller: controller,
        todos: [report],
      );
      await openStart(tester);
      await chooseReport(tester);
      await confirm(tester);

      expect(controller.startedTodoId, report.id);
      expect(find.textContaining('타이머 시작 실패: '), findsOneWidget);
      expect(find.text('타이머를 시작했습니다'), findsNothing);
    });

    for (final (from, to) in const [
      (Size(360, 800), Size(1280, 800)),
      (Size(1280, 800), Size(360, 800)),
    ]) {
      final label =
          '${from.width.toInt()}에서 ${to.width.toInt()}로 창 폭이 바뀌어도 다이얼로그에서 고른 할 일로 시작한다';

      testWidgets(label, (tester) async {
        tester.view.physicalSize = from;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final controller = _FakeTimerController();
        await _pumpTimerPage(
          tester,
          timer: null,
          controller: controller,
          todos: [report],
        );
        await openStart(tester);
        await chooseReport(tester);

        tester.view.physicalSize = to;
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(
          find.descendant(of: todoField, matching: find.text('보고서 쓰기')),
          findsOneWidget,
        );
        await confirm(tester);

        expect(controller.startedTodoId, report.id);
        expect(controller.startedTitle, '보고서 쓰기');
        expect(find.text('타이머를 시작했습니다'), findsOneWidget);
      });
    }

    for (final size in const [
      Size(360, 800),
      Size(360, 560),
      Size(844, 390),
      Size(800, 1280),
      Size(1280, 800),
    ]) {
      testWidgets(
        '${size.width.toInt()}x${size.height.toInt()} 화면에서 할 일을 골라 시작해도 넘치지 않는다',
        (tester) async {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.reset);
          final controller = _FakeTimerController();
          await _pumpTimerPage(
            tester,
            timer: null,
            controller: controller,
            todos: [
              report,
              for (var i = 0; i < 20; i++)
                makeTodo(id: 'todo-$i-more').copyWith(title: '할 일 $i'),
            ],
          );
          await openStart(tester);
          expect(tester.takeException(), isNull);

          await chooseReport(tester);
          expect(tester.takeException(), isNull);
          await confirm(tester);

          expect(tester.takeException(), isNull);
          expect(controller.startedTodoId, report.id);
          expect(controller.startedTitle, '보고서 쓰기');
        },
      );
    }
  });

  group('다이얼', () {
    Future<void> dragDialTo9(WidgetTester tester) async {
      final dial = find.byType(TimerDial);
      final center = tester.getCenter(dial);
      final size = tester.getSize(dial);
      final radius =
          (size.width < size.height ? size.width : size.height) * 0.4;
      await tester.dragFrom(
        center + Offset(0, -radius),
        Offset(-radius, radius),
      );
      await tester.pump();
    }

    /// 대기 다이얼의 [seconds]초 자리 (60분 다이얼)
    Offset dialAt(WidgetTester tester, int seconds) {
      final dial = find.byType(TimerDial);
      final size = tester.getSize(dial);
      final radius =
          (size.width < size.height ? size.width : size.height) * 0.4;
      final angle = seconds / 3600 * 2 * math.pi;
      return tester.getCenter(dial) +
          Offset(math.sin(angle), -math.cos(angle)) * radius;
    }

    testWidgets('다이얼을 끄는 동안 시계는 놓으면 고를 30초 단위 값만 보이고 놓은 값 그대로 시작한다', (
      tester,
    ) async {
      final controller = _FakeTimerController();
      await _pumpTimerPage(tester, timer: null, controller: controller);

      final gesture = await tester.startGesture(dialAt(tester, 600));
      await gesture.moveTo(dialAt(tester, 760));
      await tester.pump();
      expect(_clockText(tester), '00:12:30');

      await gesture.up();
      await tester.pumpAndSettle();
      expect(_clockText(tester), '00:12:30');

      await tester.tap(_dashboardFabByIcon(Icons.play_arrow));
      await tester.pumpAndSettle();
      expect(StartSheet.exactField, findsOneWidget);
      expect(find.text('00:12:30'), findsWidgets);
      await tester.startFromSheet();

      expect(controller.startedAllocatedDurationSeconds, 750);
    });

    group('시간 정하기', () {
      Future<void> openPicker(WidgetTester tester) async {
        await tester.tap(find.byTooltip('시간 정하기'));
        await tester.pumpAndSettle();
      }

      Future<void> pick(WidgetTester tester, Duration duration) async {
        tester
            .widget<CupertinoTimerPicker>(find.byType(CupertinoTimerPicker))
            .onTimerDurationChanged(duration);
        await tester.pump();
      }

      Finder confirm() => find.widgetWithText(FilledButton, '확인');

      testWidgets('대기 상태의 시계를 누르면 지금 고른 시간으로 시·분·초 바퀴를 연다', (tester) async {
        await _pumpTimerPage(
          tester,
          timer: null,
          controller: _FakeTimerController(),
        );

        await openPicker(tester);

        final picker = tester.widget<CupertinoTimerPicker>(
          find.byType(CupertinoTimerPicker),
        );
        expect(picker.mode, CupertinoTimerPickerMode.hms);
        expect(picker.initialTimerDuration, const Duration(minutes: 25));
        expect(find.text('시간 정하기'), findsOneWidget);
        expect(find.widgetWithText(OutlinedButton, '취소'), findsOneWidget);
      });

      testWidgets('마우스로 분 바퀴를 끌어 올리면 분이 늘어난다', (tester) async {
        await _pumpTimerPage(
          tester,
          timer: null,
          controller: _FakeTimerController(),
        );

        await openPicker(tester);
        await tester.dragFrom(
          tester.getCenter(find.byType(CupertinoTimerPicker)),
          const Offset(0, -150),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pumpAndSettle();
        await tester.tap(confirm());
        await tester.pumpAndSettle();

        final clock = _clockText(tester)!;
        expect(clock, isNot('00:25:00'));
        expect(clock.startsWith('00:'), isTrue);
        expect(int.parse(clock.split(':')[1]), greaterThan(25));
      });

      testWidgets('12분 34초를 확인하면 시계가 00:12:34이고 754초로 시작한다', (tester) async {
        final controller = _FakeTimerController();
        await _pumpTimerPage(tester, timer: null, controller: controller);

        await openPicker(tester);
        await pick(tester, const Duration(minutes: 12, seconds: 34));
        await tester.tap(confirm());
        await tester.pumpAndSettle();
        expect(_clockText(tester), '00:12:34');

        await tester.tap(_dashboardFabByIcon(Icons.play_arrow));
        await tester.pumpAndSettle();
        expect(StartSheet.exactShows('00:12:34'), findsOneWidget);
        // 집중 시간 칩은 그대로 쓸 수 있다
        expect(StartSheet.presetChip(25), findsOneWidget);
        await tester.startFromSheet();

        expect(controller.startedAllocatedDurationSeconds, 754);
      });

      testWidgets('새 타이머 시트에서 칩을 누르면 분 단위로 돌아간다', (tester) async {
        final controller = _FakeTimerController();
        await _pumpTimerPage(tester, timer: null, controller: controller);
        await openPicker(tester);
        await pick(tester, const Duration(minutes: 12, seconds: 34));
        await tester.tap(confirm());
        await tester.pumpAndSettle();
        await tester.tap(_dashboardFabByIcon(Icons.play_arrow));
        await tester.pumpAndSettle();

        await tester.choosePreset(15);
        expect(StartSheet.exactField, findsNothing);
        await tester.startFromSheet();

        expect(controller.startedAllocatedDurationSeconds, 15 * 60);
      });

      testWidgets('새 타이머 시트의 변경으로 시간 정하기를 다시 열어 바꾼다', (tester) async {
        final controller = _FakeTimerController();
        await _pumpTimerPage(tester, timer: null, controller: controller);
        await openPicker(tester);
        await pick(tester, const Duration(minutes: 12, seconds: 34));
        await tester.tap(confirm());
        await tester.pumpAndSettle();
        await tester.tap(_dashboardFabByIcon(Icons.play_arrow));
        await tester.pumpAndSettle();

        await tester.tap(StartSheet.exactField);
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<CupertinoTimerPicker>(find.byType(CupertinoTimerPicker))
              .initialTimerDuration,
          const Duration(minutes: 12, seconds: 34),
        );
        await pick(tester, const Duration(minutes: 1, seconds: 5));
        await tester.tap(confirm());
        await tester.pumpAndSettle();
        await tester.startFromSheet();

        expect(controller.startedAllocatedDurationSeconds, 65);
      });

      testWidgets('취소하면 고른 시간을 그대로 둔다', (tester) async {
        await _pumpTimerPage(
          tester,
          timer: null,
          controller: _FakeTimerController(),
        );

        await openPicker(tester);
        await pick(tester, const Duration(minutes: 12, seconds: 34));
        await tester.tap(find.widgetWithText(OutlinedButton, '취소'));
        await tester.pumpAndSettle();

        expect(find.byType(CupertinoTimerPicker), findsNothing);
        expect(_clockText(tester), '00:25:00');
      });

      testWidgets('600분보다 길게 고르면 600분으로 자른다', (tester) async {
        await _pumpTimerPage(
          tester,
          timer: null,
          controller: _FakeTimerController(),
        );

        await openPicker(tester);
        await pick(tester, const Duration(hours: 11, seconds: 5));
        await tester.tap(confirm());
        await tester.pumpAndSettle();

        expect(_clockText(tester), '10:00:00');
      });

      testWidgets('0초는 확인할 수 없다', (tester) async {
        await _pumpTimerPage(
          tester,
          timer: null,
          controller: _FakeTimerController(),
        );

        await openPicker(tester);
        await pick(tester, Duration.zero);

        expect(tester.widget<FilledButton>(confirm()).onPressed, isNull);
        await pick(tester, const Duration(seconds: 1));
        expect(tester.widget<FilledButton>(confirm()).onPressed, isNotNull);
      });

      for (final size in const [Size(360, 560), Size(844, 390)]) {
        testWidgets(
          '${size.width.toInt()}x${size.height.toInt()} 화면에서 시계와 시간 정하기가 넘치지 않는다',
          (tester) async {
            tester.view.physicalSize = size;
            tester.view.devicePixelRatio = 1;
            addTearDown(tester.view.reset);
            await _pumpTimerPage(
              tester,
              timer: null,
              controller: _FakeTimerController(),
            );
            expect(tester.takeException(), isNull);

            await openPicker(tester);

            expect(tester.takeException(), isNull);
            final button = tester.getRect(confirm());
            expect(button.bottom, lessThanOrEqualTo(size.height));
          },
        );
      }
    });

    testWidgets('대기 상태의 다이얼은 고르는 시간의 이름을 스크린 리더에 알리고 30초씩 바꾼다', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpTimerPage(
        tester,
        timer: null,
        controller: _FakeTimerController(),
      );

      expect(
        tester.getSemantics(find.bySemanticsLabel('집중 시간')),
        isSemantics(isSlider: true, value: '25분'),
      );
      tester.semantics.increase(find.semantics.byLabel('집중 시간'));
      await tester.pump();
      expect(_clockText(tester), '00:25:30');

      await tester.tap(_mode('휴식'));
      await tester.pumpAndSettle();

      expect(find.bySemanticsLabel('집중 시간'), findsNothing);
      expect(
        tester.getSemantics(find.bySemanticsLabel('휴식 시간')),
        isSemantics(isSlider: true, value: '5분'),
      );
      handle.dispose();
    });

    testWidgets('활성 타이머가 없으면 다이얼을 끌어 고른 시간으로 새 타이머 시트를 연다', (tester) async {
      final controller = _FakeTimerController();

      await _pumpTimerPage(tester, timer: null, controller: controller);
      expect(find.byType(TimerDial), findsOneWidget);
      expect(_clockText(tester), '00:25:00');

      await dragDialTo9(tester);
      expect(_clockText(tester), '00:45:00');

      await tester.tap(_dashboardFabByIcon(Icons.play_arrow));
      await tester.pumpAndSettle();

      expect(
        tester.widget<TextField>(StartSheet.minutesField).controller?.text,
        '45',
      );
      final chip = tester.widget<ChoiceChip>(StartSheet.presetChip(45));
      expect(chip.selected, isTrue);
    });

    testWidgets('실행 중인 타이머의 다이얼은 끌어도 남은 시간이 그대로다', (tester) async {
      final timer = makeTimer(
        id: 'timer-1',
        status: TimerStatus.running,
        allocatedDuration: 25 * 60,
        elapsedTime: 5 * 60,
      );

      await _pumpTimerPage(
        tester,
        timer: timer,
        controller: _FakeTimerController(),
      );
      expect(_clockText(tester), '00:20:00');

      await dragDialTo9(tester);

      expect(_clockText(tester), '00:20:00');
    });

    testWidgets('60분을 넘는 타이머의 판은 할당 시간 기준이다', (tester) async {
      final timer = makeTimer(
        id: 'timer-1',
        status: TimerStatus.running,
        allocatedDuration: 90 * 60,
        elapsedTime: 40 * 60,
      );

      await _pumpTimerPage(
        tester,
        timer: timer,
        controller: _FakeTimerController(),
      );

      final dial = tester.widget<TimerDial>(find.byType(TimerDial));
      expect(dial.face, const Duration(minutes: 120));
      expect(dial.remaining, const Duration(minutes: 50));
    });

    testWidgets('시간이 끝나면 다이얼은 에러 색이다', (tester) async {
      final timeUp = makeTimer(
        id: 'timer-1',
        status: TimerStatus.running,
        allocatedDuration: 600,
        elapsedTime: 600,
      );
      await _pumpTimerPage(
        tester,
        timer: timeUp,
        controller: _FakeTimerController(),
      );

      final cs = Theme.of(tester.element(find.byType(TimerDial))).colorScheme;
      expect(tester.widget<TimerDial>(find.byType(TimerDial)).color, cs.error);
    });

    testWidgets('일시정지면 다이얼은 반투명 primary다', (tester) async {
      final paused = makeTimer(
        id: 'timer-1',
        status: TimerStatus.paused,
        allocatedDuration: 600,
        elapsedTime: 100,
      );
      await _pumpTimerPage(
        tester,
        timer: paused,
        controller: _FakeTimerController(),
      );

      final cs = Theme.of(tester.element(find.byType(TimerDial))).colorScheme;
      final color = tester.widget<TimerDial>(find.byType(TimerDial)).color;
      expect(color.a, closeTo(0.5, 0.01));
      expect(color.withValues(alpha: 1), cs.primary.withValues(alpha: 1));
    });

    testWidgets('새 타이머 시트를 취소해도 고른 시간이 남는다', (tester) async {
      await _pumpTimerPage(
        tester,
        timer: null,
        controller: _FakeTimerController(),
      );
      await dragDialTo9(tester);
      await tester.tap(_dashboardFabByIcon(Icons.play_arrow));
      await tester.pumpAndSettle();
      await tester.cancelStartSheet();

      expect(_clockText(tester), '00:45:00');
    });
  });

  group('휴식', () {
    late DateTime breakNow;

    setUp(() => breakNow = DateTime(2026, 11, 9, 10));

    final paused = makeTimer(
      id: 'timer-1',
      status: TimerStatus.paused,
      allocatedDuration: 25 * 60,
      elapsedTime: 5 * 60,
    );

    Future<_FakeTimerController> pump(
      WidgetTester tester, {
      TimerRead? timer,
      _FakeTimerController? controller,
    }) async {
      final timerController = controller ?? _FakeTimerController();
      await _pumpTimerPage(
        tester,
        timer: timer,
        controller: timerController,
        overrides: [
          serverClockProvider.overrideWithValue(
            ServerClock(deviceNow: () => breakNow),
          ),
        ],
      );
      return timerController;
    }

    Finder inDashboard(Finder finder) =>
        find.descendant(of: find.byType(TimerDashboard), matching: finder);

    Color? clockColor(WidgetTester tester) => tester
        .widget<Text>(
          find.descendant(
            of: find.byType(DigitalClock),
            matching: find.byType(Text),
          ),
        )
        .style
        ?.color;

    Future<void> chooseBreak(WidgetTester tester) async {
      await tester.tap(_mode('휴식'));
      await tester.pumpAndSettle();
    }

    Future<void> dragDialTo9(WidgetTester tester) async {
      final dial = find.byType(TimerDial);
      final center = tester.getCenter(dial);
      final size = tester.getSize(dial);
      final radius =
          (size.width < size.height ? size.width : size.height) * 0.4;
      await tester.dragFrom(
        center + Offset(0, -radius),
        Offset(-radius, radius),
      );
      await tester.pump();
    }

    testWidgets('대기 상태에서 휴식을 고르면 5분과 휴식 시작 버튼을 보여 준다', (tester) async {
      await pump(tester);

      expect(_modeSwitch(), findsOneWidget);
      expect(_clockText(tester), '00:25:00');

      await chooseBreak(tester);

      expect(_clockText(tester), '00:05:00');
      final start = _dashboardFabByIcon(Icons.coffee);
      expect(start, findsOneWidget);
      expect(
        find.descendant(of: start, matching: find.byTooltip('휴식 시작')),
        findsOneWidget,
      );
      expect(_dashboardFabByIcon(Icons.play_arrow), findsNothing);
      final cs = Theme.of(tester.element(find.byType(TimerDial))).colorScheme;
      expect(
        tester.widget<TimerDial>(find.byType(TimerDial)).color,
        cs.tertiary,
      );
    });

    testWidgets('시간 정하기로 고른 45초 휴식은 00:00:45부터 센다', (tester) async {
      await pump(tester);
      await chooseBreak(tester);

      await tester.tap(find.byTooltip('시간 정하기'));
      await tester.pumpAndSettle();
      expect(
        tester
            .widget<CupertinoTimerPicker>(find.byType(CupertinoTimerPicker))
            .initialTimerDuration,
        const Duration(minutes: 5),
      );
      tester
          .widget<CupertinoTimerPicker>(find.byType(CupertinoTimerPicker))
          .onTimerDurationChanged(const Duration(seconds: 45));
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, '확인'));
      await tester.pumpAndSettle();
      expect(_clockText(tester), '00:00:45');

      await tester.tap(_dashboardFabByIcon(Icons.coffee));
      await tester.pumpAndSettle();

      expect(inDashboard(find.text('휴식')), findsOneWidget);
      expect(_clockText(tester), '00:00:45');
      expect(
        tester.widget<TimerDial>(find.byType(TimerDial)).remaining,
        const Duration(seconds: 45),
      );
    });

    testWidgets('휴식에서 다이얼을 끌면 휴식 시간만 바뀐다', (tester) async {
      await pump(tester);
      await chooseBreak(tester);

      await dragDialTo9(tester);
      expect(_clockText(tester), '00:45:00');

      await tester.tap(_mode(Terms.focus));
      await tester.pumpAndSettle();
      expect(_clockText(tester), '00:25:00');

      await chooseBreak(tester);
      expect(_clockText(tester), '00:45:00');
    });

    testWidgets('휴식 시작은 서버에 보내지 않고 바로 휴식을 센다', (tester) async {
      final controller = await pump(tester);
      await chooseBreak(tester);
      final idleClock = clockColor(tester);

      await tester.tap(_dashboardFabByIcon(Icons.coffee));
      await tester.pumpAndSettle();

      expect(_popups, findsNothing);
      expect(controller.started, isFalse);
      expect(inDashboard(find.text('휴식')), findsOneWidget);
      expect(_modeSwitch(), findsNothing);
      expect(_clockText(tester), '00:05:00');
      final stop = _dashboardFabByIcon(Icons.stop);
      expect(stop, findsOneWidget);
      expect(
        find.descendant(of: stop, matching: find.byTooltip('휴식 끝내기')),
        findsOneWidget,
      );
      expect(inDashboard(find.text('휴식 종료')), findsNothing);

      breakNow = breakNow.add(const Duration(seconds: 30));
      await tester.pump(const Duration(seconds: 1));

      expect(_clockText(tester), '00:04:30');
      // 대기 시계처럼 흐리게 두지 않는다
      expect(clockColor(tester), isNot(idleClock));
    });

    testWidgets('휴식 시간이 끝나면 휴식 종료와 확인을 보여 주고 확인하면 대기 상태로 돌아간다', (tester) async {
      await pump(tester);
      await chooseBreak(tester);
      await tester.tap(_dashboardFabByIcon(Icons.coffee));
      await tester.pumpAndSettle();

      breakNow = breakNow.add(const Duration(minutes: 5));
      await tester.pump(const Duration(seconds: 1));

      expect(_clockText(tester), '00:00:00');
      expect(inDashboard(find.text('휴식 종료')), findsOneWidget);
      expect(_dashboardFabByIcon(Icons.stop), findsNothing);
      final confirm = _dashboardFabByIcon(Icons.check);
      expect(confirm, findsOneWidget);
      expect(
        find.descendant(of: confirm, matching: find.byTooltip('확인')),
        findsOneWidget,
      );

      await tester.tap(confirm);
      await tester.pumpAndSettle();

      expect(inDashboard(find.text('휴식 종료')), findsNothing);
      expect(_modeSwitch(), findsOneWidget);
      expect(_dashboardFabByIcon(Icons.coffee), findsOneWidget);
      expect(_clockText(tester), '00:05:00');
    });

    testWidgets('일시정지한 타이머에서 휴식을 시작하고 끝내면 그 타이머로 돌아간다', (tester) async {
      final controller = await pump(tester, timer: paused);

      final rest = _dashboardFabByIcon(Icons.coffee);
      expect(rest, findsOneWidget);
      expect(
        find.descendant(of: rest, matching: find.byTooltip('휴식')),
        findsOneWidget,
      );

      await tester.tap(rest);
      await tester.pumpAndSettle();

      expect(inDashboard(find.text('휴식')), findsOneWidget);
      expect(inDashboard(find.text('일시정지')), findsNothing);
      expect(_clockText(tester), '00:05:00');
      expect(_dashboardFabByIcon(Icons.play_arrow), findsNothing);

      await tester.tap(_dashboardFabByIcon(Icons.stop));
      await tester.pumpAndSettle();

      expect(inDashboard(find.text('휴식')), findsNothing);
      expect(inDashboard(find.text('일시정지')), findsOneWidget);
      expect(_clockText(tester), '00:20:00');
      expect(_dashboardFabByIcon(Icons.play_arrow), findsOneWidget);
      expect(_dashboardFabByIcon(Icons.coffee), findsOneWidget);
      expect(controller.resumed, isFalse);
    });

    for (final (name, timer, control, rest) in [
      (
        '실행 중인',
        makeTimer(id: 'timer-1', status: TimerStatus.running),
        Icons.pause,
        findsNothing,
      ),
      (
        '시간이 끝난',
        makeTimer(
          id: 'timer-1',
          status: TimerStatus.paused,
          allocatedDuration: 25 * 60,
          elapsedTime: 25 * 60,
        ),
        Icons.add,
        findsOneWidget,
      ),
    ]) {
      testWidgets('일시정지 타이머가 $name 타이머가 되면 그 버튼을 보이고 작업·휴식 선택은 없다', (
        tester,
      ) async {
        final controller = await pump(tester, timer: paused);
        expect(_dashboardFabByIcon(Icons.coffee), findsOneWidget);

        await pump(tester, timer: timer, controller: controller);

        expect(_dashboardFabByIcon(control), findsOneWidget);
        expect(_dashboardFabByIcon(Icons.coffee), rest);
        expect(_modeSwitch(), findsNothing);
      });
    }

    group('시간이 끝난 타이머에서', () {
      final expired = makeTimer(
        id: 'timer-1',
        status: TimerStatus.paused,
        allocatedDuration: 25 * 60,
        elapsedTime: 25 * 60,
      ).copyWith(title: '보고서');

      testWidgets('완료·5분 연장 옆에 휴식 버튼을 두고 누르면 타이머를 그대로 둔 채 휴식을 센다', (
        tester,
      ) async {
        final controller = await pump(tester, timer: expired);

        final rest = _dashboardFabByIcon(Icons.coffee);
        expect(
          find.descendant(of: rest, matching: find.byTooltip('휴식')),
          findsOneWidget,
        );
        await tester.tap(rest);
        await tester.pumpAndSettle();

        expect(inDashboard(find.text('휴식')), findsOneWidget);
        expect(inDashboard(find.text('시간 종료')), findsNothing);
        expect(_clockText(tester), '00:05:00');
        expect(_dashboardFabByIcon(Icons.add), findsNothing);
        expect(controller.extendedBy, isNull);
        expect(controller.stopCalled, isFalse);
        expect(controller.resumed, isFalse);
      });

      testWidgets('휴식을 끝내면 시간이 끝난 타이머를 완료·5분 연장과 함께 다시 보여 준다', (tester) async {
        final controller = await pump(tester, timer: expired);
        await tester.tap(_dashboardFabByIcon(Icons.coffee));
        await tester.pumpAndSettle();

        await tester.tap(_dashboardFabByIcon(Icons.stop));
        await tester.pumpAndSettle();

        expect(inDashboard(find.text('보고서')), findsOneWidget);
        expect(inDashboard(find.text('시간 종료')), findsOneWidget);
        expect(_clockText(tester), '00:00:00');
        expect(_dashboardFabByIcon(Icons.check), findsOneWidget);
        expect(_dashboardFabByIcon(Icons.add), findsOneWidget);
        expect(_dashboardFabByIcon(Icons.coffee), findsOneWidget);
        expect(controller.stopCalled, isFalse);
      });

      testWidgets('시간이 남은 채 실행 중인 다른 타이머가 있으면 휴식 버튼이 없다', (tester) async {
        final running = makeTimer(
          id: 'timer-2',
          status: TimerStatus.running,
          startedAt: DateTime.now().toUtc(),
          allocatedDuration: 25 * 60,
        );
        await _pumpTimerPage(
          tester,
          timer: expired,
          controller: _FakeTimerController(),
          active: [expired, running],
        );

        expect(inDashboard(find.text('시간 종료')), findsOneWidget);
        expect(_dashboardFabByIcon(Icons.add), findsOneWidget);
        expect(_dashboardFabByIcon(Icons.coffee), findsNothing);
      });

      testWidgets('휴식이 0이 되어 확인하면 시간이 끝난 타이머로 돌아간다', (tester) async {
        final controller = await pump(tester, timer: expired);
        await tester.tap(_dashboardFabByIcon(Icons.coffee));
        await tester.pumpAndSettle();

        breakNow = breakNow.add(const Duration(minutes: 5));
        await tester.pump(const Duration(seconds: 1));
        expect(inDashboard(find.text('휴식 종료')), findsOneWidget);

        await tester.tap(_dashboardFabByIcon(Icons.check));
        await tester.pumpAndSettle();

        expect(inDashboard(find.text('휴식 종료')), findsNothing);
        expect(inDashboard(find.text('시간 종료')), findsOneWidget);
        expect(_dashboardFabByIcon(Icons.add), findsOneWidget);
        expect(_dashboardFabByIcon(Icons.check), findsOneWidget);
        // 휴식의 확인은 타이머 완료가 아니다
        expect(controller.stopCalled, isFalse);
      });
    });

    testWidgets('휴식 중에 타이머가 실행되면 휴식이 끝나고 그 타이머를 보여 준다', (tester) async {
      final controller = await pump(tester, timer: paused);
      await tester.tap(_dashboardFabByIcon(Icons.coffee));
      await tester.pumpAndSettle();
      expect(_dashboardFabByIcon(Icons.stop), findsOneWidget);

      // 같은 override로 다시 그리면 활성 타이머 값만 바뀐다 (다른 기기에서 재개)
      await pump(
        tester,
        timer: paused.copyWith(status: TimerStatus.running),
        controller: controller,
      );

      expect(inDashboard(find.text('휴식')), findsNothing);
      expect(_dashboardFabByIcon(Icons.stop), findsNothing);
      expect(_dashboardFabByIcon(Icons.pause), findsOneWidget);
    });

    testWidgets('고른 타이머가 일시정지여도 다른 타이머가 실행 중이면 휴식 버튼이 없고, 그 타이머가 멈추면 다시 보인다', (
      tester,
    ) async {
      final clock = DateTime.utc(2026, 11, 9, 10, 10);
      // 10:00에 시작해 실행 중인 A와 10:05에 시작해 일시정지한 B
      final runningA = makeTimer(
        id: 'a',
        status: TimerStatus.running,
        startedAt: DateTime.utc(2026, 11, 9, 10),
        createdAt: DateTime.utc(2026, 11, 9, 9, 30),
        allocatedDuration: 25 * 60,
      );
      final pausedB = makeTimer(
        id: 'b',
        status: TimerStatus.paused,
        startedAt: DateTime.utc(2026, 11, 9, 10, 5),
        createdAt: DateTime.utc(2026, 11, 9, 9),
        allocatedDuration: 25 * 60,
        elapsedTime: 60,
      ).copyWith(title: 'B 작업');
      final repository = FakeTimerRepository()
        ..listActive = () async => [runningA, pausedB];
      await tester.pumpWidget(
        pumpApp(
          const TimerPage(),
          overrides: [
            allTodosProvider.overrideWith((ref) async => const <TodoRead>[]),
            timerFriendActivityProvider.overrideWith(
              (ref) => const Stream<TimerWsTimerEvent>.empty(),
            ),
            timerRepositoryProvider.overrideWithValue(repository),
            timerWsClientProvider.overrideWithValue(null),
            currentUserProvider.overrideWithValue(null),
            serverClockProvider.overrideWithValue(
              ServerClock(deviceNow: () => clock),
            ),
            timerHistoryProvider.overrideWith(
              (ref) async => [pausedB, runningA],
            ),
            timerTickerProvider.overrideWith((ref) {
              final active = ref.watch(activeTimerProvider).value;
              return Stream.value(
                active == null
                    ? Duration.zero
                    : displayRemaining(active, clock),
              );
            }),
          ],
        ),
      );
      await tester.pumpAndSettle();
      // 기본으로 보이는 실행 중인 A 대신 앞 쪽의 B로 넘긴다
      await swipeTimerGallery(tester, forward: false);

      expect(
        find.descendant(
          of: find.byType(CurrentTaskDisplay),
          matching: find.text('B 작업'),
        ),
        findsOneWidget,
      );
      expect(_dashboardFabByIcon(Icons.play_arrow), findsOneWidget);
      expect(_dashboardFabByIcon(Icons.coffee), findsNothing);

      ProviderScope.containerOf(tester.element(find.byType(TimerPage)))
          .read(myActiveTimersProvider.notifier)
          .apply(
            runningA.copyWith(
              status: TimerStatus.paused,
              elapsedTime: 10 * 60,
              updatedAt: clock,
            ),
          );
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(CurrentTaskDisplay),
          matching: find.text('B 작업'),
        ),
        findsOneWidget,
      );
      expect(_dashboardFabByIcon(Icons.coffee), findsOneWidget);
    });

    testWidgets('다른 타이머가 실행 중이어도 시간이 끝났으면 휴식 버튼을 보인다', (tester) async {
      final clock = DateTime.utc(2026, 11, 9, 10, 10);
      // 9:00에 시작한 25분 타이머는 10:10에 시간이 끝나 있다
      final timeUpA = makeTimer(
        id: 'a',
        status: TimerStatus.running,
        startedAt: DateTime.utc(2026, 11, 9, 9),
        createdAt: DateTime.utc(2026, 11, 9, 9),
        allocatedDuration: 25 * 60,
      );
      final pausedB = makeTimer(
        id: 'b',
        status: TimerStatus.paused,
        startedAt: DateTime.utc(2026, 11, 9, 10, 5),
        createdAt: DateTime.utc(2026, 11, 9, 8),
        allocatedDuration: 25 * 60,
        elapsedTime: 60,
      ).copyWith(title: 'B 작업');
      final repository = FakeTimerRepository()
        ..listActive = () async => [timeUpA, pausedB];
      await tester.pumpWidget(
        pumpApp(
          const TimerPage(),
          overrides: [
            allTodosProvider.overrideWith((ref) async => const <TodoRead>[]),
            timerFriendActivityProvider.overrideWith(
              (ref) => const Stream<TimerWsTimerEvent>.empty(),
            ),
            timerRepositoryProvider.overrideWithValue(repository),
            timerWsClientProvider.overrideWithValue(null),
            currentUserProvider.overrideWithValue(null),
            serverClockProvider.overrideWithValue(
              ServerClock(deviceNow: () => clock),
            ),
            timerHistoryProvider.overrideWith(
              (ref) async => [pausedB, timeUpA],
            ),
            timerTickerProvider.overrideWith((ref) {
              final active = ref.watch(activeTimerProvider).value;
              return Stream.value(
                active == null
                    ? Duration.zero
                    : displayRemaining(active, clock),
              );
            }),
          ],
        ),
      );
      await tester.pumpAndSettle();
      // 시간이 끝난 A가 기본으로 보이므로 일시정지한 B를 고른다
      await swipeTimerGallery(tester, forward: false);

      expect(
        find.descendant(
          of: find.byType(CurrentTaskDisplay),
          matching: find.text('B 작업'),
        ),
        findsOneWidget,
      );
      expect(_dashboardFabByIcon(Icons.play_arrow), findsOneWidget);
      expect(_dashboardFabByIcon(Icons.coffee), findsOneWidget);
    });

    group('경계', () {
      void setSize(WidgetTester tester, Size size) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
      }

      Future<void> startBreak(WidgetTester tester) async {
        await chooseBreak(tester);
        await tester.tap(_dashboardFabByIcon(Icons.coffee));
        await tester.pumpAndSettle();
      }

      TimerDial dial(WidgetTester tester) =>
          tester.widget<TimerDial>(find.byType(TimerDial));

      testWidgets(
        '작업·휴식 칸에 아이콘이 있고 다이얼은 작업이 primary, 휴식이 tertiary이며 대기 시계 색은 같다',
        (tester) async {
          await pump(tester);
          final cs = Theme.of(
            tester.element(find.byType(TimerDial)),
          ).colorScheme;

          expect(
            find.descendant(
              of: _modeSwitch(),
              matching: find.byIcon(Icons.coffee_outlined),
            ),
            findsOneWidget,
          );
          expect(dial(tester).color, cs.primary);
          final idleClock = clockColor(tester);

          await chooseBreak(tester);

          expect(
            find.descendant(
              of: _modeSwitch(),
              matching: find.byIcon(Icons.timer_outlined),
            ),
            findsOneWidget,
          );
          expect(dial(tester).color, cs.tertiary);
          expect(clockColor(tester), idleClock);

          await tester.tap(_mode(Terms.focus));
          await tester.pumpAndSettle();

          expect(dial(tester).color, cs.primary);
        },
      );

      testWidgets('고른 칸을 다시 눌러도 선택이 풀리지 않는다', (tester) async {
        await pump(tester);

        await tester.tap(_mode(Terms.focus));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(_dashboardFabByIcon(Icons.play_arrow), findsOneWidget);
        expect(_clockText(tester), '00:25:00');

        await chooseBreak(tester);
        await chooseBreak(tester);

        expect(tester.takeException(), isNull);
        expect(_dashboardFabByIcon(Icons.coffee), findsOneWidget);
        expect(_clockText(tester), '00:05:00');
      });

      testWidgets('휴식에서 고른 시간은 새 작업 시간에 섞이지 않는다', (tester) async {
        final controller = await pump(tester);
        await chooseBreak(tester);
        await dragDialTo9(tester);

        await tester.tap(_mode(Terms.focus));
        await tester.pumpAndSettle();
        await tester.tap(_dashboardFabByIcon(Icons.play_arrow));
        await tester.pumpAndSettle();

        final chip = tester.widget<ChoiceChip>(StartSheet.presetChip(25));
        expect(chip.selected, isTrue);

        await tester.startFromSheet();

        expect(controller.startedAllocatedDurationSeconds, 25 * 60);
      });

      testWidgets('작업에서 고른 시간은 휴식 시간에 섞이지 않는다', (tester) async {
        await pump(tester);
        await dragDialTo9(tester);
        expect(_clockText(tester), '00:45:00');

        await startBreak(tester);

        expect(_clockText(tester), '00:05:00');
        expect(dial(tester).remaining, const Duration(minutes: 5));
      });

      testWidgets('다이얼 끝까지 고른 60분 휴식은 01:00:00부터 센다', (tester) async {
        await pump(tester);
        await chooseBreak(tester);
        final center = tester.getCenter(find.byType(TimerDial));
        final size = tester.getSize(find.byType(TimerDial));
        final radius =
            (size.width < size.height ? size.width : size.height) * 0.4;

        // 9시에서 12시 바로 왼쪽까지 끈다
        await tester.dragFrom(
          center + Offset(-radius, 0),
          Offset(radius * 0.995, -radius),
        );
        await tester.pump();

        expect(_clockText(tester), '01:00:00');

        await tester.tap(_dashboardFabByIcon(Icons.coffee));
        await tester.pumpAndSettle();

        expect(_clockText(tester), '01:00:00');
        expect(dial(tester).remaining, const Duration(minutes: 60));
      });

      testWidgets('휴식을 시작한 첫 프레임부터 남은 시간을 보이고 휴식 종료를 비추지 않는다', (tester) async {
        await pump(tester);
        await chooseBreak(tester);

        await tester.tap(_dashboardFabByIcon(Icons.coffee));
        await tester.pump();

        expect(_clockText(tester), '00:05:00');
        expect(inDashboard(find.text('휴식 종료')), findsNothing);
        expect(_dashboardFabByIcon(Icons.check), findsNothing);
        expect(_dashboardFabByIcon(Icons.stop), findsOneWidget);
      });

      testWidgets('끝나기 직전까지는 1초를 보이고 끝나는 순간 휴식 종료로 바뀐다', (tester) async {
        await pump(tester);
        await startBreak(tester);

        breakNow = breakNow.add(
          const Duration(minutes: 4, seconds: 59, milliseconds: 999),
        );
        await tester.pump(const Duration(seconds: 1));

        expect(_clockText(tester), '00:00:01');
        expect(dial(tester).remaining, const Duration(seconds: 1));
        expect(inDashboard(find.text('휴식 종료')), findsNothing);
        expect(_dashboardFabByIcon(Icons.stop), findsOneWidget);

        breakNow = breakNow.add(const Duration(milliseconds: 1));
        await tester.pump(const Duration(seconds: 1));

        expect(_clockText(tester), '00:00:00');
        expect(dial(tester).remaining, Duration.zero);
        expect(inDashboard(find.text('휴식 종료')), findsOneWidget);
        expect(_dashboardFabByIcon(Icons.stop), findsNothing);
        expect(_dashboardFabByIcon(Icons.check), findsOneWidget);
      });

      testWidgets('휴식이 0이 되어도 시계를 대기처럼 흐리게 두지 않는다', (tester) async {
        await pump(tester);
        await chooseBreak(tester);
        final idleClock = clockColor(tester);
        await tester.tap(_dashboardFabByIcon(Icons.coffee));
        await tester.pumpAndSettle();

        breakNow = breakNow.add(const Duration(minutes: 5));
        await tester.pump(const Duration(seconds: 1));

        expect(inDashboard(find.text('휴식 종료')), findsOneWidget);
        expect(clockColor(tester), isNot(idleClock));
      });

      testWidgets('휴식 중 다이얼은 tertiary로 남은 휴식을 보이고 끌어도 휴식 값이 그대로다', (
        tester,
      ) async {
        await pump(tester);
        await startBreak(tester);
        breakNow = breakNow.add(const Duration(seconds: 30));
        await tester.pump(const Duration(seconds: 1));

        final cs = Theme.of(tester.element(find.byType(TimerDial))).colorScheme;
        final shown = dial(tester);
        expect(shown.onChanged, isNull);
        expect(shown.color, cs.tertiary);
        expect(shown.remaining, const Duration(minutes: 4, seconds: 30));
        expect(
          shown.face ?? dialFaceFor(shown.remaining),
          dialFaceFor(const Duration(minutes: 5)),
        );

        await dragDialTo9(tester);

        expect(_clockText(tester), '00:04:30');

        await tester.tap(_dashboardFabByIcon(Icons.stop));
        await tester.pumpAndSettle();

        expect(_clockText(tester), '00:05:00');
      });

      testWidgets('휴식 시작과 확인을 한 프레임 안에 두 번 눌러도 휴식은 하나고 확인 뒤 새 휴식은 없다', (
        tester,
      ) async {
        final controller = await pump(tester);
        await chooseBreak(tester);

        final start = _dashboardFabByIcon(Icons.coffee);
        await tester.tap(start);
        await tester.tap(start);
        await tester.pump();

        expect(_dashboardFabByIcon(Icons.stop), findsOneWidget);
        expect(_clockText(tester), '00:05:00');

        breakNow = breakNow.add(const Duration(minutes: 5));
        await tester.pump(const Duration(seconds: 1));
        final confirm = _dashboardFabByIcon(Icons.check);
        await tester.tap(confirm);
        await tester.tap(confirm);
        await tester.pumpAndSettle();

        expect(_modeSwitch(), findsOneWidget);
        expect(_dashboardFabByIcon(Icons.coffee), findsOneWidget);
        expect(_dashboardFabByIcon(Icons.stop), findsNothing);
        expect(controller.started, isFalse);
      });

      testWidgets('일시정지 타이머의 휴식 버튼은 대기에서 고른 휴식 시간으로 시작한다', (tester) async {
        final controller = await pump(tester);
        await chooseBreak(tester);
        await dragDialTo9(tester);

        // 다른 기기에서 시작해 일시정지한 타이머
        await pump(tester, timer: paused, controller: controller);
        await tester.tap(_dashboardFabByIcon(Icons.coffee));
        await tester.pumpAndSettle();

        expect(inDashboard(find.text('휴식')), findsOneWidget);
        expect(_clockText(tester), '00:45:00');
      });

      testWidgets('같은 일시정지 타이머를 다시 받아도 휴식은 그대로다', (tester) async {
        final controller = await pump(tester, timer: paused);
        await tester.tap(_dashboardFabByIcon(Icons.coffee));
        await tester.pumpAndSettle();

        // 태그만 바꾼 PATCH 같은 이벤트
        await pump(
          tester,
          timer: paused.copyWith(updatedAt: DateTime.utc(2026, 1, 1, 0, 1)),
          controller: controller,
        );

        expect(inDashboard(find.text('휴식')), findsOneWidget);
        expect(_dashboardFabByIcon(Icons.stop), findsOneWidget);
      });

      testWidgets('휴식 중에 다른 기기에서 일시정지 타이머가 생겨도 휴식을 보이고 끝내면 그 타이머를 보인다', (
        tester,
      ) async {
        final controller = await pump(tester);
        await startBreak(tester);

        await pump(tester, timer: paused, controller: controller);

        expect(inDashboard(find.text('휴식')), findsOneWidget);
        expect(inDashboard(find.text('일시정지')), findsNothing);
        expect(_dashboardFabByIcon(Icons.stop), findsOneWidget);
        expect(_dashboardFabByIcon(Icons.play_arrow), findsNothing);
        expect(_clockText(tester), '00:05:00');

        await tester.tap(_dashboardFabByIcon(Icons.stop));
        await tester.pumpAndSettle();

        expect(inDashboard(find.text('일시정지')), findsOneWidget);
        expect(_clockText(tester), '00:20:00');
        expect(_dashboardFabByIcon(Icons.play_arrow), findsOneWidget);
      });

      testWidgets('휴식 중에 일시정지 타이머가 다른 곳에서 완료돼도 휴식은 이어지고 끝내면 대기 상태다', (
        tester,
      ) async {
        final controller = await pump(tester, timer: paused);
        await tester.tap(_dashboardFabByIcon(Icons.coffee));
        await tester.pumpAndSettle();

        await pump(tester, timer: null, controller: controller);

        expect(_dashboardFabByIcon(Icons.stop), findsOneWidget);
        expect(_clockText(tester), '00:05:00');

        await tester.tap(_dashboardFabByIcon(Icons.stop));
        await tester.pumpAndSettle();

        expect(_modeSwitch(), findsOneWidget);
        expect(_dashboardFabByIcon(Icons.play_arrow), findsOneWidget);
        expect(_clockText(tester), '00:25:00');
      });

      testWidgets('일시정지 타이머 위의 휴식이 0이 되면 확인만 보이고 확인하면 완료 없이 그 타이머로 돌아간다', (
        tester,
      ) async {
        final controller = await pump(tester, timer: paused);
        await tester.tap(_dashboardFabByIcon(Icons.coffee));
        await tester.pumpAndSettle();

        breakNow = breakNow.add(const Duration(minutes: 5));
        await tester.pump(const Duration(seconds: 1));

        expect(inDashboard(find.text('휴식 종료')), findsOneWidget);
        expect(inDashboard(find.text('일시정지')), findsNothing);
        expect(inDashboard(find.byType(FloatingActionButton)), findsOneWidget);

        await tester.tap(_dashboardFabByIcon(Icons.check));
        await tester.pumpAndSettle();

        expect(_popups, findsNothing);
        expect(controller.stopCalled, isFalse);
        expect(inDashboard(find.text('일시정지')), findsOneWidget);
        expect(_dashboardFabByIcon(Icons.play_arrow), findsOneWidget);
      });

      testWidgets('Todo가 연결된 일시정지 타이머에서 휴식하면 제목 줄에 휴식만 보인다', (tester) async {
        await pump(
          tester,
          timer: paused.copyWith(
            title: '보고서 쓰기',
            todoId: 'todo-1',
            todo: makeTodo(),
          ),
        );
        expect(find.byType(TodoStatusSelectorView), findsOneWidget);

        await tester.tap(_dashboardFabByIcon(Icons.coffee));
        await tester.pumpAndSettle();

        expect(inDashboard(find.text('휴식')), findsOneWidget);
        expect(find.byType(TodoStatusSelectorView), findsNothing);
        expect(
          inDashboard(find.byIcon(TodoStatus.unscheduled.icon)),
          findsNothing,
        );
        expect(inDashboard(find.text('보고서 쓰기')), findsNothing);
        expect(inDashboard(find.text('테스트 할 일')), findsNothing);
      });

      testWidgets('창 폭이 600을 넘나들어도 고른 모드와 휴식 시간, 진행 중인 휴식이 남는다', (
        tester,
      ) async {
        setSize(tester, const Size(1280, 800));
        await pump(tester);
        await chooseBreak(tester);
        await dragDialTo9(tester);

        tester.view.physicalSize = const Size(360, 800);
        await tester.pumpAndSettle();

        expect(find.byType(TimerHistoryList), findsNothing);
        expect(_dashboardFabByIcon(Icons.coffee), findsOneWidget);
        expect(_clockText(tester), '00:45:00');

        await tester.tap(_dashboardFabByIcon(Icons.coffee));
        await tester.pumpAndSettle();
        breakNow = breakNow.add(const Duration(minutes: 1));
        tester.view.physicalSize = const Size(1280, 800);
        await tester.pump(const Duration(seconds: 1));

        expect(find.byType(TimerHistoryList), findsOneWidget);
        expect(_dashboardFabByIcon(Icons.stop), findsOneWidget);
        expect(_clockText(tester), '00:44:00');
      });

      testWidgets('타이머 화면을 떠났다 돌아와도 휴식이 이어진다', (tester) async {
        final controller = await pump(tester);
        await startBreak(tester);

        await tester.pumpWidget(
          pumpApp(
            const SizedBox(),
            overrides: [
              ..._timerOverrides(
                timer: null,
                history: [],
                controller: controller,
              ),
              serverClockProvider.overrideWithValue(
                ServerClock(deviceNow: () => breakNow),
              ),
            ],
          ),
        );
        expect(find.byType(TimerPage), findsNothing);
        breakNow = breakNow.add(const Duration(minutes: 2));
        await tester.pump(const Duration(seconds: 1));

        await pump(tester, controller: controller);

        expect(inDashboard(find.text('휴식')), findsOneWidget);
        expect(_dashboardFabByIcon(Icons.stop), findsOneWidget);
        expect(_clockText(tester), '00:03:00');
      });

      testWidgets('다른 탭에 있는 사이 타이머가 실행됐다가 다시 일시정지해도 돌아오면 휴식이 끝나 있다', (
        tester,
      ) async {
        final controller = _FakeTimerController();
        // 다른 탭으로 가면 StatefulShellRoute가 타이머 탭의 TickerMode를 끄고, 화면의 구독이 멈춘다
        Future<void> show(TimerRead timer, {required bool visible}) async {
          await tester.pumpWidget(
            pumpApp(
              TickerMode(enabled: visible, child: const TimerPage()),
              overrides: [
                ..._timerOverrides(
                  timer: timer,
                  history: [timer],
                  controller: controller,
                ),
                serverClockProvider.overrideWithValue(
                  ServerClock(deviceNow: () => breakNow),
                ),
              ],
            ),
          );
          await tester.pumpAndSettle();
        }

        await show(paused, visible: true);
        await tester.tap(_dashboardFabByIcon(Icons.coffee));
        await tester.pumpAndSettle();
        expect(_dashboardFabByIcon(Icons.stop), findsOneWidget);

        await show(paused, visible: false);
        await show(
          paused.copyWith(
            status: TimerStatus.running,
            updatedAt: DateTime.utc(2026, 1, 1, 0, 1),
          ),
          visible: false,
        );
        final pausedAgain = paused.copyWith(
          updatedAt: DateTime.utc(2026, 1, 1, 0, 2),
        );
        await show(pausedAgain, visible: false);
        await show(pausedAgain, visible: true);

        expect(inDashboard(find.text('휴식')), findsNothing);
        expect(inDashboard(find.text('일시정지')), findsOneWidget);
        expect(_dashboardFabByIcon(Icons.play_arrow), findsOneWidget);
      });

      testWidgets('좁은 화면의 타이머 목록 시트에 휴식은 나오지 않는다', (tester) async {
        setSize(tester, const Size(360, 800));
        await pump(tester, timer: paused);
        await tester.tap(_dashboardFabByIcon(Icons.coffee));
        await tester.pumpAndSettle();

        await tester.tap(find.widgetWithIcon(IconButton, Icons.history));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(TimerHistoryItem), findsOneWidget);
        expect(_historyItem('timer-1'), findsOneWidget);
      });

      // 대기에서는 0까지 기다려 확인하고, 일시정지 타이머에서는 세는 중에 끝낸다
      for (final (label, timer, finish) in [
        ('대기', null, Icons.check),
        ('일시정지 타이머', paused, Icons.stop),
      ]) {
        testWidgets('$label에서 휴식을 시작하고 끝내도 서버에 아무것도 보내지 않는다', (tester) async {
          final repository = FakeTimerRepository()
            ..listActive = () async => [?timer];
          await tester.pumpWidget(
            pumpApp(
              const TimerPage(),
              overrides: [
                timerFriendActivityProvider.overrideWith(
                  (ref) => const Stream<TimerWsTimerEvent>.empty(),
                ),
                timerRepositoryProvider.overrideWithValue(repository),
                timerWsClientProvider.overrideWithValue(null),
                currentUserProvider.overrideWithValue(null),
                timerHistoryProvider.overrideWith((ref) async => [?timer]),
                timerTickerProvider.overrideWith(
                  (ref) => Stream.value(const Duration(minutes: 20)),
                ),
                serverClockProvider.overrideWithValue(
                  ServerClock(deviceNow: () => breakNow),
                ),
              ],
            ),
          );
          await tester.pumpAndSettle();
          expect(repository.calls, ['list']);

          if (timer == null) await chooseBreak(tester);
          await tester.tap(_dashboardFabByIcon(Icons.coffee));
          await tester.pumpAndSettle();
          if (finish == Icons.check) {
            breakNow = breakNow.add(const Duration(minutes: 5));
          }
          await tester.pump(const Duration(seconds: 1));
          await tester.tap(_dashboardFabByIcon(finish));
          await tester.pumpAndSettle();

          expect(_popups, findsNothing);
          expect(_dashboardFabByIcon(Icons.stop), findsNothing);
          expect(inDashboard(find.text('휴식 종료')), findsNothing);
          expect(repository.calls, ['list']);
        });
      }

      testWidgets('타이머가 실행됐다 끝나 대기로 돌아와도 고른 모드와 시간이 그대로다', (tester) async {
        final controller = await pump(tester);
        await chooseBreak(tester);
        await dragDialTo9(tester);

        await pump(
          tester,
          timer: makeTimer(id: 'timer-1', status: TimerStatus.running),
          controller: controller,
        );
        expect(_modeSwitch(), findsNothing);

        await pump(tester, timer: null, controller: controller);

        expect(_dashboardFabByIcon(Icons.coffee), findsOneWidget);
        expect(_clockText(tester), '00:45:00');
      });

      testWidgets('활성 타이머를 읽는 중이어도 휴식이 있으면 휴식을 보인다', (tester) async {
        await tester.pumpWidget(
          pumpApp(
            const TimerPage(),
            overrides: [
              timerFriendActivityProvider.overrideWith(
                (ref) => const Stream<TimerWsTimerEvent>.empty(),
              ),
              activeTimerProvider.overrideWithValue(const AsyncLoading()),
              myActiveTimersProvider.overrideWithBuild(
                (ref, _) => Completer<List<TimerRead>>().future,
              ),
              timerHistoryProvider.overrideWith(
                (ref) => Future.value(<TimerRead>[]),
              ),
              timerTickerProvider.overrideWith(
                (ref) => Stream.value(Duration.zero),
              ),
              timerControllerProvider.overrideWith(_FakeTimerController.new),
              serverClockProvider.overrideWithValue(
                ServerClock(deviceNow: () => breakNow),
              ),
              currentUserProvider.overrideWithValue(null),
            ],
          ),
        );
        await tester.pump();

        ProviderScope.containerOf(
          tester.element(find.byType(TimerPage)),
        ).read(breakTimerProvider.notifier).start(const Duration(minutes: 5));
        await tester.pump();
        await tester.pump();

        expect(inDashboard(find.text('휴식')), findsOneWidget);
        expect(_dashboardFabByIcon(Icons.stop), findsOneWidget);
        expect(_clockText(tester), '00:05:00');
      });

      for (final size in const [
        Size(360, 800),
        Size(360, 560),
        Size(844, 390),
        Size(800, 1280),
        Size(1280, 800),
      ]) {
        final label = '${size.width.toInt()}x${size.height.toInt()}';

        testWidgets('$label 화면에서 작업·휴식 선택은 시계 아래, 제어 버튼 바로 위에 대시보드 안에 있다', (
          tester,
        ) async {
          setSize(tester, size);
          await pump(tester);

          expect(tester.takeException(), isNull);
          final dashboard = tester.getRect(find.byType(TimerDashboard));
          final modes = tester.getRect(_modeSwitch());
          final fab = tester.getRect(_dashboardFabByIcon(Icons.play_arrow));
          final clock = tester.getRect(find.byType(DigitalClock));

          expect(modes.left, greaterThanOrEqualTo(dashboard.left));
          expect(modes.right, lessThanOrEqualTo(dashboard.right));
          expect(modes.bottom, lessThanOrEqualTo(size.height));
          expect(clock.bottom, lessThanOrEqualTo(modes.top));
          expect(modes.bottom, lessThanOrEqualTo(fab.top));
        });
      }
    });
  });

  group('레이아웃', () {
    void setSize(WidgetTester tester, Size size) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    }

    final running = makeTimer(id: 'timer-1', status: TimerStatus.running);
    final historyAction = find.widgetWithIcon(IconButton, Icons.history);

    Finder inDashboard(Finder finder) =>
        find.descendant(of: find.byType(TimerDashboard), matching: finder);

    for (final size in const [
      Size(360, 560),
      Size(844, 390),
      Size(800, 1280),
      Size(1280, 800),
    ]) {
      final label = '${size.width.toInt()}x${size.height.toInt()}';
      // 가로 휴대폰은 다이얼을 왼쪽에, 제목부터 나머지를 오른쪽 칸에 둔다
      final sideBySide = size.width >= size.height * 1.5 && size.height < 400;

      /// 대시보드의 [header]·다이얼·시계·[caption]·[fab]이 위에서부터 차례로 넘치지 않고 있는지
      void expectOrder(
        WidgetTester tester, {
        required Finder header,
        Finder? caption,
        Finder? modes,
        required Finder fab,
      }) {
        expect(tester.takeException(), isNull);
        final top = tester.getRect(inDashboard(header));
        final dial = tester.getRect(inDashboard(find.byType(TimerDial)));
        final clock = tester.getRect(inDashboard(find.byType(DigitalClock)));
        final button = tester.getRect(fab);
        if (sideBySide) {
          expect(top.left, greaterThanOrEqualTo(dial.right));
        } else {
          expect(top.bottom, lessThanOrEqualTo(dial.top));
          expect(dial.bottom, lessThanOrEqualTo(clock.top));
        }
        expect(top.bottom, lessThanOrEqualTo(clock.top));
        var above = clock;
        for (final finder in [?caption, ?modes]) {
          final rect = tester.getRect(inDashboard(finder));
          expect(above.bottom, lessThanOrEqualTo(rect.top));
          above = rect;
        }
        expect(above.bottom, lessThanOrEqualTo(button.top));
        expect(button.bottom, lessThanOrEqualTo(size.height));
      }

      testWidgets('$label 화면에서 제목·다이얼·시계와 캡션·제어 버튼을 위에서부터 둔다', (tester) async {
        setSize(tester, size);
        await _pumpTimerPage(
          tester,
          timer: makeTimer(
            id: 'timer-1',
            status: TimerStatus.paused,
            allocatedDuration: 25 * 60,
            elapsedTime: 5 * 60,
          ).copyWith(title: '제목'),
          controller: _FakeTimerController(),
        );

        expectOrder(
          tester,
          header: find.byType(CurrentTaskDisplay),
          caption: find.text('일시정지'),
          fab: _dashboardFabByIcon(Icons.play_arrow),
        );
      });

      testWidgets('$label 화면의 대기 상태는 안내 문구를 맨 위에, 작업·휴식 선택을 제어 버튼 위에 둔다', (
        tester,
      ) async {
        setSize(tester, size);
        await _pumpTimerPage(
          tester,
          timer: null,
          controller: _FakeTimerController(),
        );

        expectOrder(
          tester,
          header: find.text(_noRunningTimer),
          modes: find.byWidgetPredicate((widget) => widget is SegmentedButton),
          fab: _dashboardFabByIcon(Icons.play_arrow),
        );
      });

      testWidgets('$label 화면의 휴식은 휴식 제목을 맨 위에 둔다', (tester) async {
        setSize(tester, size);
        await _pumpTimerPage(
          tester,
          timer: null,
          controller: _FakeTimerController(),
        );
        ProviderScope.containerOf(
          tester.element(find.byType(TimerPage)),
        ).read(breakTimerProvider.notifier).start(const Duration(minutes: 5));
        await tester.pump();
        await tester.pump();

        expectOrder(
          tester,
          header: find.text('휴식'),
          fab: _dashboardFabByIcon(Icons.stop),
        );
      });
    }

    testWidgets('좁은 화면은 다이얼만 두고 앱 바에서 타이머 목록 시트를 연다', (tester) async {
      setSize(tester, const Size(360, 800));
      await _pumpTimerPage(
        tester,
        timer: running,
        controller: _FakeTimerController(),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(TimerDial), findsOneWidget);
      expect(find.byType(TimerHistoryList), findsNothing);
      expect(historyAction, findsOneWidget);
      expect(find.byTooltip('타이머 목록'), findsOneWidget);

      await tester.tap(historyAction);
      await tester.pumpAndSettle();

      final sheet = find.byType(BottomSheet);
      expect(
        find.descendant(of: sheet, matching: find.byType(TimerHistoryList)),
        findsOneWidget,
      );
      expect(
        find.descendant(of: sheet, matching: _historyItem('timer-1')),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('넓은 화면은 다이얼 옆에 타이머 목록을 둔다', (tester) async {
      setSize(tester, const Size(1280, 800));
      await _pumpTimerPage(
        tester,
        timer: running,
        controller: _FakeTimerController(),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(TimerDial), findsOneWidget);
      expect(find.byType(TimerHistoryList), findsOneWidget);
      expect(historyAction, findsNothing);
      expect(
        tester.getCenter(find.byType(TimerHistoryList)).dx,
        greaterThan(tester.getCenter(find.byType(TimerDial)).dx),
      );
    });

    testWidgets('가로 휴대폰 화면에서도 넘치지 않고 제어 버튼이 보인다', (tester) async {
      setSize(tester, const Size(844, 390));
      await _pumpTimerPage(
        tester,
        timer: running,
        controller: _FakeTimerController(),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(TimerDial), findsOneWidget);
      expect(find.byType(TimerHistoryList), findsOneWidget);
      final pause = _dashboardFabByIcon(Icons.pause);
      expect(pause, findsOneWidget);
      expect(_dashboardFabByIcon(Icons.check), findsOneWidget);
      expect(tester.getRect(pause).bottom, lessThanOrEqualTo(390));
    });

    testWidgets('좁은 화면에서 시간이 끝난 타이머는 시간 종료와 연장 버튼을 보여 준다', (tester) async {
      setSize(tester, const Size(360, 800));
      await _pumpTimerPage(
        tester,
        timer: makeTimer(
          id: 'timer-1',
          status: TimerStatus.paused,
          allocatedDuration: 25 * 60,
          elapsedTime: 25 * 60,
        ),
        controller: _FakeTimerController(),
      );

      expect(tester.takeException(), isNull);
      expect(inDashboard(find.text('시간 종료')), findsOneWidget);
      expect(inDashboard(find.text('일시정지')), findsNothing);
      expect(_dashboardFabByIcon(Icons.add), findsOneWidget);
    });

    testWidgets('일시정지면 일시정지 캡션을 보여 준다', (tester) async {
      await _pumpTimerPage(
        tester,
        timer: makeTimer(
          id: 'timer-1',
          status: TimerStatus.paused,
          allocatedDuration: 25 * 60,
          elapsedTime: 5 * 60,
        ),
        controller: _FakeTimerController(),
      );

      expect(inDashboard(find.text('일시정지')), findsOneWidget);
      expect(inDashboard(find.text('시간 종료')), findsNothing);
    });

    testWidgets('실행 중이면 상태 캡션이 없다', (tester) async {
      await _pumpTimerPage(
        tester,
        timer: running,
        controller: _FakeTimerController(),
      );

      expect(inDashboard(find.text('일시정지')), findsNothing);
      expect(inDashboard(find.text('시간 종료')), findsNothing);
    });

    testWidgets('좁은 화면의 타이머 목록 시트에서 항목이 넘치지 않는다', (tester) async {
      setSize(tester, const Size(360, 800));
      final paused = makeTimer(
        id: 'timer-2',
        status: TimerStatus.paused,
      ).copyWith(title: '아주 긴 작업 이름이 들어가도 목록 항목이 넘치지 않아야 한다');
      await _pumpTimerPage(
        tester,
        timer: running,
        history: [running, paused],
        controller: _FakeTimerController(),
      );

      await tester.tap(historyAction);
      await tester.pumpAndSettle();

      expect(_historyItem('timer-1'), findsOneWidget);
      expect(_historyItem('timer-2'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    Future<void> dragTo9(WidgetTester tester) async {
      final dial = find.byType(TimerDial);
      final center = tester.getCenter(dial);
      final size = tester.getSize(dial);
      final radius =
          (size.width < size.height ? size.width : size.height) * 0.4;
      await tester.dragFrom(
        center + Offset(0, -radius),
        Offset(-radius, radius),
      );
      await tester.pump();
    }

    testWidgets('좁은 화면의 대기 상태는 다이얼을 끌 수 있고 새 타이머 시트가 넘치지 않는다', (tester) async {
      setSize(tester, const Size(360, 800));
      await _pumpTimerPage(
        tester,
        timer: null,
        controller: _FakeTimerController(),
      );

      expect(tester.takeException(), isNull);
      expect(find.text(_noRunningTimer), findsOneWidget);
      await dragTo9(tester);
      expect(_clockText(tester), '00:45:00');

      await tester.tap(_dashboardFabByIcon(Icons.play_arrow));
      await tester.pumpAndSettle();

      expect(StartSheet.sheet, findsOneWidget);
      expect(StartSheet.presetChip(45), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('창 폭이 600을 넘나들어도 고른 시간이 남는다', (tester) async {
      setSize(tester, const Size(1280, 800));
      await _pumpTimerPage(
        tester,
        timer: null,
        controller: _FakeTimerController(),
      );
      await dragTo9(tester);
      expect(_clockText(tester), '00:45:00');

      tester.view.physicalSize = const Size(360, 800);
      await tester.pumpAndSettle();

      expect(find.byType(TimerHistoryList), findsNothing);
      expect(_clockText(tester), '00:45:00');
    });

    testWidgets('아주 낮은 좁은 화면에서도 넘치지 않는다', (tester) async {
      setSize(tester, const Size(360, 560));
      await _pumpTimerPage(
        tester,
        timer: running,
        controller: _FakeTimerController(),
      );

      expect(tester.takeException(), isNull);
      expect(_dashboardFabByIcon(Icons.pause), findsOneWidget);
    });

    testWidgets('넓은 화면의 가장 좁은 폭에서도 목록 항목이 넘치지 않는다', (tester) async {
      setSize(tester, const Size(600, 800));
      final paused = makeTimer(
        id: 'timer-2',
        status: TimerStatus.paused,
      ).copyWith(title: '아주 긴 작업 이름이 들어가도 목록 항목이 넘치지 않아야 한다');
      final completed = makeTimer(id: 'timer-3', status: TimerStatus.completed);
      await _pumpTimerPage(
        tester,
        timer: running,
        history: [running, paused, completed],
        controller: _FakeTimerController(),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(TimerHistoryList), findsOneWidget);
      expect(_historyItem('timer-3'), findsOneWidget);
      // 공유 버튼도 목록 칸 안에 있다
      final pane = tester.getRect(find.byType(TimerHistoryList));
      for (final id in ['timer-1', 'timer-2', 'timer-3']) {
        final button = tester.getRect(
          find.descendant(
            of: _historyItem(id),
            matching: find.byTooltip('공유 설정'),
          ),
        );
        expect(button.left, greaterThanOrEqualTo(pane.left), reason: id);
        expect(button.right, lessThanOrEqualTo(pane.right), reason: id);
      }
    });

    testWidgets('태블릿 세로 화면의 목록 항목이 넘치지 않는다', (tester) async {
      setSize(tester, const Size(800, 1280));
      final long = makeTimer(
        id: 'timer-2',
        status: TimerStatus.paused,
      ).copyWith(title: '아주 긴 작업 이름이 들어가도 목록 항목이 넘치지 않아야 한다');
      await _pumpTimerPage(
        tester,
        timer: running,
        history: [running, long],
        controller: _FakeTimerController(),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(TimerHistoryList), findsOneWidget);
      expect(_historyItem('timer-2'), findsOneWidget);
    });

    for (final size in const [
      Size(360, 800),
      Size(360, 560),
      Size(844, 390),
      Size(800, 1280),
      Size(1280, 800),
    ]) {
      final label = '${size.width.toInt()}x${size.height.toInt()}';

      /// 넘침 없이 [fab]이 화면 안에 하나 있다
      void expectFits(WidgetTester tester, Finder fab) {
        expect(tester.takeException(), isNull);
        expect(fab, findsOneWidget);
        expect(tester.getRect(fab).bottom, lessThanOrEqualTo(size.height));
      }

      testWidgets('$label 화면에서 대기·휴식 중·휴식 종료가 넘치지 않는다', (tester) async {
        setSize(tester, size);
        var breakNow = DateTime(2026, 11, 9, 10);
        await _pumpTimerPage(
          tester,
          timer: null,
          controller: _FakeTimerController(),
          overrides: [
            serverClockProvider.overrideWithValue(
              ServerClock(deviceNow: () => breakNow),
            ),
          ],
        );

        expect(_modeSwitch(), findsOneWidget);
        expectFits(tester, _dashboardFabByIcon(Icons.play_arrow));

        await tester.tap(_mode('휴식'));
        await tester.pumpAndSettle();
        expectFits(tester, _dashboardFabByIcon(Icons.coffee));

        await tester.tap(_dashboardFabByIcon(Icons.coffee));
        await tester.pumpAndSettle();
        expectFits(tester, _dashboardFabByIcon(Icons.stop));

        breakNow = breakNow.add(const Duration(minutes: 5));
        await tester.pump(const Duration(seconds: 1));
        expect(inDashboard(find.text('휴식 종료')), findsOneWidget);
        expectFits(tester, _dashboardFabByIcon(Icons.check));
      });

      testWidgets('$label 화면에서 일시정지 타이머의 버튼 세 개가 넘치지 않는다', (tester) async {
        setSize(tester, size);
        await _pumpTimerPage(
          tester,
          timer: makeTimer(
            id: 'timer-1',
            status: TimerStatus.paused,
            allocatedDuration: 25 * 60,
            elapsedTime: 5 * 60,
          ),
          controller: _FakeTimerController(),
        );

        for (final icon in [Icons.check, Icons.play_arrow, Icons.coffee]) {
          expectFits(tester, _dashboardFabByIcon(icon));
        }
      });
    }

    group('하단 내비 바 셸 안의 가로 휴대폰 화면', () {
      final paused = makeTimer(
        id: 'timer-1',
        status: TimerStatus.paused,
        allocatedDuration: 25 * 60,
        elapsedTime: 5 * 60,
      ).copyWith(title: '아주 긴 작업 이름이 들어가도 다이얼 옆 칸에서 넘치지 않아야 한다');
      final timeUp = makeTimer(
        id: 'timer-1',
        status: TimerStatus.paused,
        allocatedDuration: 25 * 60,
        elapsedTime: 25 * 60,
      );

      Finder dialFace() => find.descendant(
        of: find.byType(TimerDial),
        matching: find.byType(CustomPaint),
      );

      /// [timer]를 활성 타이머로 두고 하단 내비 바 셸 안에 타이머 화면을 그린다
      Future<void> pumpInShell(
        WidgetTester tester, {
        required Size size,
        required double textScale,
        required TimerRead? timer,
      }) => _pumpInNavShell(
        tester,
        size: size,
        textScale: textScale,
        overrides: [
          ..._timerOverrides(
            timer: timer,
            history: [
              ?timer,
              makeTimer(id: 'done', status: TimerStatus.completed),
            ],
            controller: _FakeTimerController(),
          ),
          serverClockProvider.overrideWithValue(
            ServerClock(deviceNow: () => DateTime(2026, 11, 9, 10)),
          ),
        ],
      );

      /// 다이얼이 왼쪽에 120 이상으로 있고, 시계와 [fabs]가 그 오른쪽에 있다.
      /// 오른쪽 칸이 길면 굴려서 [fabs]가 셸 위 화면 안에 들어와 눌린다
      Future<void> expectSideBySide(
        WidgetTester tester,
        Size size,
        List<IconData> fabs,
      ) async {
        expect(tester.takeException(), isNull);
        final dial = tester.getRect(dialFace());
        final clock = tester.getRect(find.byType(DigitalClock));
        final pageBottom = _shellPageBottom(size);

        expect(dial.shortestSide, greaterThanOrEqualTo(120));
        expect(dial.right, lessThanOrEqualTo(clock.left));
        for (final icon in fabs) {
          final fab = _dashboardFabByIcon(icon);
          await tester.ensureVisible(fab);
          await tester.pumpAndSettle();
          final rect = tester.getRect(fab);
          expect(rect.left, greaterThanOrEqualTo(dial.right), reason: '$icon');
          expect(rect.bottom, lessThanOrEqualTo(pageBottom), reason: '$icon');
          expect(fab.hitTestable(), findsOneWidget, reason: '$icon');
        }
      }

      for (final (size, textScale) in const [
        (Size(844, 390), 1.0),
        (Size(844, 390), 1.5),
        (Size(800, 360), 1.0),
      ]) {
        final label =
            '${size.width.toInt()}x${size.height.toInt()} 글자 $textScale배';

        for (final (state, timer, fabs) in [
          ('대기', null, [Icons.play_arrow]),
          ('실행 중', running, [Icons.check, Icons.pause]),
          ('일시정지', paused, [Icons.check, Icons.play_arrow, Icons.coffee]),
          ('시간 종료', timeUp, [Icons.check, Icons.add, Icons.coffee]),
        ]) {
          testWidgets('$label $state: 다이얼을 왼쪽에 크게 두고 제목·시계·버튼을 오른쪽에 둔다', (
            tester,
          ) async {
            await pumpInShell(
              tester,
              size: size,
              textScale: textScale,
              timer: timer,
            );

            await expectSideBySide(tester, size, fabs);
          });
        }

        testWidgets('$label 휴식: 작업·휴식 선택과 휴식 버튼도 다이얼 오른쪽에 있다', (tester) async {
          await pumpInShell(
            tester,
            size: size,
            textScale: textScale,
            timer: null,
          );

          await tester.tap(_mode('휴식'));
          await tester.pumpAndSettle();
          await expectSideBySide(tester, size, [Icons.coffee]);
          expect(
            tester.getRect(_modeSwitch()).left,
            greaterThanOrEqualTo(tester.getRect(dialFace()).right),
          );

          await tester.tap(_dashboardFabByIcon(Icons.coffee));
          await tester.pumpAndSettle();
          await expectSideBySide(tester, size, [Icons.stop]);
        });
      }

      for (final (size, textScale) in const [
        (Size(667, 375), 1.0),
        (Size(844, 390), 2.0),
        // 접는 폰 덮개 화면처럼 낮고 좁으면 다이얼을 절반 높이로 두고 굴린다
        (Size(360, 374), 2.0),
        // 접는 폰 덮개 화면처럼 낮고 좁으면 다이얼을 절반 높이로 두고 굴린다
        (Size(360, 374), 2.0),
        (Size(1024, 600), 1.0),
        (Size(1280, 720), 1.0),
      ]) {
        final label =
            '${size.width.toInt()}x${size.height.toInt()} 글자 $textScale배';
        testWidgets('$label 일시정지: 넘치지 않고 다이얼이 보이며 버튼을 눌 수 있다', (tester) async {
          await pumpInShell(
            tester,
            size: size,
            textScale: textScale,
            timer: paused,
          );

          expect(tester.takeException(), isNull);
          // 목록 칸을 옆에 두는 667 폭은 다이얼이 작은 다이얼(80) 크기보다는 크다
          expect(
            tester.getRect(dialFace()).shortestSide,
            greaterThanOrEqualTo(80),
          );
          for (final icon in [Icons.check, Icons.play_arrow, Icons.coffee]) {
            final fab = _dashboardFabByIcon(icon);
            await tester.ensureVisible(fab);
            await tester.pumpAndSettle();
            expect(
              tester.getRect(fab).bottom,
              lessThanOrEqualTo(_shellPageBottom(size)),
              reason: '$icon',
            );
            expect(fab.hitTestable(), findsOneWidget, reason: '$icon');
          }
        });
      }

      testWidgets('아주 작은 화면은 내비 없이 시계를 다이얼 가운데에 두고 새 타이머를 제목 옆 아이콘으로 둔다', (
        tester,
      ) async {
        await pumpInShell(
          tester,
          size: const Size(360, 374),
          textScale: 1,
          timer: running,
        );

        expect(tester.takeException(), isNull);
        expect(find.byType(NavigationRail), findsNothing);
        final dial = tester.getRect(dialFace());
        final clock = tester.getRect(find.byType(DigitalClock));
        expect(dial.contains(clock.center), isTrue);
        expect(clock.width, lessThan(dial.width));
        expect(find.byTooltip('새 타이머'), findsOneWidget);
        expect(find.widgetWithText(ActionChip, '새 타이머'), findsNothing);
        // 앱바 없이 타이머 제목 줄이 화면 이동·목록 버튼을 맡는다
        expect(find.byType(AppBar), findsNothing);
        expect(find.byTooltip('화면 이동'), findsOneWidget);
        expect(find.byTooltip('타이머 목록'), findsOneWidget);
        final title = tester.getRect(find.byType(CurrentTaskDisplay));
        expect(title.bottom, lessThanOrEqualTo(dial.top));
        for (final icon in [Icons.check, Icons.pause]) {
          final fab = _dashboardFabByIcon(icon);
          expect(tester.getRect(fab).top, greaterThan(dial.bottom));
          expect(fab.hitTestable(), findsOneWidget, reason: '$icon');
        }
      });

      testWidgets('세로 휴대폰 화면은 다이얼 아래에 제목·시계·버튼을 둔다', (tester) async {
        await pumpInShell(
          tester,
          size: const Size(360, 800),
          textScale: 1,
          timer: paused,
        );

        expect(tester.takeException(), isNull);
        final dial = tester.getRect(dialFace());
        expect(
          dial.bottom,
          lessThanOrEqualTo(tester.getRect(find.byType(DigitalClock)).top),
        );
        expect(dial.shortestSide, greaterThanOrEqualTo(240));
      });

      for (final size in const [
        Size(360, 800),
        Size(390, 844),
        Size(430, 932),
      ]) {
        for (final textScale in const [1.0, 2.0]) {
          final label =
              '${size.width.toInt()}x${size.height.toInt()} 글자 $textScale배';
          testWidgets(
            '$label 실행 중: 다이얼은 양옆 여백 16을 뺀 폭을 쓰고, 제목과 시계 사이 높이만큼만 줄어든다',
            (tester) async {
              await pumpInShell(
                tester,
                size: size,
                textScale: textScale,
                timer: running,
              );

              expect(tester.takeException(), isNull);
              final dial = tester.getRect(dialFace());
              final title = tester.getRect(find.byType(CurrentTaskDisplay));
              final clock = tester.getRect(find.byType(DigitalClock));
              final height = clock.top - title.bottom - 16 * 2;
              expect(dial.width, math.min(size.width - 16 * 2, height));
              expect(dial.center.dx, size.width / 2);
              expect(title.bottom, lessThanOrEqualTo(dial.top));
              expect(dial.bottom, lessThanOrEqualTo(clock.top));
              for (final icon in [Icons.check, Icons.pause]) {
                final fab = _dashboardFabByIcon(icon);
                expect(tester.getRect(fab).top, greaterThan(clock.bottom));
                expect(
                  tester.getRect(fab).bottom,
                  lessThanOrEqualTo(_shellPageBottom(size)),
                  reason: '$icon',
                );
                expect(fab.hitTestable(), findsOneWidget, reason: '$icon');
              }
            },
          );
        }
      }

      testWidgets('844x390 실행 중: 가로 휴대폰은 다이얼을 왼쪽 여백 24에 둔다', (tester) async {
        await pumpInShell(
          tester,
          size: const Size(844, 390),
          textScale: 1,
          timer: running,
        );

        final dashboard = tester.getRect(find.byType(TimerDashboard));
        final dialBox = tester.getRect(find.byType(TimerDial));
        expect(dialBox.left - dashboard.left, 24);
      });

      for (final (size, textScale, inside) in const [
        (Size(844, 390), 1.0, true),
        (Size(360, 800), 2.0, true),
        (Size(360, 800), 1.0, false),
        (Size(390, 844), 1.0, false),
      ]) {
        final label =
            '${size.width.toInt()}x${size.height.toInt()} 글자 $textScale배';
        testWidgets(
          '$label 실행 중: 다이얼 한 변이 ${dialLabelsInsideBelowSide.toInt()}보다 작을 때만 숫자를 원판 안에 둔다',
          (tester) async {
            await pumpInShell(
              tester,
              size: size,
              textScale: textScale,
              timer: running,
            );

            final face = tester.getRect(dialFace());
            final painter =
                tester.widget<CustomPaint>(dialFace()).painter!
                    as TimerDialPainter;
            expect(face.width < dialLabelsInsideBelowSide, inside);
            expect(painter.layoutFor(face.width).inside, inside);
          },
        );
      }
    });

    group('하단 내비 바 셸 안의 빈 목록 안내', () {
      for (final (size, textScale) in const [
        (Size(844, 390), 1.0),
        (Size(844, 390), 1.5),
        (Size(800, 360), 1.0),
        (Size(360, 560), 1.0),
        (Size(360, 560), 1.5),
      ]) {
        final label =
            '${size.width.toInt()}x${size.height.toInt()} 글자 $textScale배';

        testWidgets('$label: 내 타이머와 친구 타이머가 없다는 안내가 넘치지 않고 화면 안에 보인다', (
          tester,
        ) async {
          await _pumpInNavShell(
            tester,
            size: size,
            textScale: textScale,
            overrides: [
              ..._timerOverrides(
                timer: null,
                history: const [],
                controller: _FakeTimerController(),
              ),
              timerRepositoryProvider.overrideWithValue(FakeTimerRepository()),
              friendsProvider.overrideWith((ref) async => const <FriendRead>[]),
            ],
          );
          // 좁은 화면의 목록은 내비 바까지 덮는 시트로 열린다
          final pageBottom = size.width < 600
              ? size.height
              : _shellPageBottom(size);

          /// [text]가 넘침 없이 굴려서라도 셸 위 화면 안에 보인다
          Future<void> expectShown(String text) async {
            expect(tester.takeException(), isNull, reason: text);
            await tester.ensureVisible(find.text(text));
            await tester.pumpAndSettle();
            expect(
              tester.getRect(find.text(text)).bottom,
              lessThanOrEqualTo(pageBottom),
              reason: text,
            );
          }

          if (size.width < 600) {
            await tester.tap(find.byTooltip('타이머 목록'));
            await tester.pumpAndSettle();
          }
          await expectShown('새 ${Terms.timer.withJosa('을', '를')} 시작해보세요');

          await tester.tap(find.text('친구 타이머'));
          await tester.pumpAndSettle();
          await expectShown('공유받은 타이머가 없습니다');
        });
      }
    });
  });

  group('타이머 목록 항목', () {
    for (final status in [TimerStatus.running, TimerStatus.paused]) {
      testWidgets('360 폭에서 ${status.name} 항목이 넘치지 않는다', (tester) async {
        final timer = makeTimer(
          id: 'timer-1',
          status: status,
        ).copyWith(title: '아주 긴 작업 이름이 들어가도 목록 항목이 넘치지 않아야 한다');

        await tester.pumpWidget(
          pumpApp(
            Scaffold(
              body: Align(
                alignment: Alignment.topLeft,
                child: SizedBox(
                  width: 360,
                  child: TimerHistoryItem(timer: timer),
                ),
              ),
            ),
            overrides: _timerOverrides(
              timer: timer,
              history: [timer],
              controller: _FakeTimerController(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.byType(TimerHistoryItem), findsOneWidget);
        expect(find.byTooltip('공유 설정'), findsOneWidget);
      });
    }

    /// 타이머 목록처럼 세로로 굴리는 목록 안 [width] 폭에 [timer] 항목 하나를 그린다
    Future<void> pumpItem(
      WidgetTester tester,
      TimerRead timer,
      double width,
    ) async {
      await tester.pumpWidget(
        pumpApp(
          Scaffold(
            body: ListView(
              children: [
                Align(
                  alignment: Alignment.topLeft,
                  child: SizedBox(
                    width: width,
                    child: TimerHistoryItem(timer: timer),
                  ),
                ),
              ],
            ),
          ),
          overrides: _timerOverrides(
            timer: null,
            history: [timer],
            controller: _FakeTimerController(),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// [a]와 [b]가 겹치는지
    bool overlaps(Rect a, Rect b) {
      final overlap = a.intersect(b);
      return overlap.width > 0 && overlap.height > 0;
    }

    const longTitle = '아주 긴 작업 이름이 들어가도 목록 항목이 넘치지 않아야 한다';
    for (final (label, timer, tooltips) in [
      (
        '실행 중',
        makeTimer(id: 'timer-1', status: TimerStatus.running),
        ['일시정지', '완료', '공유 설정'],
      ),
      (
        '일시정지',
        makeTimer(
          id: 'timer-1',
          status: TimerStatus.paused,
          allocatedDuration: 25 * 60,
          elapsedTime: 5 * 60,
        ),
        ['재개', '완료', '공유 설정'],
      ),
      (
        '시간 종료',
        makeTimer(
          id: 'timer-1',
          status: TimerStatus.paused,
          allocatedDuration: 25 * 60,
          elapsedTime: 25 * 60,
        ),
        ['5분 연장', '완료', '공유 설정'],
      ),
      (
        '완료',
        makeTimer(id: 'timer-1', status: TimerStatus.completed),
        ['공유 설정'],
      ),
      (
        '취소',
        makeTimer(id: 'timer-1', status: TimerStatus.cancelled),
        ['공유 설정'],
      ),
    ]) {
      testWidgets(
        '$label 항목은 240~600 폭에서 넘치지 않고 48 탭 영역의 버튼이 항목 안에서 서로·시간과 겹치지 않는다',
        (tester) async {
          // 버튼까지 한 줄에 두려면 여백·아이콘·제목·시간 자리 280에 버튼마다 48이 더 든다
          final oneRowWidth = 280.0 + 48 * tooltips.length;
          for (final width in {
            240.0,
            280.0,
            300.0,
            327.0,
            328.0,
            360.0,
            423.0,
            424.0,
            480.0,
            600.0,
            oneRowWidth - 1,
            oneRowWidth,
          }) {
            await pumpItem(tester, timer.copyWith(title: longTitle), width);
            final reason = '${width.toInt()} 폭';

            expect(tester.takeException(), isNull, reason: reason);
            final item = tester.getRect(find.byType(TimerHistoryItem));
            final time = tester.getRect(
              find.textContaining(RegExp(r'^\d{2}:\d{2}:\d{2}$')),
            );
            final buttons = [
              for (final tooltip in tooltips)
                tester.getRect(
                  find.ancestor(
                    of: find.byTooltip(tooltip),
                    matching: find.byType(IconButton),
                  ),
                ),
            ];
            for (final (i, button) in buttons.indexed) {
              final which = '$reason ${tooltips[i]}';
              expect(button.width, greaterThanOrEqualTo(48), reason: which);
              expect(button.height, greaterThanOrEqualTo(48), reason: which);
              expect(
                button.left,
                greaterThanOrEqualTo(item.left),
                reason: which,
              );
              expect(
                button.right,
                lessThanOrEqualTo(item.right),
                reason: which,
              );
              expect(button.top, greaterThanOrEqualTo(item.top), reason: which);
              expect(
                button.bottom,
                lessThanOrEqualTo(item.bottom),
                reason: which,
              );
              expect(overlaps(button, time), isFalse, reason: which);
              // 한 줄에 다 들어가지 않으면 시간과 버튼을 제목 아래 줄로 내린다
              if (width < oneRowWidth) {
                final title = tester.getRect(find.text(longTitle));
                expect(
                  button.top,
                  greaterThanOrEqualTo(title.bottom),
                  reason: which,
                );
                expect(
                  time.top,
                  greaterThanOrEqualTo(title.bottom),
                  reason: which,
                );
              } else {
                expect(button.top, lessThan(time.bottom), reason: which);
              }
              for (final other in buttons.skip(i + 1)) {
                expect(overlaps(button, other), isFalse, reason: which);
              }
            }
          }
        },
      );
    }

    for (final (textScale, widths) in const [
      (1.5, [240.0, 328.0, 424.0, 600.0]),
      (2.0, [240.0, 273.0, 328.0, 424.0, 600.0]),
    ]) {
      testWidgets('글자 $textScale배에서도 일시정지 항목이 넘치지 않고 48 버튼이 겹치지 않는다', (
        tester,
      ) async {
        tester.platformDispatcher.textScaleFactorTestValue = textScale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        const tooltips = ['재개', '완료', '공유 설정'];
        for (final width in widths) {
          await pumpItem(
            tester,
            makeTimer(
              id: 'timer-1',
              status: TimerStatus.paused,
              allocatedDuration: 25 * 60,
              elapsedTime: 5 * 60,
            ).copyWith(title: longTitle),
            width,
          );
          final reason = '${width.toInt()} 폭';
          expect(tester.takeException(), isNull, reason: reason);
          final item = tester.getRect(find.byType(TimerHistoryItem));
          final buttons = [
            for (final tooltip in tooltips)
              tester.getRect(
                find.ancestor(
                  of: find.byTooltip(tooltip),
                  matching: find.byType(IconButton),
                ),
              ),
          ];
          for (final (i, button) in buttons.indexed) {
            expect(button.width, greaterThanOrEqualTo(48), reason: reason);
            expect(button.right, lessThanOrEqualTo(item.right), reason: reason);
            expect(
              button.bottom,
              lessThanOrEqualTo(item.bottom),
              reason: reason,
            );
            for (final other in buttons.skip(i + 1)) {
              expect(overlaps(button, other), isFalse, reason: reason);
            }
          }
        }
      });
    }
  });

  group('공유 설정', () {
    final running = makeTimer(id: 'timer-1', status: TimerStatus.running);
    final share = find.byTooltip('공유 설정');

    Finder dashboardShare() =>
        find.descendant(of: find.byType(CurrentTaskDisplay), matching: share);
    Finder itemShare() =>
        find.descendant(of: _historyItem('timer-1'), matching: share);

    /// [finder] 버튼의 아이콘
    IconData? iconOf(WidgetTester tester, Finder finder) => tester
        .widget<Icon>(find.descendant(of: finder, matching: find.byType(Icon)))
        .icon;

    for (final level in [null, ...VisibilityLevel.$valuesDefined]) {
      testWidgets('대시보드와 타이머 목록의 공유 버튼은 공유 범위 ${level?.json} 아이콘이다', (
        tester,
      ) async {
        await _pumpTimerPage(
          tester,
          timer: running.copyWith(visibilityLevel: level),
          controller: _FakeTimerController(),
        );

        expect(dashboardShare(), findsOneWidget);
        expect(itemShare(), findsOneWidget);
        expect(iconOf(tester, dashboardShare()), visibilityLevelIcon(level));
        expect(iconOf(tester, itemShare()), visibilityLevelIcon(level));
      });
    }

    testWidgets('공유받은 타이머에는 공유 버튼이 없다', (tester) async {
      final shared = running.copyWith(isShared: true, ownerId: 'friend-1');
      final mine = makeTimer(id: 'timer-2', status: TimerStatus.completed);
      await _pumpTimerPage(
        tester,
        timer: shared,
        history: [shared, mine],
        controller: _FakeTimerController(),
      );

      expect(dashboardShare(), findsNothing);
      expect(itemShare(), findsNothing);
      // 같은 목록의 내 타이머에는 있다
      expect(
        find.descendant(of: _historyItem('timer-2'), matching: share),
        findsOneWidget,
      );
    });

    testWidgets('끝난 타이머 항목에도 공유 버튼이 있다', (tester) async {
      final completed = makeTimer(
        id: 'timer-1',
        status: TimerStatus.completed,
      ).copyWith(visibilityLevel: VisibilityLevel.public);

      await _pumpTimerPage(
        tester,
        timer: null,
        history: [completed],
        controller: _FakeTimerController(),
      );

      expect(dashboardShare(), findsNothing);
      expect(iconOf(tester, itemShare()), Icons.public);
    });

    testWidgets('대기 상태에는 작업·휴식 어느 쪽을 골라도 대시보드에 공유 버튼이 없다', (tester) async {
      await _pumpTimerPage(
        tester,
        timer: null,
        history: [makeTimer(id: 'timer-1', status: TimerStatus.completed)],
        controller: _FakeTimerController(),
      );
      final inDashboard = find.descendant(
        of: find.byType(TimerDashboard),
        matching: share,
      );

      expect(inDashboard, findsNothing);
      // 목록의 끝난 타이머에는 있다
      expect(itemShare(), findsOneWidget);

      await tester.tap(_mode('휴식'));
      await tester.pumpAndSettle();

      expect(inDashboard, findsNothing);
      expect(itemShare(), findsOneWidget);
    });

    testWidgets('휴식 중에는 대시보드에 공유 버튼이 없다', (tester) async {
      final paused = makeTimer(
        id: 'timer-1',
        status: TimerStatus.paused,
        allocatedDuration: 25 * 60,
        elapsedTime: 5 * 60,
      );
      await _pumpTimerPage(
        tester,
        timer: paused,
        controller: _FakeTimerController(),
      );
      expect(dashboardShare(), findsOneWidget);

      await tester.tap(_dashboardFabByIcon(Icons.coffee));
      await tester.pumpAndSettle();

      expect(
        find.descendant(of: find.byType(TimerDashboard), matching: share),
        findsNothing,
      );
      expect(itemShare(), findsOneWidget);
    });

    testWidgets('대시보드에서 저장하면 대시보드와 타이머 목록의 아이콘이 바뀐다', (tester) async {
      final repository = FakeTimerRepository()
        ..listActive = (() async => [running])
        ..getOne = (timerId) async =>
            running.copyWith(visibilityLevel: VisibilityLevel.friends);

      await tester.pumpWidget(
        pumpApp(
          const TimerPage(),
          overrides: [
            timerFriendActivityProvider.overrideWith(
              (ref) => const Stream<TimerWsTimerEvent>.empty(),
            ),
            timerRepositoryProvider.overrideWithValue(repository),
            timerWsClientProvider.overrideWithValue(null),
            currentUserProvider.overrideWithValue(null),
            // 목록은 공유 설정을 바꾸기 전 값을 다시 돌려준다
            timerHistoryProvider.overrideWith((ref) async => [running]),
            timerTickerProvider.overrideWith(
              (ref) => Stream.value(const Duration(minutes: 60)),
            ),
            timerControllerProvider.overrideWith(_FakeTimerController.new),
          ],
        ),
      );
      await tester.pumpAndSettle();
      expect(iconOf(tester, dashboardShare()), Icons.lock_outline);

      await tester.tap(dashboardShare());
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(RadioListTile<VisibilityLevel>, '친구 공개'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, '저장'));
      await tester.pumpAndSettle();

      expect(
        repository.visibilityUpdate,
        const VisibilityUpdate(level: VisibilityLevel.friends),
      );
      expect(find.byType(BottomSheet), findsNothing);
      expect(find.text('공유 설정을 저장했습니다'), findsOneWidget);
      expect(iconOf(tester, dashboardShare()), Icons.group_outlined);
      expect(iconOf(tester, itemShare()), Icons.group_outlined);
    });

    testWidgets('타이머 목록의 공유 버튼은 그 타이머의 공유 설정 시트를 연다', (tester) async {
      final repository = FakeTimerRepository()
        ..visibilityOf = (timerId) async =>
            makeVisibility(timerId: timerId, level: VisibilityLevel.friends);
      final completed = makeTimer(id: 'timer-2', status: TimerStatus.completed);

      await _pumpTimerPage(
        tester,
        timer: null,
        history: [completed],
        controller: _FakeTimerController(),
        overrides: [timerRepositoryProvider.overrideWithValue(repository)],
      );
      await tester.tap(
        find.descendant(of: _historyItem('timer-2'), matching: share),
      );
      await tester.pumpAndSettle();

      expect(repository.calls, ['visibility:timer-2']);
      expect(
        tester
            .widget<RadioGroup<VisibilityLevel>>(
              find.byType(RadioGroup<VisibilityLevel>),
            )
            .groupValue,
        VisibilityLevel.friends,
      );
    });
  });

  group('친구 타이머', () {
    final now = DateTime.utc(2026, 11, 9, 10);
    late DateTime clock;
    late FakeTimerRepository repository;

    setUp(() {
      clock = now;
      repository = FakeTimerRepository();
    });

    /// [ownerId]가 나에게 공유한 타이머
    TimerRead shared(
      String id,
      TimerStatus status, {
      required String ownerId,
      DateTime? startedAt,
      int elapsedTime = 0,
    }) => makeTimer(
      id: id,
      status: status,
      startedAt: startedAt,
      createdAt: startedAt,
      allocatedDuration: 25 * 60,
      elapsedTime: elapsedTime,
    ).copyWith(isShared: true, ownerId: ownerId);

    final running = shared(
      'shared-1',
      TimerStatus.running,
      ownerId: 'friend-1',
      startedAt: now.subtract(const Duration(minutes: 5)),
    ).copyWith(title: '보고서 쓰기');
    final paused = shared(
      'shared-2',
      TimerStatus.paused,
      ownerId: 'friend-2',
      startedAt: now.subtract(const Duration(hours: 1)),
      elapsedTime: 10 * 60,
    ).copyWith(todo: makeTodo().copyWith(title: '할 일 제목'));
    final completed = shared(
      'shared-3',
      TimerStatus.completed,
      ownerId: 'stranger',
      startedAt: now.subtract(const Duration(days: 1)),
      elapsedTime: 25 * 60,
    );

    Finder friendsTab() => find.text('친구 타이머');
    Finder myTab() => find.text('내 타이머');
    Finder sharedItem(String timerId) => find.byWidgetPredicate(
      (widget) => widget is SharedTimerItem && widget.timer.id == timerId,
    );
    Finder inItem(String timerId, Finder finder) =>
        find.descendant(of: sharedItem(timerId), matching: finder);

    Future<void> pump(
      WidgetTester tester, {
      Stream<TimerWsTimerEvent> friendActivity = const Stream.empty(),
    }) async {
      await _pumpTimerPage(
        tester,
        timer: null,
        history: [makeTimer(id: 'mine', status: TimerStatus.completed)],
        controller: _FakeTimerController(),
        friendActivity: friendActivity,
        overrides: [
          timerRepositoryProvider.overrideWithValue(repository),
          friendsProvider.overrideWith(
            (ref) async => [
              makeFriend('friend-1', displayName: '영희'),
              makeFriend('friend-2'),
            ],
          ),
          serverClockProvider.overrideWithValue(
            ServerClock(deviceNow: () => clock),
          ),
        ],
      );
    }

    Future<void> openFriendsTab(WidgetTester tester) async {
      await tester.tap(friendsTab());
      await tester.pumpAndSettle();
    }

    testWidgets('공유받은 타이머를 최근에 시작한 순으로 주인 이름과 함께 보기만 한다', (tester) async {
      repository.listShared = () async => [completed, paused, running];

      await pump(tester);
      expect(myTab(), findsOneWidget);
      expect(_historyItem('mine'), findsOneWidget);
      expect(repository.calls, isEmpty);

      await openFriendsTab(tester);

      expect(repository.calls, ['listShared']);
      expect(_historyItem('mine'), findsNothing);
      final items = tester.widgetList<SharedTimerItem>(
        find.byType(SharedTimerItem),
      );
      expect(items.map((item) => item.timer.id), [
        'shared-1',
        'shared-2',
        'shared-3',
      ]);
      for (final (id, title, owner, status, time) in [
        ('shared-1', '보고서 쓰기', '영희', '진행 중', '00:20:00'),
        ('shared-2', '할 일 제목', '이름 없는 친구', '일시정지', '00:15:00'),
        ('shared-3', '제목 없는 ${Terms.timer}', '다른 사용자', '완료', '00:25:00'),
      ]) {
        for (final text in [title, owner, status, time]) {
          expect(inItem(id, find.text(text)), findsOneWidget, reason: text);
        }
      }
      expect(
        find.descendant(
          of: find.byType(SharedTimerItem),
          matching: find.byType(IconButton),
        ),
        findsNothing,
      );
      expect(find.byTooltip('공유 설정'), findsNothing);

      await tester.tap(myTab());
      await tester.pumpAndSettle();

      expect(find.byType(SharedTimerItem), findsNothing);
      expect(_historyItem('mine'), findsOneWidget);
    });

    testWidgets('취소된 공유 타이머는 취소로 보인다', (tester) async {
      repository.listShared = () async => [
        shared(
          'shared-4',
          TimerStatus.cancelled,
          ownerId: 'friend-1',
          startedAt: now,
        ),
      ];

      await pump(tester);
      await openFriendsTab(tester);

      expect(inItem('shared-4', find.text('취소')), findsOneWidget);
    });

    testWidgets('실행 중인 공유 타이머는 서버 시각으로 1초마다 남은 시간을 센다', (tester) async {
      repository.listShared = () async => [running, paused];

      await pump(tester);
      await openFriendsTab(tester);
      expect(inItem('shared-1', find.text('00:20:00')), findsOneWidget);

      clock = now.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));

      expect(inItem('shared-1', find.text('00:19:59')), findsOneWidget);
      expect(inItem('shared-2', find.text('00:15:00')), findsOneWidget);
    });

    testWidgets('친구 타이머를 고를 때마다 다시 읽는다', (tester) async {
      repository.listShared = () async => [running];

      await pump(tester);
      await openFriendsTab(tester);
      await tester.tap(myTab());
      await tester.pumpAndSettle();
      await openFriendsTab(tester);

      expect(repository.calls, ['listShared', 'listShared']);
    });

    testWidgets('친구 활동 이벤트가 오면 공유받은 타이머를 다시 읽는다', (tester) async {
      final activity = StreamController<TimerWsTimerEvent>.broadcast();
      addTearDown(activity.close);
      var reads = 0;
      repository.listShared = () async {
        reads++;
        return [if (reads == 1) running else paused];
      };

      await pump(tester, friendActivity: activity.stream);
      await openFriendsTab(tester);
      expect(sharedItem('shared-1'), findsOneWidget);

      activity.add(
        TimerWsTimerEvent(
          id: 'msg-1',
          type: 'timer.updated',
          fromUser: 'friend-1',
          timestamp: now,
          payload: TimerWsEventPayload(action: 'pause', timer: running),
        ),
      );
      await tester.pump(sharedTimersRefetchDelay);
      await tester.pumpAndSettle();

      expect(reads, 2);
      expect(sharedItem('shared-1'), findsNothing);
      expect(sharedItem('shared-2'), findsOneWidget);
    });

    testWidgets('공유받은 타이머가 없으면 알린다', (tester) async {
      await pump(tester);
      await openFriendsTab(tester);

      expect(find.text('공유받은 타이머가 없습니다'), findsOneWidget);
    });

    testWidgets('공유받은 타이머를 끝내 읽지 못하면 알린다', (tester) async {
      repository.listShared = () async => throw Exception('네트워크 오류');

      await pump(tester);
      await tester.tap(friendsTab());
      await tester.pumpAndSettle();

      expect(find.text('공유받은 타이머를 불러올 수 없습니다'), findsOneWidget);
    });

    for (final size in const [Size(360, 800), Size(600, 800)]) {
      testWidgets('${size.width.toInt()} 폭에서 내 타이머와 친구 타이머 목록이 넘치지 않는다', (
        tester,
      ) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        const long = '아주 긴 작업 이름이 들어가도 목록 항목이 넘치지 않아야 한다';
        repository.listShared = () async => [
          running.copyWith(title: long),
          paused.copyWith(ownerId: 'friend-1'),
          completed,
        ];

        await pump(tester);
        if (size.width < 600) {
          await tester.tap(find.byTooltip('타이머 목록'));
          await tester.pumpAndSettle();
        }
        expect(tester.takeException(), isNull);
        expect(_historyItem('mine'), findsOneWidget);

        await openFriendsTab(tester);

        expect(tester.takeException(), isNull);
        expect(sharedItem('shared-1'), findsOneWidget);

        await tester.scrollUntilVisible(
          sharedItem('shared-3'),
          200,
          scrollable: find
              .descendant(
                of: find.byType(TimerHistoryList),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(tester.takeException(), isNull);
      });
    }
  });

  // ============================================================
  // TimerPage — 여러 활성 타이머 (갤러리와 고른 타이머)
  // ============================================================
  group('여러 타이머', () {
    final clock = DateTime.utc(2026, 11, 9, 10, 10);

    // 9:30에 만들어 10:00에 시작해 실행 중인 A(15분 남음)와 9:00에 만들어 10:05에 시작해 일시정지한 B(20분 남음)
    final runningA = makeTimer(
      id: 'a',
      status: TimerStatus.running,
      startedAt: DateTime.utc(2026, 11, 9, 10),
      createdAt: DateTime.utc(2026, 11, 9, 9, 30),
      allocatedDuration: 25 * 60,
    ).copyWith(title: 'A 작업');
    final pausedB = makeTimer(
      id: 'b',
      status: TimerStatus.paused,
      startedAt: DateTime.utc(2026, 11, 9, 10, 5),
      createdAt: DateTime.utc(2026, 11, 9, 9),
      allocatedDuration: 25 * 60,
      elapsedTime: 5 * 60,
    ).copyWith(title: 'B 작업');
    // 9:40에 만들어 9:50에 시작해 실행 중인 C(20분 남음)
    final runningC = makeTimer(
      id: 'c',
      status: TimerStatus.running,
      startedAt: DateTime.utc(2026, 11, 9, 9, 50),
      createdAt: DateTime.utc(2026, 11, 9, 9, 40),
      allocatedDuration: 40 * 60,
    ).copyWith(title: 'C 작업');

    late FakeTimerRepository repository;

    /// [timers]를 내 활성 타이머로 받아 타이머 화면을 [size]로 그린다. 타이머 목록은 [history]다
    Future<void> pumpLive(
      WidgetTester tester,
      List<TimerRead> timers, {
      Size? size,
      List<TodoRead> todos = const [],
      List<TimerRead> history = const [],
    }) async {
      if (size != null) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
      }
      repository = FakeTimerRepository()..listActive = () async => timers;
      // 명령 응답은 받은 타이머의 상태만 바꾼다
      repository.respond = (timerId, status) {
        final held = timers.where((timer) => timer.id == timerId).first;
        return held.copyWith(
          status: status,
          startedAt: status == TimerStatus.running ? clock : held.startedAt,
          updatedAt: clock,
        );
      };
      await tester.pumpWidget(
        pumpApp(
          const TimerPage(),
          overrides: [
            allTodosProvider.overrideWith((ref) async => todos),
            timerFriendActivityProvider.overrideWith(
              (ref) => const Stream<TimerWsTimerEvent>.empty(),
            ),
            timerRepositoryProvider.overrideWithValue(repository),
            timerWsClientProvider.overrideWithValue(null),
            currentUserProvider.overrideWithValue(null),
            serverClockProvider.overrideWithValue(
              ServerClock(deviceNow: () => clock),
            ),
            timerHistoryProvider.overrideWith((ref) async => history),
            timerTickerProvider.overrideWith((ref) {
              final active = ref.watch(activeTimerProvider).value;
              return Stream.value(
                active == null
                    ? Duration.zero
                    : displayRemaining(active, clock),
              );
            }),
          ],
        ),
      );
      await tester.pumpAndSettle();
    }

    ProviderContainer container(WidgetTester tester) =>
        ProviderScope.containerOf(tester.element(find.byType(TimerPage)));

    Finder gallery() => timerGallery();
    Finder page(String id) => timerPage(id);
    Finder indicator() => find.byKey(const ValueKey('timer-gallery-indicator'));
    Finder addChip() => find.widgetWithText(ActionChip, '새 타이머');
    Finder previous() => find.ancestor(
      of: find.byTooltip('이전 타이머'),
      matching: find.byType(IconButton),
    );
    Finder next() => find.ancestor(
      of: find.byTooltip('다음 타이머'),
      matching: find.byType(IconButton),
    );
    String shown(WidgetTester tester) => shownTimerPage(tester);
    Future<void> swipe(WidgetTester tester, {required bool forward}) =>
        swipeTimerGallery(tester, forward: forward);

    Finder inDashboard(Finder finder) =>
        find.descendant(of: find.byType(TimerDashboard), matching: finder);

    /// 대시보드의 타이머 제목
    Finder title(String text) => find.descendant(
      of: find.byType(CurrentTaskDisplay),
      matching: find.text(text),
    );

    /// 보이는 쪽의 다이얼
    TimerDial dial(WidgetTester tester) => tester.widget<TimerDial>(
      find.descendant(
        of: page(shown(tester)),
        matching: find.byType(TimerDial),
      ),
    );

    testWidgets('활성 타이머가 하나면 갤러리·쪽 표시·이전·다음 버튼 없이 다이얼과 새 타이머 칩만 둔다', (
      tester,
    ) async {
      await pumpLive(tester, [runningA]);

      expect(gallery(), findsNothing);
      expect(indicator(), findsNothing);
      expect(previous(), findsNothing);
      expect(next(), findsNothing);
      expect(inDashboard(find.byType(TimerDial)), findsOneWidget);
      expect(addChip(), findsOneWidget);
      expect(title('A 작업'), findsOneWidget);
    });

    testWidgets('활성 타이머가 없으면 갤러리와 새 타이머 칩이 없다', (tester) async {
      await pumpLive(tester, []);

      expect(gallery(), findsNothing);
      expect(addChip(), findsNothing);
    });

    testWidgets('둘 이상이면 만든 순으로 쪽을 두고 실행 중인 타이머의 쪽을 기본으로 보인다', (tester) async {
      await pumpLive(tester, [runningA, pausedB]);

      expect(gallery(), findsOneWidget);
      expect(indicator(), findsOneWidget);
      expect(tester.getSemantics(indicator()).label, '타이머 2/2');
      expect(addChip(), findsOneWidget);
      // B가 먼저 만들어져 첫 쪽이지만 실행 중인 A를 보인다
      expect(shown(tester), 'a');
      expect(dial(tester).remaining, const Duration(minutes: 15));
      expect(title('A 작업'), findsOneWidget);
      expect(_clockText(tester), '00:15:00');
      expect(_dashboardFabByIcon(Icons.pause), findsOneWidget);

      await swipe(tester, forward: false);
      expect(shown(tester), 'b');
      expect(tester.getSemantics(indicator()).label, '타이머 1/2');
    });

    testWidgets('실행 중인 타이머가 없으면 가장 최근에 시작한 타이머를 보인다', (tester) async {
      final pausedA = runningA.copyWith(
        status: TimerStatus.paused,
        elapsedTime: 10 * 60,
      );
      await pumpLive(tester, [pausedA, pausedB]);

      expect(shown(tester), 'b');
      expect(title('B 작업'), findsOneWidget);
    });

    testWidgets('넘기면 다이얼·시계·제목·버튼이 그 타이머를 보이고 명령도 그 타이머에 보낸다', (tester) async {
      await pumpLive(tester, [runningA, pausedB]);

      await swipe(tester, forward: false);

      expect(shown(tester), 'b');
      expect(container(tester).read(activeTimerProvider).value?.id, 'b');
      expect(title('B 작업'), findsOneWidget);
      expect(_clockText(tester), '00:20:00');
      expect(dial(tester).remaining, const Duration(minutes: 20));
      expect(_dashboardFabByIcon(Icons.play_arrow), findsOneWidget);
      expect(
        tester
            .widget<TimerShareButton>(
              find.descendant(
                of: find.byType(CurrentTaskDisplay),
                matching: find.byType(TimerShareButton),
              ),
            )
            .timer
            .id,
        'b',
      );

      await tester.tap(_dashboardFabByIcon(Icons.play_arrow));
      await tester.pumpAndSettle();

      expect(repository.calls, ['list', 'resume:b']);
      // 재개한 B가 실행 중인 채로 보인다
      expect(shown(tester), 'b');
      expect(title('B 작업'), findsOneWidget);
      expect(_dashboardFabByIcon(Icons.pause), findsOneWidget);
    });

    testWidgets('되돌아 넘기면 그 타이머로 바뀌고 끝 쪽에서는 더 넘어가지 않는다', (tester) async {
      await pumpLive(tester, [runningA, pausedB]);

      await swipe(tester, forward: false);
      expect(title('B 작업'), findsOneWidget);
      await swipe(tester, forward: false);
      expect(shown(tester), 'b');

      await swipe(tester, forward: true);
      expect(shown(tester), 'a');
      expect(title('A 작업'), findsOneWidget);
      expect(_clockText(tester), '00:15:00');
      expect(_dashboardFabByIcon(Icons.pause), findsOneWidget);
      await swipe(tester, forward: true);
      expect(shown(tester), 'a');
    });

    testWidgets('고른 타이머를 일시정지해도 대시보드는 그 타이머에 머문다', (tester) async {
      final runningB = pausedB.copyWith(
        status: TimerStatus.running,
        startedAt: DateTime.utc(2026, 11, 9, 10, 5),
        elapsedTime: 0,
      );
      await pumpLive(tester, [runningA, runningB]);
      // 둘 다 실행 중이면 가장 최근에 시작한 B가 기본이다
      expect(shown(tester), 'b');

      await tester.tap(_dashboardFabByIcon(Icons.pause));
      await tester.pumpAndSettle();

      expect(repository.calls, ['list', 'pause:b']);
      expect(shown(tester), 'b');
      expect(title('B 작업'), findsOneWidget);
      expect(_dashboardFabByIcon(Icons.play_arrow), findsOneWidget);
    });

    testWidgets('고른 타이머를 완료하면 그 타이머에 보내고 남은 하나는 갤러리 없이 보인다', (tester) async {
      await pumpLive(tester, [runningA, pausedB]);
      await swipe(tester, forward: false);

      await tester.tap(_dashboardFabByIcon(Icons.check));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, '완료'));
      await tester.pumpAndSettle();

      expect(repository.calls, ['list', 'stop:b']);
      expect(gallery(), findsNothing);
      expect(indicator(), findsNothing);
      expect(title('A 작업'), findsOneWidget);
      expect(_dashboardFabByIcon(Icons.pause), findsOneWidget);
      expect(addChip(), findsOneWidget);
    });

    testWidgets('고른 타이머가 다른 기기에서 완료되면 갤러리가 기본 타이머의 쪽으로 넘어간다', (tester) async {
      final pausedA = runningA.copyWith(
        status: TimerStatus.paused,
        elapsedTime: 10 * 60,
      );
      await pumpLive(tester, [pausedA, pausedB, runningC]);
      // 쪽은 B, A, C 순서다. 실행 중인 C에서 B로 넘긴다
      expect(shown(tester), 'c');
      await swipe(tester, forward: false);
      await swipe(tester, forward: false);
      expect(shown(tester), 'b');

      container(tester)
          .read(myActiveTimersProvider.notifier)
          .apply(
            pausedB.copyWith(status: TimerStatus.completed, updatedAt: clock),
          );
      await tester.pumpAndSettle();

      // 일시정지한 A가 더 나중에 시작했어도 실행 중인 C로 돌아간다
      expect(page('b'), findsNothing);
      expect(shown(tester), 'c');
      expect(title('C 작업'), findsOneWidget);
      expect(_clockText(tester), '00:20:00');
    });

    testWidgets('재개해 가장 최근에 시작한 타이머가 되어도 쪽 순서는 그대로다', (tester) async {
      final pausedA = runningA.copyWith(
        status: TimerStatus.paused,
        elapsedTime: 10 * 60,
      );
      await pumpLive(tester, [pausedA, pausedB]);
      await swipe(tester, forward: true);
      expect(shown(tester), 'a');
      expect(tester.getSemantics(indicator()).label, '타이머 2/2');

      await tester.tap(_dashboardFabByIcon(Icons.play_arrow));
      await tester.pumpAndSettle();

      expect(repository.calls, ['list', 'resume:a']);
      expect(
        container(
          tester,
        ).read(myActiveTimersProvider).value!.map((timer) => timer.id),
        ['a', 'b'],
      );
      expect(shown(tester), 'a');
      expect(title('A 작업'), findsOneWidget);
      expect(_dashboardFabByIcon(Icons.pause), findsOneWidget);
      expect(tester.getSemantics(indicator()).label, '타이머 2/2');

      await swipe(tester, forward: false);
      expect(shown(tester), 'b');
      expect(tester.getSemantics(indicator()).label, '타이머 1/2');
    });

    testWidgets('타이머가 늘면 끝 쪽에 붙고 줄어도 남은 쪽의 순서와 보이던 타이머의 쪽이 그대로다', (
      tester,
    ) async {
      final pausedA = runningA.copyWith(
        status: TimerStatus.paused,
        elapsedTime: 10 * 60,
      );
      await pumpLive(tester, [pausedA, pausedB, runningC]);
      // B, A, C 순서에서 실행 중인 C를 보이므로 A로 넘긴다
      expect(shown(tester), 'c');
      await swipe(tester, forward: false);
      expect(shown(tester), 'a');
      expect(tester.getSemantics(indicator()).label, '타이머 2/3');

      // 다른 기기에서 만들고 시작한 D는 끝 쪽에 붙는다
      final runningD = makeTimer(
        id: 'd',
        status: TimerStatus.running,
        startedAt: DateTime.utc(2026, 11, 9, 10, 8),
        createdAt: DateTime.utc(2026, 11, 9, 10, 8),
        allocatedDuration: 25 * 60,
      ).copyWith(title: 'D 작업', updatedAt: clock);
      final timers = container(tester).read(myActiveTimersProvider.notifier);
      timers.apply(runningD);
      // 넘기는 애니메이션 없이 다음 프레임에 A의 쪽에 있다
      await tester.pump();
      await tester.pump();
      expect(shown(tester), 'a');
      await tester.pumpAndSettle();

      expect(shown(tester), 'a');
      expect(title('A 작업'), findsOneWidget);
      expect(tester.getSemantics(indicator()).label, '타이머 2/4');

      // 앞 쪽의 B가 빠져도 A에 머물고 나머지는 C, D 순서다
      timers.apply(
        pausedB.copyWith(status: TimerStatus.completed, updatedAt: clock),
      );
      await tester.pumpAndSettle();

      expect(shown(tester), 'a');
      expect(title('A 작업'), findsOneWidget);
      expect(tester.getSemantics(indicator()).label, '타이머 1/3');
      await swipe(tester, forward: true);
      expect(shown(tester), 'c');
      await swipe(tester, forward: true);
      expect(shown(tester), 'd');
    });

    testWidgets('다른 곳에서 골라 넘어가는 중에 사용자가 넘기면 사용자가 넘긴 쪽의 타이머를 고른다', (
      tester,
    ) async {
      final pausedA = runningA.copyWith(
        status: TimerStatus.paused,
        elapsedTime: 10 * 60,
      );
      await pumpLive(tester, [pausedA, pausedB, runningC]);
      // 쪽은 B, A, C 순서다
      expect(shown(tester), 'c');

      container(tester).read(focusedTimerIdProvider.notifier).focus('b');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      final width = tester.getSize(gallery()).width;
      await tester.drag(gallery(), Offset(-width * 0.9, 0));
      await tester.pumpAndSettle();

      expect(shown(tester), 'c');
      expect(container(tester).read(activeTimerProvider).value?.id, 'c');
      expect(title('C 작업'), findsOneWidget);
    });

    testWidgets('넘겨도 각 타이머의 남은 시간은 서버 기준 진행 그대로다', (tester) async {
      await pumpLive(tester, [runningA, pausedB]);

      // 넘기는 중에는 두 쪽이 함께 보인다
      final width = tester.getSize(gallery()).width;
      final gesture = await tester.startGesture(tester.getCenter(gallery()));
      await gesture.moveBy(const Offset(20, 0));
      await gesture.moveBy(Offset(width * 0.3, 0));
      await tester.pump();
      final dials = tester
          .widgetList<TimerDial>(
            find.descendant(of: gallery(), matching: find.byType(TimerDial)),
          )
          .map((dial) => dial.remaining);
      expect(
        dials,
        unorderedEquals([
          const Duration(minutes: 15),
          const Duration(minutes: 20),
        ]),
      );
      await gesture.up();
      await tester.pumpAndSettle();
    });

    group('두 타이머의 시간이 끝나면', () {
      // 9:00과 9:10에 시작한 25분 타이머는 10:10에 둘 다 시간이 끝나 있다
      final expiredA = runningA.copyWith(
        startedAt: DateTime.utc(2026, 11, 9, 9),
      );
      final expiredB = pausedB.copyWith(
        status: TimerStatus.running,
        startedAt: DateTime.utc(2026, 11, 9, 9, 10),
        elapsedTime: 0,
      );

      testWidgets('두 쪽 모두 다이얼을 에러 색으로 보이고 가장 최근에 시작한 B를 보인다', (tester) async {
        await pumpLive(tester, [expiredA, expiredB]);

        final error = Theme.of(
          tester.element(find.byType(TimerDashboard)),
        ).colorScheme.error;
        expect(shown(tester), 'b');
        expect(dial(tester).color, error);
        expect(dial(tester).remaining, Duration.zero);
        expect(title('B 작업'), findsOneWidget);
        expect(inDashboard(find.text('시간 종료')), findsOneWidget);

        await swipe(tester, forward: true);
        expect(shown(tester), 'a');
        expect(dial(tester).color, error);
        expect(dial(tester).remaining, Duration.zero);
      });

      testWidgets('완료·연장은 고른 타이머에 보내고 휴식도 시작할 수 있다', (tester) async {
        await pumpLive(tester, [expiredA, expiredB]);
        await swipe(tester, forward: true);

        expect(_dashboardFabByIcon(Icons.coffee), findsOneWidget);
        await tester.tap(_dashboardFabByIcon(Icons.add));
        await tester.pumpAndSettle();
        expect(repository.calls.take(2), ['list', 'update:a']);
        // 연장해 다시 시작한 A는 가장 최근에 시작한 타이머지만 쪽은 그대로 둘째다
        expect(
          container(
            tester,
          ).read(myActiveTimersProvider).value!.map((timer) => timer.id),
          ['a', 'b'],
        );
        expect(shown(tester), 'a');
        expect(tester.getSemantics(indicator()).label, '타이머 2/2');

        await swipe(tester, forward: false);
        expect(shown(tester), 'b');
        await tester.tap(_dashboardFabByIcon(Icons.check));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, '완료'));
        await tester.pumpAndSettle();

        expect(repository.calls, contains('stop:b'));
        expect(repository.calls, isNot(contains('stop:a')));
      });
    });

    testWidgets('시간이 끝난 타이머와 일시정지 타이머가 있으면 휴식을 시작하고, 끝내면 고른 시간 종료 타이머로 돌아간다', (
      tester,
    ) async {
      final expiredA = runningA.copyWith(
        startedAt: DateTime.utc(2026, 11, 9, 9),
      );
      await pumpLive(tester, [expiredA, pausedB]);
      // 시간이 끝났어도 실행 중인 A가 기본이다
      expect(shown(tester), 'a');
      expect(inDashboard(find.text('시간 종료')), findsOneWidget);

      await tester.tap(_dashboardFabByIcon(Icons.coffee));
      await tester.pumpAndSettle();
      expect(inDashboard(find.text('휴식')), findsOneWidget);
      expect(gallery(), findsNothing);

      await tester.tap(_dashboardFabByIcon(Icons.stop));
      await tester.pumpAndSettle();

      expect(shown(tester), 'a');
      expect(title('A 작업'), findsOneWidget);
      expect(inDashboard(find.text('시간 종료')), findsOneWidget);
      expect(_dashboardFabByIcon(Icons.add), findsOneWidget);
      expect(repository.calls, ['list']);
    });

    testWidgets('고른 타이머의 시간이 끝났으면 5분 연장을 그 타이머에 보낸다', (tester) async {
      final expiredB = pausedB.copyWith(elapsedTime: 25 * 60);
      await pumpLive(tester, [runningA, expiredB]);
      await swipe(tester, forward: false);

      expect(inDashboard(find.text('시간 종료')), findsOneWidget);
      await tester.tap(_dashboardFabByIcon(Icons.add));
      await tester.pumpAndSettle();

      expect(repository.calls.take(2), ['list', 'update:b']);
      expect(repository.updated?.allocatedDuration, 30 * 60);
    });

    group('이전·다음 버튼과 방향키', () {
      testWidgets('넓은 화면은 이전·다음 버튼으로 넘기고 끝 쪽의 버튼은 막는다', (tester) async {
        await pumpLive(tester, [
          runningA,
          pausedB,
        ], size: const Size(1024, 800));
        expect(shown(tester), 'a');
        expect(tester.widget<IconButton>(next()).onPressed, isNull);

        await tester.tap(previous());
        await tester.pumpAndSettle();

        expect(shown(tester), 'b');
        expect(title('B 작업'), findsOneWidget);
        expect(tester.widget<IconButton>(previous()).onPressed, isNull);

        await tester.tap(next());
        await tester.pumpAndSettle();

        expect(shown(tester), 'a');
        expect(title('A 작업'), findsOneWidget);
      });

      testWidgets('좁은 휴대폰 화면에는 이전·다음 버튼이 없다', (tester) async {
        await pumpLive(tester, [runningA, pausedB], size: const Size(360, 800));

        expect(gallery(), findsOneWidget);
        expect(previous(), findsNothing);
        expect(next(), findsNothing);
      });

      testWidgets('데스크톱은 좁은 창에도 이전·다음 버튼을 둔다', (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.linux;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        await pumpLive(tester, [runningA, pausedB], size: const Size(360, 800));

        expect(previous(), findsOneWidget);
        await tester.tap(previous());
        await tester.pumpAndSettle();
        expect(shown(tester), 'b');
        debugDefaultTargetPlatformOverride = null;
      });

      testWidgets('갤러리에 초점이 있으면 왼쪽·오른쪽 방향키로 넘긴다', (tester) async {
        await pumpLive(tester, [runningA, pausedB]);
        await tester.tap(gallery());
        await tester.pumpAndSettle();

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pumpAndSettle();
        expect(shown(tester), 'b');
        expect(title('B 작업'), findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pumpAndSettle();
        expect(shown(tester), 'b');

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(shown(tester), 'a');
        expect(title('A 작업'), findsOneWidget);
      });
    });

    group('다른 곳에서 고르면 갤러리가 따라 넘어간다', () {
      testWidgets('목록에서 재개하면 그 타이머를 고르고 갤러리가 그 쪽으로 넘어간다', (tester) async {
        await pumpLive(
          tester,
          [runningA, pausedB],
          history: [pausedB, runningA],
        );
        // A를 넘겨 골라 둔다
        await swipe(tester, forward: false);
        await swipe(tester, forward: true);
        expect(shown(tester), 'a');

        await tester.tap(
          find.descendant(
            of: _historyItem('b'),
            matching: find.byTooltip('재개'),
          ),
        );
        await tester.pumpAndSettle();

        expect(repository.calls, ['list', 'resume:b']);
        expect(shown(tester), 'b');
        expect(title('B 작업'), findsOneWidget);
        expect(_dashboardFabByIcon(Icons.pause), findsOneWidget);
      });

      testWidgets('목록에서 연장하면 그 타이머를 고르고 갤러리가 그 쪽으로 넘어간다', (tester) async {
        final expiredB = pausedB.copyWith(elapsedTime: 25 * 60);
        await pumpLive(
          tester,
          [runningA, expiredB],
          history: [expiredB, runningA],
        );
        // A를 넘겨 골라 둔다
        await swipe(tester, forward: false);
        await swipe(tester, forward: true);
        expect(shown(tester), 'a');

        await tester.tap(
          find.descendant(
            of: _historyItem('b'),
            matching: find.byTooltip('5분 연장'),
          ),
        );
        await tester.pumpAndSettle();

        expect(repository.calls.take(2), ['list', 'update:b']);
        expect(shown(tester), 'b');
        expect(title('B 작업'), findsOneWidget);
      });

      testWidgets('좁은 화면의 목록 시트에서 재개해도 갤러리가 그 쪽으로 넘어간다', (tester) async {
        await pumpLive(
          tester,
          [runningA, pausedB],
          size: const Size(360, 800),
          history: [pausedB, runningA],
        );
        await swipe(tester, forward: false);
        await swipe(tester, forward: true);
        expect(shown(tester), 'a');
        await tester.tap(find.byTooltip('타이머 목록'));
        await tester.pumpAndSettle();

        await tester.tap(
          find.descendant(
            of: _historyItem('b'),
            matching: find.byTooltip('재개'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tapAt(const Offset(180, 20));
        await tester.pumpAndSettle();

        expect(repository.calls, ['list', 'resume:b']);
        expect(shown(tester), 'b');
        expect(title('B 작업'), findsOneWidget);
      });

      testWidgets('새 타이머 칩은 다른 타이머가 실행 중이어도 새 타이머 시트를 열고 시작한 타이머의 쪽으로 넘어간다', (
        tester,
      ) async {
        await pumpLive(tester, [runningA, pausedB]);
        await swipe(tester, forward: false);
        expect(shown(tester), 'b');
        repository.respond = (timerId, status) => makeTimer(
          id: 'new',
          status: status,
          startedAt: clock,
          createdAt: clock,
          allocatedDuration: 25 * 60,
        ).copyWith(title: '새 작업', updatedAt: clock);

        await tester.tap(addChip());
        await tester.pumpAndSettle();
        expect(StartSheet.sheet, findsOneWidget);
        await tester.enterText(StartSheet.titleField, '새 작업');
        await tester.startFromSheet();

        expect(repository.calls, ['list', 'create']);
        expect(shown(tester), 'new');
        expect(title('새 작업'), findsOneWidget);
        expect(tester.getSemantics(indicator()).label, '타이머 3/3');
      });
    });

    group('화면 크기', () {
      testWidgets('창 폭이 600을 넘나들어도 고른 타이머의 쪽이 그대로다', (tester) async {
        await pumpLive(tester, [runningA, pausedB], size: const Size(360, 800));
        await swipe(tester, forward: false);

        tester.view.physicalSize = const Size(1024, 800);
        await tester.pumpAndSettle();
        expect(find.byType(TimerHistoryList), findsOneWidget);
        expect(shown(tester), 'b');
        expect(title('B 작업'), findsOneWidget);

        tester.view.physicalSize = const Size(360, 800);
        await tester.pumpAndSettle();
        expect(shown(tester), 'b');
        expect(title('B 작업'), findsOneWidget);
      });

      testWidgets('좁은 화면에서 타이머가 많아도 넘치지 않고 새 타이머 칩이 화면 안에 있다', (tester) async {
        final timers = [
          for (var i = 0; i < 5; i++)
            makeTimer(
              id: 't$i',
              status: TimerStatus.paused,
              startedAt: DateTime.utc(2026, 11, 9, 10, i),
              createdAt: DateTime.utc(2026, 11, 9, 9, i),
              allocatedDuration: 25 * 60,
            ).copyWith(title: '아주 긴 작업 이름 $i번이 제목 칸에서 잘린다'),
        ];
        await pumpLive(tester, timers, size: const Size(360, 640));

        expect(tester.takeException(), isNull);
        expect(shown(tester), 't4');
        final add = tester.getRect(addChip());
        expect(add.left, greaterThanOrEqualTo(0));
        expect(add.right, lessThanOrEqualTo(360));
        for (var i = 0; i < 4; i++) {
          await swipe(tester, forward: false);
        }
        expect(shown(tester), 't0');
        expect(title('아주 긴 작업 이름 0번이 제목 칸에서 잘린다'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(addChip());
        await tester.pumpAndSettle();
        expect(StartSheet.sheet, findsOneWidget);
      });

      testWidgets('가로 휴대폰은 갤러리를 왼쪽에 두고 새 타이머 칩은 오른쪽 칸 맨 위에서 굴리지 않는다', (
        tester,
      ) async {
        await pumpLive(tester, [runningA, pausedB], size: const Size(800, 360));

        expect(tester.takeException(), isNull);
        final dashboard = tester.getRect(find.byType(TimerDashboard));
        final galleryRect = tester.getRect(gallery());
        final clockRect = tester.getRect(find.byType(DigitalClock));
        expect(galleryRect.right, lessThan(clockRect.left));
        expect(galleryRect.center.dx, lessThan(dashboard.center.dx));
        final addRect = tester.getRect(addChip());
        expect(addRect.left, greaterThan(galleryRect.right));
        expect(addRect.top, lessThan(clockRect.top));
        expect(
          find.ancestor(
            of: addChip(),
            matching: find.byType(SingleChildScrollView),
          ),
          findsNothing,
        );

        await swipe(tester, forward: false);
        expect(shown(tester), 'b');
        expect(title('B 작업'), findsOneWidget);
        expect(tester.getRect(addChip()), addRect);
      });
    });

    testWidgets('휴식 중에는 갤러리와 새 타이머 칩을 숨기고 휴식을 끝내면 다시 보인다', (tester) async {
      final pausedA = runningA.copyWith(
        status: TimerStatus.paused,
        elapsedTime: 10 * 60,
      );
      await pumpLive(tester, [pausedA, pausedB]);
      expect(gallery(), findsOneWidget);

      await tester.tap(_dashboardFabByIcon(Icons.coffee));
      await tester.pumpAndSettle();

      expect(inDashboard(find.text('휴식')), findsOneWidget);
      expect(gallery(), findsNothing);
      expect(indicator(), findsNothing);
      expect(previous(), findsNothing);
      expect(addChip(), findsNothing);

      await tester.tap(_dashboardFabByIcon(Icons.stop));
      await tester.pumpAndSettle();
      expect(gallery(), findsOneWidget);
      expect(shown(tester), 'b');
      expect(addChip(), findsOneWidget);
    });

    testWidgets('고른 타이머가 일시정지여도 다른 타이머가 실행 중이면 휴식 버튼이 없다', (tester) async {
      await pumpLive(tester, [runningA, pausedB]);
      await swipe(tester, forward: false);

      expect(_dashboardFabByIcon(Icons.play_arrow), findsOneWidget);
      expect(_dashboardFabByIcon(Icons.coffee), findsNothing);
    });
  });
}

Future<void> _pumpTimerPage(
  WidgetTester tester, {
  required TimerRead? timer,
  List<TimerRead>? history,
  required _FakeTimerController controller,
  List<TodoRead> todos = const [],
  Stream<TimerWsTimerEvent> friendActivity = const Stream.empty(),
  List<Override> overrides = const [],
  List<TimerRead>? active,
}) async {
  await tester.pumpWidget(
    pumpApp(
      const TimerPage(),
      overrides: [
        ..._timerOverrides(
          timer: timer,
          history: history ?? [?timer],
          controller: controller,
          todos: todos,
          friendActivity: friendActivity,
          active: active,
        ),
        ...overrides,
      ],
    ),
  );
  await tester.pumpAndSettle();
}

/// 앱처럼 하단 내비 바 셸([ScaffoldWithNavBar]) 안에 타이머 화면을 [size] 화면, 글자 [textScale]배로 그린다
/// 내비 셸 안 화면의 아래 끝. 높은 화면은 아래 100을 하단 바 자리로 비우고,
/// 낮은 화면(높이 500 미만)은 내비를 왼쪽에 두어 아래를 비우지 않는다
double _shellPageBottom(Size size) =>
    size.height < 500 ? size.height : size.height - 100;

Future<void> _pumpInNavShell(
  WidgetTester tester, {
  required Size size,
  double textScale = 1,
  required List<Override> overrides,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final router = GoRouter(
    routes: [
      StatefulShellRoute.indexedStack(
        builder: (context, state, shell) =>
            ScaffoldWithNavBar(navigationShell: shell),
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: '/',
                builder: (context, state) => const TimerPage(),
              ),
            ],
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    ProviderScope(
      retry: appRetry,
      overrides: overrides,
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.pumpAndSettle();
}

/// [active]를 주면 내 활성 타이머 목록은 [timer] 하나 대신 그 목록이다
List<Override> _timerOverrides({
  required TimerRead? timer,
  required List<TimerRead> history,
  required _FakeTimerController controller,
  List<TodoRead> todos = const [],
  Stream<TimerWsTimerEvent> friendActivity = const Stream.empty(),
  List<TimerRead>? active,
}) {
  return [
    // 새 타이머 시트에서 고를 할 일
    allTodosProvider.overrideWith((ref) async => todos),
    // 친구 활동 리스너가 실제 WS/auth 체인을 건드리지 않도록 테스트가 준 스트림(기본은 빈 스트림)으로 격리
    timerFriendActivityProvider.overrideWith((ref) => friendActivity),
    activeTimerProvider.overrideWithValue(AsyncData(timer)),
    timerHistoryProvider.overrideWith((ref) => Future.value(history)),
    // 다시 그려 활성 타이머가 바뀌면 남은 시간도 따라 바뀐다
    timerTickerProvider.overrideWith((ref) {
      final active = ref.watch(activeTimerProvider).value;
      return Stream.value(
        active == null
            ? Duration.zero
            : displayRemaining(active, DateTime.utc(2026, 11, 6)),
      );
    }),
    timerControllerProvider.overrideWith(() => controller),
    // 휴식은 로그인한 사용자와 내 활성 타이머 목록을 본다. 목록은 덮어쓴 활성 타이머 하나로 맞춘다
    currentUserProvider.overrideWithValue(null),
    myActiveTimersProvider.overrideWithBuild(
      (ref, _) => active ?? [?ref.watch(activeTimerProvider).value],
    ),
  ];
}

/// 확인 다이얼로그나 폼 시트
final _popups = find.byWidgetPredicate(
  (widget) => widget is AlertDialog || widget is AppFormSheet,
);

Finder _dashboardFabByIcon(IconData icon) {
  final iconInFab = find.descendant(
    of: find.byType(FloatingActionButton),
    matching: find.byIcon(icon),
  );
  return find.ancestor(
    of: iconInFab,
    matching: find.byType(FloatingActionButton),
  );
}

String? _clockText(WidgetTester tester) => tester
    .widget<Text>(
      find.descendant(
        of: find.byType(DigitalClock),
        matching: find.byType(Text),
      ),
    )
    .data;

Finder _historyItem(String timerId) => find.byWidgetPredicate(
  (widget) => widget is TimerHistoryItem && widget.timer.id == timerId,
);

/// 대기 상태의 작업·휴식 선택
Finder _modeSwitch() => find.descendant(
  of: find.byType(TimerDashboard),
  matching: find.byWidgetPredicate((widget) => widget is SegmentedButton),
);

/// 작업·휴식 선택에서 [label] 칸
Finder _mode(String label) =>
    find.descendant(of: _modeSwitch(), matching: find.text(label));

Finder _historyCompleteButton() {
  final iconInButton = find.descendant(
    of: find.byType(IconButton),
    matching: find.byIcon(Icons.check),
  );
  return find.ancestor(of: iconInButton, matching: find.byType(IconButton));
}

class _MockTodosClient extends Mock implements TodosClient {}

/// 명령 응답을 기다리는(로딩) 컨트롤러
class _LoadingTimerController extends _FakeTimerController {
  @override
  FutureOr<void> build() => Completer<void>().future;
}

class _FixedViews extends TimerViewsNotifier {
  _FixedViews(this.views);

  final Map<String, TimerRead> views;

  @override
  Map<String, TimerRead> build() => views;
}

class _FakeTimerController extends TimerController {
  bool stopCalled = false;
  String? stoppedTimerId;
  bool started = false;
  int? startedAllocatedDurationSeconds;
  String? startedTodoId;
  String? startedTitle;
  bool paused = false;
  bool resumed = false;
  Duration? extendedBy;
  String? extendedTimerId;
  List<TodoRead>? startedTodos;
  Duration? startedDuration;

  /// startTimers가 시작하지 못한 것으로 돌려줄 할 일 id
  Set<String> failedTodoIds = {};

  @override
  FutureOr<void> build() {}

  @override
  Future<List<TodoRead>> startTimers({
    required List<TodoRead> todos,
    required Duration duration,
  }) async {
    startedTodos = todos;
    startedDuration = duration;
    return [
      for (final todo in todos)
        if (failedTodoIds.contains(todo.id)) todo,
    ];
  }

  @override
  Future<void> stopTimer({String? timerId}) async {
    stopCalled = true;
    stoppedTimerId = timerId;
  }

  @override
  Future<void> pauseTimer({String? timerId}) async => paused = true;

  @override
  Future<void> resumeTimer({String? timerId}) async => resumed = true;

  @override
  Future<void> extendTimer({String? timerId, required Duration by}) async {
    extendedTimerId = timerId;
    extendedBy = by;
  }

  @override
  Future<void> startTimer({
    String? relatedTodoId,
    String? title,
    String? scheduleId,
    int? allocatedDurationSeconds,
  }) async {
    started = true;
    startedAllocatedDurationSeconds = allocatedDurationSeconds;
    startedTodoId = relatedTodoId;
    startedTitle = title;
  }
}

/// 시작 요청을 기록하고 실패하는 컨트롤러
class _FailingStartController extends _FakeTimerController {
  @override
  Future<void> startTimer({
    String? relatedTodoId,
    String? title,
    String? scheduleId,
    int? allocatedDurationSeconds,
  }) async {
    await super.startTimer(
      relatedTodoId: relatedTodoId,
      title: title,
      scheduleId: scheduleId,
      allocatedDurationSeconds: allocatedDurationSeconds,
    );
    throw Exception('서버 오류');
  }
}
