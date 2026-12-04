// 로그인 콜백 처리 테스트. 인증 서버와 탭의 sessionStorage는 흉내 낸다.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momeet/app_route.dart';
import 'package:momeet/core/auth/oauth/oauth_session.dart';
import 'package:momeet/core/auth/oauth/pending_authorization.dart';
import 'package:momeet/core/auth/sign_in_callback.dart';
import 'package:momeet/core/providers/auth_provider.dart';
import 'package:momeet/core/providers/kept_guest_session_store.dart';

import '../../helpers/auth_harness.dart';

/// 모임 meeting-1로 돌아오는 로그인 화면의 앱 경로
const meetingLogin = '/login?redirect=%2Fmeetings%2Fmeeting-1';

void main() {
  late AuthTestHarness harness;
  late ProviderContainer container;

  OAuthSession session() => container.read(oauthSessionProvider);

  /// 앱을 새로 띄운 것처럼 저장소에서 토큰을 읽은 세션을 만든다(콜백은 새로 뜬 페이지에서 처리한다)
  Future<void> reload() async {
    await harness.restart();
    container.dispose();
    container = ProviderContainer(overrides: harness.overrides);
  }

  Future<void> setUpHarness({bool authenticated = false}) async {
    harness = await AuthTestHarness.create(authenticated: authenticated);
    container = ProviderContainer(overrides: harness.overrides);
    addTearDown(() => container.dispose());
  }

  /// 로그인을 시작하고 인가 요청의 state를 돌려준다
  Future<String> begin(String returnTo) async {
    await session().beginSignIn(returnTo: returnTo);
    return harness.redirects.last.queryParameters['state']!;
  }

  /// 웹 페이지가 바꾼 대로 해시 뒤의 앱 경로 [route]로 앱을 연다
  Future<String?> open(String route) async {
    await reload();
    return completeSignInCallback(
      Uri.parse('https://app.example.com/#$route'),
      session,
      harness.prefs,
    );
  }

  String callback(Map<String, String> query) =>
      Uri(path: '/oauth/callback', queryParameters: query).toString();

  test('웹 페이지 없이 콜백 경로 그대로 열려도 로그인을 마친다', () async {
    await setUpHarness();
    final state = await begin('/meetings/abc');
    await reload();

    final next = await completeSignInCallback(
      Uri.parse(
        'https://app.example.com/oauth/callback?code=code-1&state=$state',
      ),
      session,
      harness.prefs,
    );

    expect(next, '/meetings/abc');
    expect(await harness.storedTokens(), isNotNull);
  });

  test('콜백이 아닌 주소로 열리면 로그인 세션을 만들지 않는다', () async {
    await setUpHarness();

    final next = await completeSignInCallback(
      Uri.parse('https://app.example.com/#/meetings/abc'),
      () => fail('세션을 만들었다'),
      harness.prefs,
    );

    expect(next, isNull);
  });

  test('콜백이 아닌 주소로 열리면 아무것도 하지 않는다', () async {
    await setUpHarness();
    await begin('/meetings/abc');

    expect(await open('/meetings/abc?code=c&state=s'), isNull);
    expect(await open(''), isNull);
    expect(harness.server.tokenForms, isEmpty);
    expect(harness.tab.read(pendingAuthorizationKey), isNotNull);
  });

  test('state가 맞는 콜백으로 열리면 토큰을 저장하고 돌아갈 위치를 연다', () async {
    await setUpHarness();
    final state = await begin('/meetings/abc');

    final next = await open(callback({'code': 'code-1', 'state': state}));

    expect(next, '/meetings/abc');
    expect(harness.server.tokenForms.single['code'], 'code-1');
    expect(await harness.storedTokens(), isNotNull);
    expect(
      harness.prefs.getString(guestMeetingKey),
      isNull,
      reason: '회원 로그인은 게스트 모임을 적지 않는다',
    );
  });

  test('게스트로 로그인했고 돌아갈 위치가 모임 화면이면 그 모임을 게스트의 모임으로 적어 둔다', () async {
    await setUpHarness();
    harness.server.issueAccessToken = () => guestJwt(testGuest);
    final state = await begin('/meetings/abc');

    await open(callback({'code': 'code-1', 'state': state}));

    expect(harness.prefs.getString(guestMeetingKey), 'guest-uid abc');
  });

  test('게스트로 로그인했어도 돌아갈 위치가 모임 화면이 아니면 모임을 적지 않는다', () async {
    await setUpHarness();
    harness.server.issueAccessToken = () => guestJwt(testGuest);
    final state = await begin('/meetings/abc/edit');

    await open(callback({'code': 'code-1', 'state': state}));

    expect(harness.prefs.getString(guestMeetingKey), isNull);
  });

  test('돌아갈 위치가 쿼리가 붙은 앱 경로면 보안 경고 없이 그곳을 연다', () async {
    await setUpHarness();
    final state = await begin('/timer/detail?id=t1');

    final next = await open(callback({'code': 'code-1', 'state': state}));

    expect(next, '/timer/detail?id=t1');
  });

  test('돌아갈 위치가 앱에 없는 경로면 그곳 대신 보안 경고를 연다', () async {
    await setUpHarness();
    final state = await begin('/unknown-page');

    final next = await open(callback({'code': 'code-1', 'state': state}));

    expect(next, startsWith('/security-warning?blocked='));
  });

  test('앱 밖 주소를 돌아갈 위치로 주고 시작한 로그인은 첫 화면으로 돌아온다', () async {
    await setUpHarness();
    final state = await begin('https://evil.example/');

    final next = await open(callback({'code': 'code-1', 'state': state}));

    expect(next, '/');
  });

  test('state가 다른 콜백이면 코드를 보내지 않고 로그인 화면이 처음부터 다시 하게 한다', () async {
    await setUpHarness();
    await begin('/meetings/abc');

    final next = await open(callback({'code': 'code-1', 'state': 'forged'}));

    expect(next, '/login?redirect=%2F&failed=restart');
    expect(harness.server.tokenForms, isEmpty);
    expect(await harness.storedTokens(), isNull);
  });

  test('state가 없는 콜백이면 코드를 보내지 않는다', () async {
    await setUpHarness();
    await begin('/meetings/abc');

    final next = await open(callback({'code': 'code-1'}));

    expect(next, contains('failed=restart'));
    expect(harness.server.tokenForms, isEmpty);
  });

  test('로그인을 시작하지 않은 탭에서 콜백이 열리면 코드를 보내지 않는다', () async {
    await setUpHarness();

    final next = await open(callback({'code': 'code-1', 'state': 's'}));

    expect(next, contains('failed=restart'));
    expect(harness.server.tokenForms, isEmpty);
  });

  test('같은 콜백을 두 번 열면 두 번째는 코드를 보내지 않고 저장된 토큰도 바꾸지 않는다', () async {
    await setUpHarness();
    final state = await begin('/meetings/abc');
    final uri = callback({'code': 'code-1', 'state': state});
    await open(uri);
    final first = await harness.storedTokens();

    final again = await open(uri);

    expect(again, contains('failed=restart'));
    expect(harness.server.tokenForms, hasLength(1));
    expect((await harness.storedTokens())?.refreshToken, first?.refreshToken);
  });

  test('로그아웃한 뒤에 콜백이 열리면 남은 로그인 요청이 없어 로그인하지 않는다', () async {
    await setUpHarness(authenticated: true);
    final state = await begin('/meetings/abc');
    await session().signOut();
    harness.tab.delete(pendingAuthorizationKey);

    final next = await open(callback({'code': 'code-1', 'state': state}));

    expect(next, contains('failed=restart'));
    expect(await harness.storedTokens(), isNull);
  });

  test('인가가 거부된 콜백이면 로그인 화면이 거절됐다고 알리고 돌아갈 위치를 남긴다', () async {
    await setUpHarness();
    final state = await begin('/meetings/abc');

    final next = await open(
      callback({'error': 'access_denied', 'state': state}),
    );

    expect(Uri.parse(next!).queryParameters, {
      'redirect': '/meetings/abc',
      'failed': 'declined',
    });
    expect(harness.server.tokenForms, isEmpty);
  });

  test('코드 교환이 일시적으로 실패하면 로그인 화면이 잠시 뒤 다시 하게 한다', () async {
    await setUpHarness();
    harness.server.reply = TokenReply.unavailable;
    final state = await begin('/');

    final next = await open(callback({'code': 'code-1', 'state': state}));

    expect(next, contains('failed=temporary'));
    expect(await harness.storedTokens(), isNull);
  });

  test('게스트 세션이 있는 채로 회원으로 로그인하면 게스트의 리프레시 토큰을 폐기한다', () async {
    await setUpHarness(authenticated: true);
    await harness.stubGuestSession();
    await reload();
    harness.server.issueAccessToken = testJwt;
    final state = await begin('/');

    await open(callback({'code': 'code-1', 'state': state}));

    expect(harness.server.revoked, ['rt-guest']);
  });

  test('따로 둔 게스트 토큰은 회원으로 로그인한 뒤에도 폐기하지 않는다', () async {
    await setUpHarness(authenticated: true);
    await harness.stubGuestSession();
    await harness.prefs.setString(guestMeetingKey, 'guest-uid abc');
    await reload();
    final auth = container.read(authProvider.notifier);
    container.read(authProvider);
    await pumpEventQueue();
    await auth.keepGuestForImport(login: meetingLogin);
    harness.server.issueAccessToken = testJwt;
    final state = await begin('/meetings/abc');

    await open(callback({'code': 'code-1', 'state': state}));

    expect(harness.server.revoked, isEmpty);
    expect(
      (await const KeptGuestSessionStore(
        FlutterSecureStorage(),
      ).read('abc'))?.refreshToken,
      'rt-guest',
    );
  });

  group('로그아웃에서 돌아온 콜백', () {
    /// ID 토큰이 있는 회원으로 로그아웃해 브라우저를 보내고 보낸 state를 돌려준다
    Future<String> signOut(String returnTo) async {
      await setUpHarness(authenticated: true);
      await harness.addIdToken();
      await reload();
      await session().signOut(returnTo: returnTo);
      return harness.redirects.single.queryParameters['state']!;
    }

    test('state가 맞게 돌아오면 코드를 보내지 않고 로그아웃한 채로 남긴 위치를 연다', () async {
      final state = await signOut('/meetings/abc');

      final next = await open(callback({'state': state}));

      expect(next, '/meetings/abc');
      expect(harness.server.tokenForms, isEmpty);
      expect(await harness.storedTokens(), isNull);
    });

    String warning(String blocked) =>
        '${AppRoute.securityWarning.path}?blocked=${Uri.encodeComponent(blocked)}';

    for (final (label, stored, opened) in [
      ('모임 화면', '/meetings/abc', '/meetings/abc'),
      ('첫 화면', '/', '/'),
      ('모임으로 돌아오는 로그인 화면', meetingLogin, meetingLogin),
      ('로그인해야 보이는 화면', '/mypage', '/mypage'),
      ('앱에 없는 경로', '/no-such-page', AppRoute.landing.path),
      (
        '//로 시작하는 주소',
        '//other.example.com/x',
        warning('//other.example.com/x'),
      ),
      (
        '앱 밖 주소',
        'https://other.example.com/',
        warning('https://other.example.com/'),
      ),
      ('\\가 든 경로', r'/meetings/a\b', AppRoute.landing.path),
      ('빈 값', '', AppRoute.landing.path),
    ]) {
      test('남긴 위치가 $label이면 돌아와서 로딩 화면이 기억한 주소와 같은 규칙으로 $opened을 연다', () async {
        final state = await signOut(stored);

        final next = await open(callback({'state': state}));

        expect(next, opened);
      });
    }

    test(
      '남긴 위치의 모임 번호에 제어 문자가 있어도 로딩 화면이 기억한 주소와 같은 규칙으로 그 모임 화면 주소를 연다',
      () async {
        final state = await signOut('/meetings/a\u0007b');

        expect(await open(callback({'state': state})), '/meetings/a\u0007b');
      },
    );

    test('state가 다르게 돌아오면 남긴 위치가 모임으로 돌아오는 로그인 화면이어도 첫 화면을 연다', () async {
      await signOut(meetingLogin);

      expect(await open(callback({'state': 'other'})), '/');
    });

    test('state가 다르게 돌아오면 로그아웃한 채로 첫 화면을 연다', () async {
      await signOut('/meetings/abc');

      final next = await open(callback({'state': 'other'}));

      expect(next, '/');
      expect(await harness.storedTokens(), isNull);
    });

    test('로그아웃하지 않은 채 돌아올 주소를 직접 열면 로그인하지 않고 저장된 토큰도 그대로다', () async {
      await setUpHarness(authenticated: true);

      final next = await open(callback({'state': 'typed'}));

      expect(next, contains('failed=restart'));
      expect(harness.server.tokenForms, isEmpty);
      expect(await harness.storedTokens(), isNotNull);
    });

    test(
      '게스트가 정규 유저로 바꾸면 로그아웃 주소를 거쳐 돌아와 모임으로 돌아오는 로그인 화면을 열고, 따로 둔 게스트 토큰은 그대로다',
      () async {
        await setUpHarness(authenticated: true);
        await harness.stubGuestSession();
        await harness.addIdToken(testIdToken(sub: 'guest-uid'));
        await harness.prefs.setString(guestMeetingKey, 'guest-uid abc');
        await reload();
        container.read(authProvider);
        await pumpEventQueue();

        final goNow = await container
            .read(authProvider.notifier)
            .keepGuestForImport(login: meetingLogin);

        expect(goNow, isFalse, reason: '로그아웃 주소를 거쳐 로그인으로 간다');
        final out = harness.redirects.single;
        expect(out.path, '/oauth2/sessions/logout');
        expect(
          out.queryParameters['id_token_hint'],
          testIdToken(sub: 'guest-uid'),
        );

        final next = await open(
          callback({'state': out.queryParameters['state']!}),
        );

        expect(next, meetingLogin);
        expect(
          Uri.parse(next!).queryParameters,
          isNot(contains('guest_meeting')),
        );
        expect(
          (await const KeptGuestSessionStore(
            FlutterSecureStorage(),
          ).read('abc'))?.refreshToken,
          'rt-guest',
        );
        expect(harness.server.revoked, isEmpty);
      },
    );
  });
}
