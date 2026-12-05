import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:momeet/core/analytics/analytics_consent.dart';
import 'package:momeet/core/config/legal_links.dart';
import 'package:momeet/core/providers/browser_provider.dart';
import 'package:momeet/core/providers/my_profile_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:momeet/shared/providers/api_providers.dart';
import 'package:momeet/features/auth/presentation/widgets/consent_notice_dialog.dart';
import 'package:momeet/features/mypage/presentation/widgets/account_deletion_dialog.dart';
import 'package:momeet/features/mypage/presentation/widgets/settings_section.dart';

import '../../../../helpers/fake_rest_clients.dart';
import '../../../../helpers/auth_harness.dart';
import '../../../../helpers/pump_app.dart';

const _analytics = '사용성 분석 허용';

void main() {
  late AuthTestHarness harness;
  late FakeUsersClient users;
  late List<Uri> opened;

  setUpAll(() async {
    await initializeDateFormatting('ko');
  });

  setUp(() async {
    harness = await AuthTestHarness.create();
    users = FakeUsersClient(consentRequired: false);
    opened = [];
    harness.redirect = (url) async => opened.add(url);
  });

  Future<void> pumpSettings(
    WidgetTester tester,
    AnalyticsConsentBridge bridge, {
    bool web = true,
  }) async {
    await tester.pumpWidget(
      pumpApp(
        Scaffold(
          body: SingleChildScrollView(child: SettingsSection(onSignOut: () {})),
        ),
        overrides: [
          ...harness.overrides,
          isWebProvider.overrideWithValue(web),
          appOriginProvider.overrideWithValue('https://app.example.com'),
          analyticsConsentBridgeProvider.overrideWithValue(bridge),
          usersApiProvider.overrideWithValue(users),
          openLinkProvider.overrideWithValue((url) async => opened.add(url)),
        ],
      ),
    );
    // 마이페이지가 열릴 때는 앱이 이미 회원 프로필을 듣고 있다(라우터의 약관 확인)
    ProviderScope.containerOf(
      tester.element(find.byType(SettingsSection)),
    ).listen(myProfileProvider, (_, _) {});
    await tester.pumpAndSettle();
  }

  bool switchOn(WidgetTester tester) => tester
      .widget<SwitchListTile>(find.widgetWithText(SwitchListTile, _analytics))
      .value;

  Future<void> tapText(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('비밀번호 변경은 새 비밀번호 입력 전에 메일 본인 확인 화면으로 현재 탭을 보낸다', (tester) async {
    await pumpSettings(tester, InMemoryAnalyticsConsentBridge());
    await tapText(tester, '비밀번호 변경');
    expect(opened, [Uri.parse('https://app.example.com/account/recovery')]);
  });

  testWidgets('2차 인증은 마치면 마이페이지로 돌아올 주소를 붙여 2차 인증 화면으로 현재 탭을 보낸다', (
    tester,
  ) async {
    await pumpSettings(tester, InMemoryAnalyticsConsentBridge());
    await tapText(tester, '2차 인증');
    expect(opened, [
      Uri.parse(
        'https://app.example.com/account/two-factor?return_to=https%3A%2F%2Fapp.example.com%2F%23%2Fmypage',
      ),
    ]);
  });

  testWidgets('연결된 앱은 마치면 마이페이지로 돌아올 주소를 붙여 연결된 앱 화면으로 현재 탭을 보낸다', (
    tester,
  ) async {
    await pumpSettings(tester, InMemoryAnalyticsConsentBridge());
    await tapText(tester, '연결된 앱');
    expect(opened.single.path, '/account/connected-apps');
    expect(
      opened.single.queryParameters['return_to'],
      'https://app.example.com/#/mypage',
    );
  });

  testWidgets(
    '계정 화면으로 가는 줄은 다크 모드·타임존 뒤, 사용성 분석 앞에 비밀번호 변경, 2차 인증, 연결된 앱 차례로 놓인다',
    (tester) async {
      await pumpSettings(tester, InMemoryAnalyticsConsentBridge());

      final tops = [
        '타임존 설정',
        '비밀번호 변경',
        '2차 인증',
        '연결된 앱',
        _analytics,
      ].map((text) => tester.getTopLeft(find.text(text)).dy).toList();

      expect(tops, [...tops]..sort());
    },
  );

  testWidgets('웹이 아니면 계정 화면으로 가는 줄을 두지 않는다', (tester) async {
    await pumpSettings(tester, InMemoryAnalyticsConsentBridge(), web: false);

    expect(find.text('비밀번호 변경'), findsNothing);
    expect(find.text('2차 인증'), findsNothing);
    expect(find.text('연결된 앱'), findsNothing);
  });

  testWidgets('연결된 앱 화면을 열지 못하면 알린다', (tester) async {
    harness.redirect = (url) async => throw StateError('막힘');
    await pumpSettings(tester, InMemoryAnalyticsConsentBridge());

    await tapText(tester, '연결된 앱');

    expect(find.text('연결된 앱 화면을 열지 못했습니다'), findsOneWidget);
  });

  group('사용성 분석 허용', () {
    for (final (stored, on) in [
      (AnalyticsConsent.granted, true),
      (AnalyticsConsent.denied, false),
      (null, false),
    ]) {
      testWidgets('저장된 값이 $stored이면 ${on ? '켜져' : '꺼져'} 있다', (tester) async {
        await pumpSettings(tester, InMemoryAnalyticsConsentBridge(stored));
        expect(switchOn(tester), on);
      });
    }

    testWidgets('무엇을 누구에게 보내는지 한 줄로 적는다', (tester) async {
      await pumpSettings(tester, InMemoryAnalyticsConsentBridge());

      expect(
        find.text('화면 개선을 위해 화면 이용 기록을 Microsoft Clarity(미국)로 보냅니다'),
        findsOneWidget,
      );
    });

    testWidgets('켜고 끄면 지금 약관 버전의 동의를 그 값과 함께 계정에 다시 보내고 이 브라우저에도 둔다', (
      tester,
    ) async {
      final bridge = InMemoryAnalyticsConsentBridge();
      await pumpSettings(tester, bridge);

      await tapText(tester, _analytics);
      expect(users.agreed.last.analytics, isTrue);
      expect(users.agreed.last.version, testConsentVersion);
      expect(users.profile.analyticsConsent, isTrue);
      expect(bridge.current, AnalyticsConsent.granted);
      expect(switchOn(tester), isTrue);

      await tapText(tester, _analytics);
      expect(users.agreed.last.analytics, isFalse);
      expect(bridge.current, AnalyticsConsent.denied);
      expect(switchOn(tester), isFalse);
      expect(users.agreed, hasLength(2), reason: '따로 부르는 요청은 없다');
    });

    testWidgets('계정에 저장하지 못하면 알리고 이 브라우저 값은 그대로다', (tester) async {
      final bridge = InMemoryAnalyticsConsentBridge(AnalyticsConsent.denied);
      await pumpSettings(tester, bridge);
      users.consentError = Exception('끊김');

      await tapText(tester, _analytics);

      expect(find.text('사용성 분석 설정을 저장하지 못했습니다'), findsOneWidget);
      expect(bridge.current, AnalyticsConsent.denied);
      expect(switchOn(tester), isFalse);
    });

    testWidgets('앱 밖(동의 배너)에서 바꾼 값을 따라간다', (tester) async {
      final bridge = InMemoryAnalyticsConsentBridge();
      await pumpSettings(tester, bridge);

      bridge.update(AnalyticsConsent.granted);
      await tester.pumpAndSettle();
      expect(switchOn(tester), isTrue);

      bridge.update(AnalyticsConsent.denied);
      await tester.pumpAndSettle();
      expect(switchOn(tester), isFalse);
    });
  });

  testWidgets('이용약관과 개인정보처리방침, 개인정보 보호 조치 안내를 연다', (tester) async {
    await pumpSettings(tester, InMemoryAnalyticsConsentBridge());

    await tapText(tester, '이용약관');
    await tapText(tester, '개인정보처리방침');
    await tapText(tester, '개인정보 보호 조치 안내');

    expect(opened, [LegalLinks.terms, LegalLinks.privacy, LegalLinks.trust]);
  });

  group('약관 예고', () {
    testWidgets('예고가 없으면 줄이 없다', (tester) async {
      await pumpSettings(tester, InMemoryAnalyticsConsentBridge());

      expect(find.textContaining('약관이 바뀝니다'), findsNothing);
      expect(find.textContaining('바뀌는 약관'), findsNothing);
    });

    testWidgets('시행 전이면 바뀌는 날을 적고, 누르면 예고 창을 연다', (tester) async {
      users.profile = users.profile.copyWith(
        consentNotice: makeConsentNotice(message: '개인정보 보관 기간이 바뀝니다'),
      );
      await pumpSettings(tester, InMemoryAnalyticsConsentBridge());

      await tapText(tester, '6월 1일부터 바뀌는 약관');

      expect(find.byType(ConsentNoticeDialog), findsOneWidget);
      expect(find.text('6월 1일부터 약관이 바뀝니다'), findsOneWidget);
    });

    testWidgets('이미 확인했어도 줄은 남고, 시행했으면 바뀐 약관이라고 적는다', (tester) async {
      users.profile = users.profile.copyWith(
        consentNotice: makeConsentNotice(
          inEffect: true,
          seenAt: DateTime.utc(2099),
        ),
      );
      await pumpSettings(tester, InMemoryAnalyticsConsentBridge());

      expect(find.text('6월 1일부터 바뀐 약관'), findsOneWidget);
    });
  });

  testWidgets('맨 아래 회원 탈퇴를 누르면 탈퇴 확인을 연다', (tester) async {
    await pumpSettings(tester, InMemoryAnalyticsConsentBridge());

    await tapText(tester, '회원 탈퇴');

    expect(find.byType(AccountDeletionDialog), findsOneWidget);
  });
}
