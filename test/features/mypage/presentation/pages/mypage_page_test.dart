import 'package:momeet/core/providers/retry_policy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:go_router/go_router.dart';
import 'package:momeet/app_route.dart';
import 'package:momeet/features/mypage/mypage.dart';
import 'package:momeet/shared/widgets/error_banner.dart';

import '../../../../helpers/auth_harness.dart';

// ============================================================
// 테스트 헬퍼
// ============================================================

Widget buildMyPage(AuthTestHarness harness) {
  return ProviderScope(
    retry: appRetry,
    overrides: harness.overrides,
    child: const MaterialApp(home: MyPage()),
  );
}

Future<void> scrollToLogoutButton(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.text('로그아웃'),
    300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

/// 목록을 맨 위의 오류 배너 자리까지 굴린다
Future<void> scrollToTop(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.byType(ErrorBanner),
    -300,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

void main() {
  late AuthTestHarness harness;

  setUpAll(() async {
    await initializeDateFormatting('ko');
  });

  setUp(() async {
    harness = await AuthTestHarness.create();
  });

  // ============================================================
  // 프로필 섹션 UI
  // ============================================================
  group('프로필 섹션', () {
    testWidgets('앱바에 마이페이지 타이틀이 표시된다', (tester) async {
      await tester.pumpWidget(buildMyPage(harness));
      await tester.pumpAndSettle();

      expect(find.text('마이페이지'), findsOneWidget);
    });

    testWidgets('사용자 이메일이 표시된다', (tester) async {
      await tester.pumpWidget(buildMyPage(harness));
      await tester.pumpAndSettle();

      expect(find.text('user@example.com'), findsOneWidget);
    });

    testWidgets('프로필 아이콘이 표시된다', (tester) async {
      await tester.pumpWidget(buildMyPage(harness));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.person), findsOneWidget);
    });

    testWidgets('세션이 없으면 사용자 정보 없음이 표시된다', (tester) async {
      harness = await AuthTestHarness.create(authenticated: false);

      await tester.pumpWidget(buildMyPage(harness));
      await tester.pumpAndSettle();

      expect(find.text('user@example.com'), findsNothing);
    });
  });

  // ============================================================
  // 설정 섹션 UI
  // ============================================================
  group('설정 섹션', () {
    testWidgets('설정 섹션 타이틀이 표시된다', (tester) async {
      await tester.pumpWidget(buildMyPage(harness));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('설정'),
        300,
        scrollable: find.byType(Scrollable).first,
      );

      expect(find.text('설정'), findsOneWidget);
    });

    testWidgets('다크 모드 토글이 표시된다', (tester) async {
      await tester.pumpWidget(buildMyPage(harness));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('다크 모드'),
        300,
        scrollable: find.byType(Scrollable).first,
      );

      expect(find.text('다크 모드'), findsOneWidget);
      expect(find.byIcon(Icons.dark_mode), findsOneWidget);
    });

    testWidgets('타임존 설정 항목이 표시된다', (tester) async {
      await tester.pumpWidget(buildMyPage(harness));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('타임존 설정'),
        300,
        scrollable: find.byType(Scrollable).first,
      );

      expect(find.text('타임존 설정'), findsOneWidget);
      expect(find.byIcon(Icons.language), findsOneWidget);
    });

    testWidgets('로그아웃 항목이 표시된다', (tester) async {
      await tester.pumpWidget(buildMyPage(harness));
      await tester.pumpAndSettle();
      await scrollToLogoutButton(tester);

      expect(find.text('로그아웃'), findsOneWidget);
      expect(find.byIcon(Icons.logout), findsOneWidget);
    });
  });

  // ============================================================
  // 로그아웃 플로우
  // ============================================================
  group('로그아웃 플로우', () {
    testWidgets('로그아웃 버튼을 누르면 확인 다이얼로그가 표시된다', (tester) async {
      await tester.pumpWidget(buildMyPage(harness));
      await tester.pumpAndSettle();
      await scrollToLogoutButton(tester);

      await tester.tap(find.text('로그아웃'));
      await tester.pumpAndSettle();

      expect(find.text('정말 로그아웃하시겠습니까?'), findsOneWidget);
    });

    testWidgets('확인 다이얼로그에서 취소하면 로그아웃되지 않는다', (tester) async {
      await tester.pumpWidget(buildMyPage(harness));
      await tester.pumpAndSettle();
      await scrollToLogoutButton(tester);

      await tester.tap(find.text('로그아웃'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('취소'));
      await tester.pumpAndSettle();

      expect(harness.server.revoked, isEmpty);
    });

    testWidgets('확인 다이얼로그 바깥을 탭하면 로그아웃되지 않는다', (tester) async {
      await tester.pumpWidget(buildMyPage(harness));
      await tester.pumpAndSettle();
      await scrollToLogoutButton(tester);

      await tester.tap(find.text('로그아웃'));
      await tester.pumpAndSettle();

      expect(find.text('정말 로그아웃하시겠습니까?'), findsOneWidget);

      await tester.tapAt(Offset.zero);
      await tester.pumpAndSettle();

      expect(find.text('정말 로그아웃하시겠습니까?'), findsNothing);
      expect(harness.server.revoked, isEmpty);
    });

    testWidgets('확인 다이얼로그에서 확인하면 signOut이 호출된다', (tester) async {
      await tester.pumpWidget(buildMyPage(harness));
      await tester.pumpAndSettle();
      await scrollToLogoutButton(tester);

      await tester.tap(find.text('로그아웃'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, '로그아웃').last);
      await tester.pumpAndSettle();

      expect(harness.server.revoked, ['rt-0']);
    });

    testWidgets('signOut 성공 시 미인증 상태로 전환된다', (tester) async {
      await tester.pumpWidget(buildMyPage(harness));
      await tester.pumpAndSettle();

      expect(find.text('user@example.com'), findsOneWidget);
      await scrollToLogoutButton(tester);

      await tester.tap(find.text('로그아웃'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, '로그아웃').last);
      await tester.pumpAndSettle();

      expect(find.text('user@example.com'), findsNothing);
    });
  });

  testWidgets('모임 만들기 항목은 프로필 바로 아래에 있고 누르면 만들기 화면을 위에 연다', (tester) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: AppRoute.mypage.path,
      routes: [
        GoRoute(
          path: AppRoute.mypage.path,
          name: AppRoute.mypage.name,
          builder: (context, state) => const MyPage(),
        ),
        GoRoute(
          path: AppRoute.meetings.path,
          name: AppRoute.meetings.name,
          builder: (context, state) => const Text('모임 만들기 화면'),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        retry: appRetry,
        overrides: harness.overrides,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    final entry = find.widgetWithText(ListTile, '모임 만들기');
    expect(entry, findsOneWidget);
    expect(
      tester.getTopLeft(entry).dy,
      greaterThan(tester.getBottomLeft(find.text('user@example.com')).dy),
    );
    expect(
      tester.getTopLeft(entry).dy,
      lessThan(tester.getTopLeft(find.text('설정')).dy),
    );

    await tester.tap(entry);
    await tester.pumpAndSettle();

    expect(find.text('모임 만들기 화면'), findsOneWidget);
    expect(router.canPop(), isTrue, reason: '뒤로 가면 마이페이지다');
  });
}
