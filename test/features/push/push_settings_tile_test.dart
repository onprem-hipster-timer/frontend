import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momeet/core/push/push_browser.dart';
import 'package:momeet/features/mypage/presentation/widgets/settings_section.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:momeet/shared/providers/api_providers.dart';
import 'package:timezone/data/latest.dart' as tz;

import '../../helpers/auth_harness.dart';
import '../../helpers/fake_push.dart';
import '../../helpers/fake_rest_clients.dart';
import '../../helpers/pump_app.dart';

final _row = find.widgetWithText(ListTile, '알림');
final _enable = find.text('알림 켜기');
final _sendTest = find.text('시험 알림 보내기');

void main() {
  late AuthTestHarness harness;
  late PushFakes push;

  setUpAll(tz.initializeTimeZones);

  setUp(() async {
    harness = await AuthTestHarness.create();
    await harness.prefs.setString('user_timezone', 'Asia/Seoul');
    push = PushFakes();
  });

  Future<void> openSettings(WidgetTester tester) async {
    await tester.pumpWidget(
      pumpApp(
        Scaffold(
          body: SingleChildScrollView(child: SettingsSection(onSignOut: () {})),
        ),
        overrides: [
          ...harness.overrides,
          ...push.overrides,
          usersApiProvider.overrideWithValue(
            FakeUsersClient(consentRequired: false),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder inRow(String text) =>
      find.descendant(of: _row, matching: find.text(text));

  /// [text] 알림이 떴다가 몇 초 뒤 저절로 닫힌다
  Future<void> expectBriefNotice(WidgetTester tester, String text) async {
    expect(find.widgetWithText(SnackBar, text), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  }

  group('알림 줄을 두지 않는다', () {
    for (final (name, arrange) in <(String, FutureOr<void> Function())>[
      (
        '서버가 푸시를 껐으면',
        () => push.client.config = const PushConfigRead(
          enabled: false,
          vapidPublicKey: null,
        ),
      ),
      (
        '서버 설정을 받지 못했으면',
        () => push.client.configError = httpError('/v1/push/config', 500),
      ),
      ('브라우저가 푸시를 지원하지 않으면', () => push.browser.isSupported = false),
      ('게스트면', () => harness.stubGuestSession()),
    ]) {
      testWidgets(name, (tester) async {
        await tester.runAsync(() async => arrange());

        await openSettings(tester);

        expect(find.text('타임존 설정'), findsOneWidget);
        expect(_row, findsNothing);
      });
    }
  });

  testWidgets('켤 수 있으면 꺼짐과 켜기 버튼을 보이고, 켜면 켜짐과 시험 알림 버튼으로 바뀐다', (tester) async {
    await openSettings(tester);
    expect(inRow('꺼짐'), findsOneWidget);
    expect(_sendTest, findsNothing);
    push.calls.clear();

    await tester.ensureVisible(_enable);
    await tester.tap(_enable);
    await tester.pumpAndSettle();

    expect(push.calls, [
      '권한 묻기',
      '구독 $testServerKey',
      'PUT https://push.example.com/new',
    ]);
    expect(inRow('켜짐'), findsOneWidget);
    expect(_enable, findsNothing);
    expect(_sendTest, findsOneWidget);
    await expectBriefNotice(tester, '알림을 켰어요.');
  });

  testWidgets('켜지 못하면 잠깐 알리고 꺼짐으로 남고, 다시 누르면 켠다', (tester) async {
    push.client.putError = httpError('/v1/push/subscriptions', 500);
    await openSettings(tester);

    await tester.tap(_enable);
    await tester.pumpAndSettle();
    expect(inRow('꺼짐'), findsOneWidget);
    await expectBriefNotice(tester, '알림을 켜지 못했어요. 다시 시도해 주세요.');

    push.client.putError = null;
    await tester.tap(_enable);
    await tester.pumpAndSettle();
    expect(inRow('켜짐'), findsOneWidget);
  });

  testWidgets('브라우저가 물은 권한을 거부하면 브라우저 설정에서 켜는 방법으로 바뀐다', (tester) async {
    push.browser.answer = PushPermission.denied;
    await openSettings(tester);

    await tester.tap(_enable);
    await tester.pumpAndSettle();

    expect(inRow('알림이 꺼져 있어요'), findsOneWidget);
    expect(inRow('브라우저 설정에서 이 사이트의 알림을 허용해 주세요.'), findsOneWidget);
    expect(_enable, findsNothing);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('이미 거부돼 있으면 버튼 없이 브라우저 설정에서 켜는 방법을 보인다', (tester) async {
    push.browser.permission = PushPermission.denied;

    await openSettings(tester);

    expect(inRow('알림이 꺼져 있어요'), findsOneWidget);
    expect(_enable, findsNothing);
    expect(_sendTest, findsNothing);
  });

  testWidgets('iOS 탭이면 버튼 없이 꺼짐과 홈 화면에 추가하는 방법을 보인다', (tester) async {
    push.browser
      ..isSupported = false
      ..needsInstall = true;

    await openSettings(tester);

    expect(inRow('꺼짐'), findsOneWidget);
    expect(inRow('홈 화면에 추가하면 알림을 받을 수 있어요'), findsOneWidget);
    expect(inRow("공유 버튼을 누르고 '홈 화면에 추가'를 선택해 주세요."), findsOneWidget);
    expect(_enable, findsNothing);
  });

  group('시험 알림', () {
    setUp(() => push.browser.permission = PushPermission.granted);

    testWidgets('누르면 답이 올 때까지 버튼을 막고, 받은 기기가 있으면 보냈다고 잠깐 알린다', (tester) async {
      final gate = Completer<void>();
      push.client.testGate = gate.future;
      await openSettings(tester);

      await tester.tap(_sendTest);
      await tester.pump();
      await tester.tap(_sendTest);
      await tester.pump();
      gate.complete();
      await tester.pumpAndSettle();

      expect(push.calls.where((call) => call == 'POST 시험'), hasLength(1));
      await expectBriefNotice(tester, '시험 알림을 보냈어요.');
    });

    for (final (name, arrange) in <(String, void Function())>[
      (
        '받은 기기가 없으면',
        () => push.client.testOutcomes = [PushTestResultOutcome.gone],
      ),
      ('등록한 기기가 없으면', () => push.client.testOutcomes = []),
      (
        '서버에 닿지 않으면',
        () => push.client.testError = DioException.connectionError(
          requestOptions: RequestOptions(),
          reason: 'offline',
        ),
      ),
    ]) {
      testWidgets('$name 못 보냈다고 잠깐 알리고, 다시 누르면 다시 보낸다', (tester) async {
        arrange();
        await openSettings(tester);

        await tester.tap(_sendTest);
        await tester.pumpAndSettle();
        await expectBriefNotice(tester, '시험 알림을 보내지 못했어요. 다시 시도해 주세요.');

        push.client
          ..testOutcomes = [PushTestResultOutcome.ok]
          ..testError = null;
        await tester.tap(_sendTest);
        await tester.pumpAndSettle();
        expect(find.text('시험 알림을 보냈어요.'), findsOneWidget);
      });
    }
  });
}
