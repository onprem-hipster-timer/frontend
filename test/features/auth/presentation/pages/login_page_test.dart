import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momeet/core/auth/oauth/oauth_session.dart';
import 'package:momeet/core/auth/oauth/pending_authorization.dart';
import 'package:momeet/core/providers/browser_provider.dart';
import 'package:momeet/features/auth/presentation/pages/login_page.dart';

import '../../../../helpers/auth_harness.dart';

void main() {
  late AuthTestHarness harness;

  setUp(() async {
    harness = await AuthTestHarness.create(authenticated: false);
  });

  Future<void> pump(
    WidgetTester tester,
    LoginPage page, {
    bool web = true,
    Future<void> Function(Uri url)? redirect,
  }) async {
    harness.redirect = redirect;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          ...harness.overrides,
          isWebProvider.overrideWithValue(web),
          appOriginProvider.overrideWithValue('https://app.example.com'),
        ],
        child: MaterialApp(home: page),
      ),
    );
    await tester.pump();
  }

  Map<String, dynamic> pending() =>
      jsonDecode(harness.tab.read(pendingAuthorizationKey)!)
          as Map<String, dynamic>;

  testWidgets('열리면 바로 로그인 화면으로 보내고 돌아갈 위치를 남긴다', (tester) async {
    await pump(tester, const LoginPage(redirect: '/meetings/abc'));

    final sent = harness.redirects.single;
    expect(sent.host, 'auth.example.com');
    expect(sent.path, '/oauth2/auth');
    expect(sent.queryParameters.containsKey('guest_meeting'), isFalse);
    expect(pending()['return_to'], '/meetings/abc');
  });

  testWidgets('돌아갈 위치 없이 열리면 첫 화면으로 돌아오는 로그인을 시작한다', (tester) async {
    await pump(tester, const LoginPage());

    expect(harness.redirects, hasLength(1));
    expect(pending()['return_to'], '/');
  });

  testWidgets('게스트로 들어가는 로그인이면 인가 요청에 그 모임을 담는다', (tester) async {
    await pump(
      tester,
      const LoginPage(redirect: '/meetings/abc', guestMeetingId: 'abc'),
    );

    expect(harness.redirects.single.queryParameters['guest_meeting'], 'abc');
  });

  testWidgets('웹이 아니면 로그인을 시작하지 않고 이 기기에서는 아직 로그인할 수 없다고 알린다', (tester) async {
    await pump(tester, const LoginPage(), web: false);
    await tester.pump();

    expect(harness.redirects, isEmpty);
    expect(find.text('이 기기에서는 아직 로그인할 수 없습니다'), findsOneWidget);
    expect(find.text('다시 시도'), findsNothing);
  });

  testWidgets('로그인 화면으로 보내지 못하면 까닭을 보이고 다시 시도하면 다시 보낸다', (tester) async {
    var attempts = 0;
    final sent = <Uri>[];
    await pump(
      tester,
      const LoginPage(redirect: '/todo'),
      redirect: (url) async {
        if (attempts++ == 0) throw StateError('blocked');
        sent.add(url);
      },
    );
    await tester.pump();

    expect(find.text('로그인을 시작하지 못했습니다'), findsOneWidget);
    expect(harness.tab.read(pendingAuthorizationKey), isNull);

    await tester.tap(find.text('다시 시도'));
    await tester.pump();

    expect(sent, hasLength(1));
    expect(pending()['return_to'], '/todo');
  });

  for (final (failure, detail) in [
    (OAuthSignInFailure.declined, '로그인이 거절되었습니다'),
    (OAuthSignInFailure.restart, '처음부터 다시 시도해주세요'),
    (OAuthSignInFailure.temporary, '잠시 후 다시 시도해주세요'),
  ]) {
    testWidgets(
      '앞선 로그인이 ${failure.name}로 실패했으면 바로 보내지 않고 까닭을 보이며 다시 시도하면 보낸다',
      (tester) async {
        await pump(
          tester,
          LoginPage(redirect: '/meetings/abc', failed: failure),
        );
        await tester.pump();

        expect(harness.redirects, isEmpty);
        expect(find.text('로그인하지 못했습니다'), findsOneWidget);
        expect(find.text(detail), findsOneWidget);

        await tester.tap(find.text('다시 시도'));
        await tester.pump();

        expect(harness.redirects, hasLength(1));
        expect(pending()['return_to'], '/meetings/abc');
      },
    );
  }
}
