import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momeet/core/providers/retry_policy.dart';
import 'package:momeet/core/push/push_browser.dart';
import 'package:momeet/core/push/push_notifications_provider.dart';
import 'package:momeet/features/timer/presentation/providers/timer_providers.dart';
import 'package:momeet/features/timer/presentation/utils/timer_actions.dart';
import 'package:momeet/features/todo/presentation/providers/timer_providers.dart';
import 'package:momeet/features/todo/presentation/providers/todo_provider.dart';
import 'package:momeet/features/todo/presentation/widgets/todo_tree/todo_timer_start_button.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:momeet/shared/providers/api_providers.dart';
import 'package:momeet/shared/ui/ui.dart';
import 'package:timezone/data/latest.dart' as tz;

import '../../helpers/auth_harness.dart';
import '../../helpers/fake_push.dart';
import '../../helpers/fake_rest_clients.dart';
import '../../helpers/large_text.dart';
import '../../helpers/start_timer_sheet_driver.dart';
import '../../helpers/timer_fixtures.dart';

final _prompt = find.text('타이머가 끝나면 알려 드릴까요?');
final _install = find.text('홈 화면에 추가하면 알림을 받을 수 있어요');
final _accept = find.text('알림 받기');
final _later = find.text('나중에');

void main() {
  late AuthTestHarness harness;
  late PushFakes push;

  /// 설정하면 타이머 시작이 이 오류로 실패한다
  Object? startError;

  setUpAll(tz.initializeTimeZones);

  setUp(() async {
    harness = await AuthTestHarness.create();
    await harness.prefs.setString('user_timezone', 'Asia/Seoul');
    push = PushFakes();
    startError = null;
  });

  /// 앱을 열고 구독을 맞출 때까지 기다린다. 화면에는 타이머 화면의 시작 버튼과 할 일의 시작 버튼이 있다
  Future<void> openApp(WidgetTester tester) async {
    final todo = makeTodo(id: 'todo-1');
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: Column(
              children: [
                Consumer(
                  builder: (context, ref, _) => TextButton(
                    onPressed: () => startTimerFromSheet(
                      context,
                      ref,
                      initialDuration: defaultFocusDuration,
                    ),
                    child: const Text('새 작업'),
                  ),
                ),
                TodoTimerStartButton(todo: todo),
              ],
            ),
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        retry: appRetry,
        overrides: [
          ...harness.overrides,
          ...push.overrides,
          usersApiProvider.overrideWithValue(
            FakeUsersClient(consentRequired: false),
          ),
          timerControllerProvider.overrideWith(
            () => _TimerController(() => startError),
          ),
          activeTimerStreamProvider.overrideWith((ref) => Stream.value({})),
          allTodosProvider.overrideWith((ref) async => [todo]),
        ],
        child: Consumer(
          builder: (context, ref, child) {
            ref.listen(pushNotificationsProvider, (_, _) {});
            return child!;
          },
          child: MaterialApp.router(
            routerConfig: router,
            theme: AppTheme.light(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> startTimer(WidgetTester tester, {bool fromTodo = false}) async {
    await tester.tap(fromTodo ? find.byTooltip('타이머 시작') : find.text('새 작업'));
    await tester.pumpAndSettle();
    await tester.startFromSheet();
  }

  PushStatus status(WidgetTester tester) => ProviderScope.containerOf(
    tester.element(find.text('새 작업')),
  ).read(pushNotificationsProvider);

  group('띄우는 때', () {
    for (final (name, fromTodo) in [('타이머 화면', false), ('할 일', true)]) {
      testWidgets('$name에서 타이머를 시작하면 종료 알림을 받을지 묻고, 아직 권한은 묻지 않는다', (
        tester,
      ) async {
        await openApp(tester);
        expect(_prompt, findsNothing);

        await startTimer(tester, fromTodo: fromTodo);

        expect(_prompt, findsOneWidget);
        expect(find.text('앱을 닫아도 종료 알림을 받을 수 있어요.'), findsOneWidget);
        expect(push.calls, ['GET 설정']);
      });

      testWidgets('$name에서 타이머를 시작하지 못하면 묻지 않고, 다음에 시작하면 묻는다', (tester) async {
        startError = Exception('서버 오류');
        await openApp(tester);
        await startTimer(tester, fromTodo: fromTodo);
        expect(_prompt, findsNothing);

        startError = null;
        await startTimer(tester, fromTodo: fromTodo);

        expect(_prompt, findsOneWidget);
      });
    }

    for (final (name, arrange) in <(String, FutureOr<void> Function())>[
      (
        '서버가 푸시를 껐으면',
        () => push.client.config = const PushConfigRead(
          enabled: false,
          vapidPublicKey: null,
        ),
      ),
      ('브라우저가 푸시를 지원하지 않으면', () => push.browser.isSupported = false),
      ('권한이 거부돼 있으면', () => push.browser.permission = PushPermission.denied),
      ('이미 켜져 있으면', () => push.browser.permission = PushPermission.granted),
      (
        '권한은 있지만 등록하지 못했으면',
        () {
          push.browser.permission = PushPermission.granted;
          push.client.putError = httpError('/v1/push/subscriptions', 500);
        },
      ),
      ('게스트면', () => harness.stubGuestSession()),
    ]) {
      testWidgets('$name 타이머를 시작해도 묻지 않는다', (tester) async {
        await tester.runAsync(() async => arrange());
        await openApp(tester);

        await startTimer(tester);

        expect(find.text('타이머를 시작했습니다'), findsOneWidget);
        expect(_prompt, findsNothing);
        expect(_install, findsNothing);
      });
    }
  });

  group('알림 받기', () {
    testWidgets('누르면 권한을 묻고 구독해 등록한 뒤, 시트를 닫고 켰다고 몇 초 동안 알린다', (tester) async {
      await openApp(tester);
      await startTimer(tester);
      push.calls.clear();

      await tester.tap(_accept);
      await tester.pumpAndSettle();

      expect(push.calls, [
        '권한 묻기',
        '구독 $testServerKey',
        'PUT https://push.example.com/new',
      ]);
      expect(_prompt, findsNothing);
      expect(find.widgetWithText(SnackBar, '알림을 켰어요.'), findsOneWidget);

      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('등록하지 못하면 시트를 닫고 못 켰다고 몇 초 동안 알린다', (tester) async {
      push.client.putError = httpError('/v1/push/subscriptions', 500);
      await openApp(tester);
      await startTimer(tester);

      await tester.tap(_accept);
      await tester.pumpAndSettle();

      expect(_prompt, findsNothing);
      expect(
        find.widgetWithText(SnackBar, '알림을 켜지 못했어요. 다시 시도해 주세요.'),
        findsOneWidget,
      );

      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
    });

    for (final (name, answer, next) in [
      ('거부하면', PushPermission.denied, PushStatus.denied),
      ('고르지 않고 닫으면', PushPermission.undecided, PushStatus.off),
    ]) {
      testWidgets('브라우저가 물은 권한을 $name 알림 없이 시트만 닫고, 다음에 시작해도 묻지 않는다', (
        tester,
      ) async {
        push.browser.answer = answer;
        await openApp(tester);
        await startTimer(tester);
        push.calls.clear();

        await tester.tap(_accept);
        await tester.pumpAndSettle();

        expect(push.calls, ['권한 묻기']);
        expect(status(tester), next);
        expect(_prompt, findsNothing);
        expect(find.textContaining('알림을 켜'), findsNothing);

        await startTimer(tester);
        expect(_prompt, findsNothing);
      });
    }

    testWidgets('등록이 끝날 때까지 두 버튼을 막아 두 번 눌러도 한 번만 묻는다', (tester) async {
      final gate = Completer<void>();
      push.client.putGate = gate.future;
      await openApp(tester);
      await startTimer(tester);

      await tester.tap(_accept);
      await tester.pump();
      expect(_accept, findsNothing);
      await tester.tap(find.byType(CircularProgressIndicator));
      await tester.tap(_later);
      await tester.pump();
      expect(_prompt, findsOneWidget);

      gate.complete();
      await tester.pumpAndSettle();
      expect(push.calls.where((call) => call == '권한 묻기'), hasLength(1));
      expect(status(tester), PushStatus.on);
    });

    testWidgets('등록하는 사이 시트를 밀어 닫아도 켰다고 알린다', (tester) async {
      final gate = Completer<void>();
      push.client.putGate = gate.future;
      await openApp(tester);
      await startTimer(tester);
      await tester.tap(_accept);
      await tester.pump();

      await tester.tapAt(const Offset(10, 10));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(_prompt, findsNothing);

      gate.complete();
      await tester.pumpAndSettle();
      expect(find.widgetWithText(SnackBar, '알림을 켰어요.'), findsOneWidget);
    });
  });

  group('나중에', () {
    testWidgets('누르면 권한을 묻지 않고 닫고, 다시 시작하거나 앱을 다시 열어도 묻지 않는다', (tester) async {
      await openApp(tester);
      await startTimer(tester);

      await tester.tap(_later);
      await tester.pumpAndSettle();
      expect(_prompt, findsNothing);

      await startTimer(tester);
      expect(_prompt, findsNothing);

      await openApp(tester);
      await startTimer(tester);
      expect(_prompt, findsNothing);
      expect(push.calls, ['GET 설정', 'GET 설정']);
    });

    testWidgets('시트를 바깥을 눌러 닫아도 다시 묻지 않는다', (tester) async {
      await openApp(tester);
      await startTimer(tester);

      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      await startTimer(tester);

      expect(_prompt, findsNothing);
    });
  });

  testWidgets('iOS 탭이면 홈 화면에 추가하는 방법만 한 번 알리고 권한은 묻지 않는다', (tester) async {
    push.browser
      ..isSupported = false
      ..needsInstall = true;
    await openApp(tester);
    await startTimer(tester);

    expect(_install, findsOneWidget);
    expect(find.text("공유 버튼을 누르고 '홈 화면에 추가'를 선택해 주세요."), findsOneWidget);
    expect(_accept, findsNothing);

    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
    expect(_install, findsNothing);

    await startTimer(tester);
    expect(_install, findsNothing);
    expect(push.calls, ['GET 설정']);
  });

  for (final needsInstall in [false, true]) {
    testWidgets(
      '가장 좁은 폰에서 글자를 2배로 키워도 ${needsInstall ? '홈 화면 추가 안내' : '종료 알림 시트'}의 글과 버튼이 잘리지 않는다',
      (tester) async {
        push.browser.needsInstall = needsInstall;
        await openApp(tester);
        await startTimer(tester);

        await useLargeTextOnSmallPhone(tester);

        for (final text in [
          if (needsInstall) ...[
            _install,
            find.text('확인'),
          ] else ...[
            _prompt,
            _later,
            _accept,
          ],
        ]) {
          expectWholeText(tester, text);
          await tester.ensureVisible(text);
        }
      },
    );
  }
}

/// 요청을 보내지 않고 바로 시작하는 [TimerController]. [error]가 오류를 주면 시작이 그 오류로 실패한다
class _TimerController extends TimerController {
  _TimerController(this.error);

  final Object? Function() error;

  @override
  Future<void> startTimer({
    String? relatedTodoId,
    String? title,
    String? scheduleId,
    int? allocatedDurationSeconds,
  }) async {
    if (error() case final error?) throw error;
  }
}
