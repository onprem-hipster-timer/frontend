import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momeet/core/auth/guest_user.dart';
import 'package:momeet/core/auth/oauth/oauth_session.dart';
import 'package:momeet/core/auth/oauth/oauth_token_store.dart';
import 'package:momeet/core/auth/oauth/pending_authorization.dart';
import 'package:momeet/core/providers/auth_provider.dart';
import 'package:momeet/core/providers/browser_provider.dart';
import 'package:momeet/core/providers/kept_guest_session_store.dart';

import '../../helpers/auth_harness.dart';

/// 모임 meeting-1로 돌아오는 로그인 화면의 앱 경로
const meetingLogin = '/login?redirect=%2Fmeetings%2Fmeeting-1';

void main() {
  late AuthTestHarness harness;

  /// 컨테이너를 만들고 앱 시작 때 상태를 정할 때까지 기다린다.
  Future<ProviderContainer> boot() async {
    final container = ProviderContainer(overrides: harness.overrides);
    addTearDown(container.dispose);
    container.read(authProvider);
    await pumpEventQueue();
    return container;
  }

  group('앱 시작', () {
    test('저장된 토큰이 없으면 인증 서버에 묻지 않고 바로 미인증이다', () async {
      harness = await AuthTestHarness.create(authenticated: false);
      final container = ProviderContainer(overrides: harness.overrides);
      addTearDown(container.dispose);

      expect(container.read(authProvider), isA<AuthUnauthenticated>());
      await pumpEventQueue();
      expect(harness.server.tokenForms, isEmpty);
    });

    test('저장된 토큰이 아직 유효하면 인증 서버에 묻지 않고 토큰의 계정으로 로그인 상태가 된다', () async {
      harness = await AuthTestHarness.create();
      final stored = harness.accessToken;

      final container = await boot();

      expect(container.read(currentUserProvider), testUser);
      expect(container.read(accessTokenProvider), stored);
      expect(harness.server.tokenForms, isEmpty);
    });

    test('만료가 가까운 토큰으로 시작하면 갱신한 토큰으로 로그인 상태가 된다', () async {
      harness = await AuthTestHarness.create(
        accessTokenExpiresIn: const Duration(seconds: 30),
      );
      final renewed = testJwt();
      harness.server.nextAccessToken = renewed;

      final container = await boot();

      expect(container.read(accessTokenProvider), renewed);
      expect(harness.server.tokenForms.single['grant_type'], 'refresh_token');
    });

    test('만료된 토큰으로 시작했는데 갱신이 거절되면 토큰을 지우고 미인증이 된다', () async {
      harness = await AuthTestHarness.create(
        accessTokenExpiresIn: const Duration(seconds: -30),
      );
      harness.server.reply = TokenReply.invalidGrant;

      final container = await boot();

      expect(container.read(authProvider), isA<AuthUnauthenticated>());
      expect(await harness.storedTokens(), isNull);
    });

    test('만료된 토큰으로 시작했는데 인증 서버에 닿지 않으면 토큰을 남기고 저장된 계정으로 로그인 상태가 된다', () async {
      harness = await AuthTestHarness.create(
        accessTokenExpiresIn: const Duration(seconds: -30),
      );
      harness.server.reply = TokenReply.unavailable;

      final container = await boot();

      expect(container.read(currentUserProvider), testUser);
      expect(await harness.storedTokens(), isNotNull);
    });

    test('읽을 수 없는 액세스 토큰으로 시작했는데 인증 서버에 닿지 않으면 error 상태가 되고 토큰은 남긴다', () async {
      harness = await AuthTestHarness.create(authenticated: false);
      FlutterSecureStorage.setMockInitialValues({
        oauthTokensKey: testTokens('not-a-jwt', 'rt-0').toJson(),
      });
      await harness.restart();
      harness.server.reply = TokenReply.unavailable;

      final container = await boot();

      expect(container.read(authProvider), isA<AuthStatusError>());
      expect(await harness.storedTokens(), isNotNull);
    });

    test('앱을 다시 시작해도 저장된 토큰으로 로그인 상태다', () async {
      harness = await AuthTestHarness.create();
      await boot();

      await harness.restart();
      final container = await boot();

      expect(container.read(isAuthenticatedProvider), isTrue);
    });
  });

  group('토큰 갱신', () {
    test('만료가 멀면 지금 토큰을 그대로 주고 인증 서버에 묻지 않는다', () async {
      harness = await AuthTestHarness.create();
      final container = await boot();

      final token = await container
          .read(authProvider.notifier)
          .freshAccessToken();

      expect(token, harness.accessToken);
      expect(harness.server.tokenForms, isEmpty);
    });

    test('만료까지 1분이 안 남았으면 갱신해 새 토큰을 준다', () async {
      harness = await AuthTestHarness.create(
        accessTokenExpiresIn: const Duration(seconds: 30),
      );
      // 시작할 때 받은 토큰도 곧 만료된다
      harness.server.nextAccessToken = testJwt(
        expiresIn: const Duration(seconds: 30),
      );
      final container = await boot();
      final renewed = testJwt();
      harness.server.nextAccessToken = renewed;

      final token = await container
          .read(authProvider.notifier)
          .freshAccessToken();

      expect(token, renewed);
      expect(container.read(accessTokenProvider), renewed);
      expect(harness.server.tokenForms, hasLength(2));
    });

    test('미인증이면 null이고 인증 서버에 묻지 않는다', () async {
      harness = await AuthTestHarness.create(authenticated: false);
      final container = await boot();

      expect(
        await container.read(authProvider.notifier).freshAccessToken(),
        isNull,
      );
      expect(
        await container.read(authProvider.notifier).refreshAccessToken(),
        isNull,
      );
      expect(harness.server.tokenForms, isEmpty);
    });

    test('동시에 여러 번 갱신해도 갱신 요청은 한 번만 보낸다', () async {
      harness = await AuthTestHarness.create();
      final container = await boot();
      final release = Completer<void>();
      harness.server.hold = release.future;
      final notifier = container.read(authProvider.notifier);

      final calls = [for (var i = 0; i < 5; i++) notifier.refreshAccessToken()];
      await pumpEventQueue();
      release.complete();
      final tokens = await Future.wait(calls);

      expect(harness.server.tokenForms, hasLength(1));
      expect(tokens.toSet(), hasLength(1));
    });

    test('갱신을 기다리는 사이 로그아웃하면 늦게 온 토큰으로 로그인 상태가 되지 않고 그 토큰은 폐기한다', () async {
      harness = await AuthTestHarness.create();
      final container = await boot();
      final release = Completer<void>();
      harness.server.hold = release.future;
      final notifier = container.read(authProvider.notifier);

      final refreshing = notifier.refreshAccessToken();
      await pumpEventQueue();
      await notifier.signOut();
      release.complete();

      expect(await refreshing, isNull);
      expect(container.read(authProvider), isA<AuthUnauthenticated>());
      expect(await harness.storedTokens(), isNull);
      expect(harness.server.revoked, contains('issued-1'));
    });

    test('갱신이 거절되면 null을 주고 토큰을 지운 뒤 미인증이 된다', () async {
      harness = await AuthTestHarness.create();
      final container = await boot();
      harness.server.reply = TokenReply.invalidGrant;

      final token = await container
          .read(authProvider.notifier)
          .refreshAccessToken();

      expect(token, isNull);
      final status = container.read(authProvider);
      expect(status, isA<AuthUnauthenticated>());
      expect((status as AuthUnauthenticated).reason, isNull);
      expect(await harness.storedTokens(), isNull);
    });

    test('계정을 쓸 수 없어 갱신이 거절되면 회원은 까닭 없이 미인증이 된다', () async {
      harness = await AuthTestHarness.create();
      final container = await boot();
      harness.server.reply = TokenReply.accessDenied;

      await container.read(authProvider.notifier).refreshAccessToken();

      final status = container.read(authProvider);
      expect(status, isA<AuthUnauthenticated>());
      expect((status as AuthUnauthenticated).reason, isNull);
    });

    test('인증 서버에 닿지 않으면 오류를 던지고 로그인 상태와 토큰은 그대로다', () async {
      harness = await AuthTestHarness.create();
      final container = await boot();
      harness.server.reply = TokenReply.unavailable;

      await expectLater(
        container.read(authProvider.notifier).refreshAccessToken(),
        throwsA(isA<OAuthRefreshUnavailable>()),
      );

      expect(container.read(isAuthenticatedProvider), isTrue);
      expect(await harness.storedTokens(), isNotNull);
    });

    test(
      '다른 탭이 다른 계정으로 로그인해 저장된 토큰이 바뀌면 미인증이 되고 이 탭의 요청에 새 계정 토큰을 주지 않는다',
      () async {
        harness = await AuthTestHarness.create();
        final container = await boot();
        final other = testJwt(sub: 'other-uid', email: 'other@example.com');
        await OAuthTokenStore(
          const FlutterSecureStorage(),
        ).save(testTokens(other, 'rt-other'));

        final token = await container
            .read(authProvider.notifier)
            .refreshAccessToken();

        expect(token, isNull);
        expect(container.read(authProvider), isA<AuthUnauthenticated>());
        expect(harness.server.tokenForms, isEmpty);
        expect(
          (await harness.storedTokens())?.refreshToken,
          'rt-other',
          reason: '새 계정의 토큰은 그대로 둔다',
        );
      },
    );

    test('다른 탭이 로그아웃해 저장된 토큰이 없으면 갱신할 때 미인증이 된다', () async {
      harness = await AuthTestHarness.create();
      final container = await boot();
      await OAuthTokenStore(const FlutterSecureStorage()).clear();

      final token = await container
          .read(authProvider.notifier)
          .refreshAccessToken();

      expect(token, isNull);
      expect(container.read(authProvider), isA<AuthUnauthenticated>());
      expect(harness.server.tokenForms, isEmpty);
    });
  });

  group('로그아웃', () {
    test('리프레시 토큰을 폐기하고 토큰과 적어 둔 게스트 모임을 지운 뒤 미인증이 된다', () async {
      harness = await AuthTestHarness.create();
      final container = await boot();
      await harness.prefs.setString(guestMeetingKey, 'guest-uid meeting-1');

      await container.read(authProvider.notifier).signOut();

      expect(container.read(authProvider), isA<AuthUnauthenticated>());
      expect(harness.server.revoked, ['rt-0']);
      expect(await harness.storedTokens(), isNull);
      expect(harness.prefs.getString(guestMeetingKey), isNull);
      expect(harness.server.browserPaths, [
        '/identity/self-service/logout/browser',
        '/identity/self-service/logout',
      ]);
    });

    test('폐기 요청이 닿지 않아도 토큰을 지우고 미인증이 된다', () async {
      harness = await AuthTestHarness.create();
      final container = await boot();
      harness.server.revokeFails = true;

      await container.read(authProvider.notifier).signOut();

      expect(container.read(authProvider), isA<AuthUnauthenticated>());
      expect(await harness.storedTokens(), isNull);
    });

    group('인증 서버가 기억한 로그인 지우기', () {
      /// 지금 브라우저 주소의 앱 경로
      late String? route;

      /// ID 토큰이 있는 회원으로 시작한다. 라우터처럼 브라우저 주소를 한 번 읽어 둔다
      Future<ProviderContainer> bootWithIdToken() async {
        harness = await AuthTestHarness.create();
        await harness.addIdToken();
        route = '/';
        final container = ProviderContainer(
          overrides: [
            ...harness.overrides,
            browserRouteProvider.overrideWith((ref) => route),
          ],
        );
        addTearDown(container.dispose);
        container.read(browserRouteProvider);
        container.read(authProvider);
        await pumpEventQueue();
        return container;
      }

      /// 탭에 남은 로그아웃 요청의 돌아갈 위치
      String? pendingReturnTo() {
        final raw = harness.tab.read(pendingAuthorizationKey);
        return raw == null
            ? null
            : (jsonDecode(raw) as Map<String, dynamic>)['return_to'] as String;
      }

      test('폐기와 로그인 세션 끝내기 뒤 브라우저를 로그아웃 주소로 보내고, 떠나는 동안 상태는 그대로다', () async {
        final container = await bootWithIdToken();
        await harness.prefs.setString(guestMeetingKey, 'guest-uid meeting-1');

        await container.read(authProvider.notifier).signOut();

        final out = harness.redirects.single;
        expect(out.path, '/oauth2/sessions/logout');
        expect(out.queryParameters['id_token_hint'], testIdToken());
        expect(harness.server.revoked, ['rt-0']);
        expect(harness.server.browserPaths, [
          '/identity/self-service/logout/browser',
          '/identity/self-service/logout',
        ]);
        expect(await harness.storedTokens(), isNull);
        expect(harness.prefs.getString(guestMeetingKey), isNull);
        expect(container.read(authProvider), isA<AuthAuthenticated>());
      });

      test('로그아웃해도 머무는 화면(모임)에서 로그아웃하면 돌아와서 그 화면을 연다', () async {
        final container = await bootWithIdToken();
        route = '/meetings/meeting-1';

        await container.read(authProvider.notifier).signOut();

        expect(pendingReturnTo(), '/meetings/meeting-1');
      });

      test('로그인해야 보이는 화면에서 로그아웃하면 돌아와서 첫 화면을 연다', () async {
        final container = await bootWithIdToken();
        route = '/mypage';

        await container.read(authProvider.notifier).signOut();

        expect(pendingReturnTo(), '/');
      });

      test('브라우저를 보내지 못하면 토큰을 지우고 이 자리에서 미인증이 된다', () async {
        harness = await AuthTestHarness.create();
        await harness.addIdToken();
        harness.redirect = (_) async => throw StateError('blocked');
        final container = await boot();

        await container.read(authProvider.notifier).signOut();

        expect(container.read(authProvider), isA<AuthUnauthenticated>());
        expect(await harness.storedTokens(), isNull);
        expect(harness.tab.read(pendingAuthorizationKey), isNull);
      });

      test('회원의 ID 토큰에 sid 클레임이 없으면 로그아웃 주소를 거치지 않고 이 자리에서 미인증이 된다', () async {
        harness = await AuthTestHarness.create();
        await harness.addIdToken(testIdToken(sid: null));
        final container = await boot();

        await container.read(authProvider.notifier).signOut();

        expect(harness.redirects, isEmpty);
        expect(harness.tab.read(pendingAuthorizationKey), isNull);
        expect(container.read(authProvider), isA<AuthUnauthenticated>());
        expect(harness.server.revoked, ['rt-0']);
        expect(await harness.storedTokens(), isNull);
      });

      test('ID 토큰이 없으면 브라우저를 보내지 않고 이 자리에서 미인증이 된다', () async {
        harness = await AuthTestHarness.create();
        final container = await boot();

        await container.read(authProvider.notifier).signOut();

        expect(harness.redirects, isEmpty);
        expect(container.read(authProvider), isA<AuthUnauthenticated>());
      });

      test('로그아웃을 두 번 눌러도 로그아웃 주소로는 한 번만 보낸다', () async {
        final container = await bootWithIdToken();
        final notifier = container.read(authProvider.notifier);

        await notifier.signOut();
        await notifier.signOut();

        expect(harness.redirects, hasLength(1));
        expect(harness.server.revoked, ['rt-0']);
        expect(await harness.storedTokens(), isNull);
      });
    });
  });

  group('게스트 세션', () {
    Future<ProviderContainer> bootGuest({String? meeting = 'meeting-1'}) async {
      harness = await AuthTestHarness.create();
      await harness.stubGuestSession();
      if (meeting != null) {
        await harness.prefs.setString(guestMeetingKey, 'guest-uid $meeting');
      }
      return boot();
    }

    test('게스트가 로그아웃해도 리프레시 토큰을 폐기하고 인증 서버의 로그인 세션을 끝낸다', () async {
      final container = await bootGuest();

      await container.read(authProvider.notifier).signOut();

      expect(container.read(authProvider), isA<AuthUnauthenticated>());
      expect(harness.server.revoked, ['rt-guest']);
      expect(harness.server.browserPaths, [
        '/identity/self-service/logout/browser',
        '/identity/self-service/logout',
      ]);
      expect(await harness.storedTokens(), isNull);
    });

    test('저장된 게스트 토큰은 적어 둔 모임의 게스트가 되고 회원으로 보지 않는다', () async {
      final container = await bootGuest();

      expect(container.read(isAuthenticatedProvider), isFalse);
      expect(container.read(currentUserProvider), isNull);
      expect(
        container.read(currentGuestProvider),
        const GuestUser(id: 'guest-uid', name: '민수', meetingId: 'meeting-1'),
      );
      expect(container.read(accessTokenProvider), isNull, reason: '회원 토큰이 아니다');
    });

    test('이 기기에 적어 둔 모임이 다른 게스트의 것이거나 읽을 수 없으면 모임을 모른다', () async {
      for (final written in [
        'other-uid meeting-1',
        'meeting-1',
        'guest-uid ',
      ]) {
        harness = await AuthTestHarness.create();
        await harness.stubGuestSession();
        await harness.prefs.setString(guestMeetingKey, written);

        final container = await boot();

        expect(
          container.read(currentGuestProvider)?.meetingId,
          isNull,
          reason: written,
        );
      }
    });

    test('게스트 요청에도 게스트 토큰을 주고 만료가 가까우면 갱신한다', () async {
      final container = await bootGuest();
      final notifier = container.read(authProvider.notifier);
      expect(await notifier.freshAccessToken(), harness.accessToken);

      await notifier.refreshAccessToken();

      expect(container.read(currentGuestProvider)?.id, 'guest-uid');
      expect(harness.server.tokenForms, hasLength(1));
    });

    test('게스트 계정을 쓸 수 없어 갱신이 거절되면 미인증이 되고 그 까닭은 지워진 게스트다', () async {
      final container = await bootGuest();
      harness.server.reply = TokenReply.accessDenied;

      await container.read(authProvider.notifier).refreshAccessToken();

      final status = container.read(authProvider);
      expect(
        (status as AuthUnauthenticated).reason,
        AuthEndReason.guestRemoved,
      );
      expect(harness.prefs.getString(guestMeetingKey), isNull);
    });

    test('게스트의 리프레시 토큰이 만료돼 거절되면 미인증이 되고 적어 둔 모임도 지운다', () async {
      final container = await bootGuest();
      harness.server.reply = TokenReply.invalidGrant;

      await container.read(authProvider.notifier).refreshAccessToken();

      expect(container.read(authProvider), isA<AuthUnauthenticated>());
      expect(harness.prefs.getString(guestMeetingKey), isNull);
    });

    test('회원 토큰으로 시작하면 이전에 남은 게스트 모임 기록을 지운다', () async {
      harness = await AuthTestHarness.create();
      await harness.prefs.setString(guestMeetingKey, 'guest-uid meeting-1');

      await boot();

      expect(harness.prefs.getString(guestMeetingKey), isNull);
    });
  });

  group('회원으로 옮기려고 따로 둔 게스트 토큰', () {
    const kept = '${keptGuestSessionKeyPrefix}meeting-1';
    final store = KeptGuestSessionStore(const FlutterSecureStorage());

    Future<ProviderContainer> bootGuest() async {
      harness = await AuthTestHarness.create();
      await harness.stubGuestSession();
      await harness.prefs.setString(guestMeetingKey, 'guest-uid meeting-1');
      return boot();
    }

    test('모임 게스트의 토큰을 폐기하지 않고 그 모임 칸에 따로 두며 로그인 토큰 칸은 비운다', () async {
      final container = await bootGuest();
      final guestTokens = await harness.storedTokens();

      expect(
        await container
            .read(authProvider.notifier)
            .keepGuestForImport(login: meetingLogin),
        isTrue,
      );

      expect(
        (await store.read('meeting-1'))?.refreshToken,
        guestTokens?.refreshToken,
      );
      expect(await harness.storedTokens(), isNull);
      expect(harness.server.revoked, isEmpty);
      expect(harness.prefs.getString(guestMeetingKey), isNull);
    });

    test('따로 두면 이 브라우저의 게스트 로그인 세션을 끝내 로그인 화면이 회원 로그인 방법을 모두 보인다', () async {
      final container = await bootGuest();

      await container
          .read(authProvider.notifier)
          .keepGuestForImport(login: meetingLogin);

      expect(harness.server.browserPaths, [
        '/identity/self-service/logout/browser',
        '/identity/self-service/logout',
      ]);
      expect(harness.server.revoked, isEmpty);
    });

    test('게스트 로그인 세션이 이미 끝났거나 인증 서버에 닿지 않아도 토큰을 따로 두고 true다', () async {
      for (final gone in [true, false]) {
        final container = await bootGuest();
        harness.server
          ..browserSessionGone = gone
          ..browserFails = !gone;

        expect(
          await container
              .read(authProvider.notifier)
              .keepGuestForImport(login: meetingLogin),
          isTrue,
          reason: gone ? '세션 없음' : '닿지 않음',
        );
        expect(await store.read('meeting-1'), isNotNull);
        expect(await harness.storedTokens(), isNull);
        await store.drop('meeting-1');
      }
    });

    test('두 번 눌러도 두 번째는 따로 두지 않고 첫 번째에 따로 둔 토큰을 그대로 둔다', () async {
      final container = await bootGuest();
      final notifier = container.read(authProvider.notifier);
      final guestTokens = await harness.storedTokens();
      await notifier.keepGuestForImport(login: meetingLogin);
      harness.server.browserPaths.clear();

      expect(await notifier.keepGuestForImport(login: meetingLogin), isFalse);
      expect(
        (await store.read('meeting-1'))?.refreshToken,
        guestTokens?.refreshToken,
      );
      expect(harness.server.browserPaths, isEmpty);
      expect(harness.server.revoked, isEmpty);
    });

    group('게스트의 ID 토큰이 있으면', () {
      Future<ProviderContainer> bootGuestWithIdToken() async {
        harness = await AuthTestHarness.create();
        await harness.stubGuestSession();
        await harness.addIdToken(testIdToken(sub: 'guest-uid'));
        await harness.prefs.setString(guestMeetingKey, 'guest-uid meeting-1');
        return boot();
      }

      test(
        '따로 두고 로그인 세션을 끝낸 뒤 브라우저를 로그아웃 주소로 보내 로그인 화면으로 돌아오게 하고 false다',
        () async {
          final container = await bootGuestWithIdToken();

          final goNow = await container
              .read(authProvider.notifier)
              .keepGuestForImport(login: meetingLogin);

          expect(goNow, isFalse);
          final out = harness.redirects.single;
          expect(out.path, '/oauth2/sessions/logout');
          expect(
            out.queryParameters['id_token_hint'],
            testIdToken(sub: 'guest-uid'),
          );
          final pending =
              jsonDecode(harness.tab.read(pendingAuthorizationKey)!)
                  as Map<String, dynamic>;
          expect(pending['return_to'], meetingLogin);
          expect(pending['state'], out.queryParameters['state']);
          expect(harness.server.browserPaths, [
            '/identity/self-service/logout/browser',
            '/identity/self-service/logout',
          ]);
          expect((await store.read('meeting-1'))?.refreshToken, 'rt-guest');
          expect(await harness.storedTokens(), isNull);
          expect(harness.server.revoked, isEmpty);
          expect(container.read(authProvider), isA<AuthGuest>());
        },
      );

      test('브라우저를 보내지 못하면 따로 둔 채 true라 바로 로그인으로 간다', () async {
        harness = await AuthTestHarness.create();
        await harness.stubGuestSession();
        await harness.addIdToken(testIdToken(sub: 'guest-uid'));
        await harness.prefs.setString(guestMeetingKey, 'guest-uid meeting-1');
        harness.redirect = (_) async => throw StateError('blocked');
        final container = await boot();

        expect(
          await container
              .read(authProvider.notifier)
              .keepGuestForImport(login: meetingLogin),
          isTrue,
        );
        expect(harness.tab.read(pendingAuthorizationKey), isNull);
        expect((await store.read('meeting-1'))?.refreshToken, 'rt-guest');
      });

      test('두 번 눌러도 로그아웃 주소로는 한 번만 보내고 둘 다 false다', () async {
        final container = await bootGuestWithIdToken();
        final notifier = container.read(authProvider.notifier);

        final results = [
          await notifier.keepGuestForImport(login: meetingLogin),
          await notifier.keepGuestForImport(login: meetingLogin),
        ];

        expect(results, [isFalse, isFalse]);
        expect(harness.redirects, hasLength(1));
        expect((await store.read('meeting-1'))?.refreshToken, 'rt-guest');
      });
    });

    test('게스트의 ID 토큰에 sid 클레임이 없으면 따로 둔 채 로그아웃 주소를 거치지 않고 true다', () async {
      harness = await AuthTestHarness.create();
      await harness.stubGuestSession();
      await harness.addIdToken(testIdToken(sub: 'guest-uid', sid: null));
      await harness.prefs.setString(guestMeetingKey, 'guest-uid meeting-1');
      final container = await boot();

      expect(
        await container
            .read(authProvider.notifier)
            .keepGuestForImport(login: meetingLogin),
        isTrue,
      );
      expect(harness.redirects, isEmpty);
      expect(harness.tab.read(pendingAuthorizationKey), isNull);
      expect((await store.read('meeting-1'))?.refreshToken, 'rt-guest');
    });

    test('게스트의 ID 토큰이 없으면 로그아웃 주소를 거치지 않고 true다', () async {
      final container = await bootGuest();

      expect(
        await container
            .read(authProvider.notifier)
            .keepGuestForImport(login: meetingLogin),
        isTrue,
      );
      expect(harness.redirects, isEmpty);
      expect(harness.tab.read(pendingAuthorizationKey), isNull);
    });

    test('따로 둔 뒤 남은 게스트 화면이 요청하면 토큰을 주지 않고 미인증이 된다', () async {
      final container = await bootGuest();
      final notifier = container.read(authProvider.notifier);
      await notifier.keepGuestForImport(login: meetingLogin);

      expect(await notifier.freshAccessToken(), isNull);
      expect(container.read(authProvider), isA<AuthUnauthenticated>());
      expect(await store.read('meeting-1'), isNotNull, reason: '따로 둔 것은 그대로');
    });

    test('게스트가 아니거나 모임을 모르면 따로 두지 않는다', () async {
      harness = await AuthTestHarness.create();
      final member = await boot();
      expect(
        await member
            .read(authProvider.notifier)
            .keepGuestForImport(login: meetingLogin),
        isFalse,
      );
      expect(await harness.storedTokens(), isNotNull);

      harness = await AuthTestHarness.create();
      await harness.stubGuestSession();
      final unknown = await boot();
      expect(
        await unknown
            .read(authProvider.notifier)
            .keepGuestForImport(login: meetingLogin),
        isFalse,
      );
      expect(unknown.read(authProvider), isA<AuthGuest>());
      expect(await harness.storedTokens(), isNotNull);
      expect(harness.server.browserPaths, isEmpty, reason: '로그인 세션은 그대로');
    });

    test('따로 둔 토큰이 아직 유효하면 인증 서버에 묻지 않고 그 게스트 토큰을 주며 인증 상태는 그대로다', () async {
      final container = await bootGuest();
      final notifier = container.read(authProvider.notifier);
      final guestAccess = harness.accessToken;
      await notifier.keepGuestForImport(login: meetingLogin);

      expect(await notifier.keptGuestAccessToken('meeting-1'), guestAccess);
      expect(await notifier.keptGuestAccessToken('meeting-2'), isNull);
      expect(harness.server.tokenForms, isEmpty);
      expect(container.read(currentGuestProvider)?.id, 'guest-uid');
    });

    test('다시 받으라고 하면 갱신하고 따로 둔 토큰을 새 토큰으로 바꾼다', () async {
      final container = await bootGuest();
      final notifier = container.read(authProvider.notifier);
      await notifier.keepGuestForImport(login: meetingLogin);
      final renewed = guestJwt(testGuest);
      harness.server.nextAccessToken = renewed;

      expect(
        await notifier.keptGuestAccessToken('meeting-1', renew: true),
        renewed,
      );
      expect((await store.read('meeting-1'))?.accessToken, renewed);
      expect(harness.server.tokenForms.single['refresh_token'], 'rt-guest');
    });

    test('따로 둔 토큰의 갱신이 거절되거나 게스트 토큰이 아니면 null이다', () async {
      final container = await bootGuest();
      final notifier = container.read(authProvider.notifier);
      await notifier.keepGuestForImport(login: meetingLogin);

      harness.server.nextAccessToken = testJwt();
      expect(
        await notifier.keptGuestAccessToken('meeting-1', renew: true),
        isNull,
      );

      harness.server.reply = TokenReply.invalidGrant;
      expect(
        await notifier.keptGuestAccessToken('meeting-1', renew: true),
        isNull,
      );
    });

    test('따로 둔 토큰을 갱신하는 중 인증 서버에 닿지 않으면 그 오류를 던지고 따로 둔 것은 둔다', () async {
      final container = await bootGuest();
      final notifier = container.read(authProvider.notifier);
      await notifier.keepGuestForImport(login: meetingLogin);
      harness.server.reply = TokenReply.unavailable;

      await expectLater(
        notifier.keptGuestAccessToken('meeting-1', renew: true),
        throwsA(isA<OAuthRefreshUnavailable>()),
      );
      expect(await store.read('meeting-1'), isNotNull);
    });

    test('따로 둔 것을 지우면서 리프레시 토큰도 폐기하고, 폐기하지 못해도 지운다', () async {
      final container = await bootGuest();
      final notifier = container.read(authProvider.notifier);
      await notifier.keepGuestForImport(login: meetingLogin);
      harness.server.revokeFails = true;

      await notifier.dropKeptGuest('meeting-1', endSession: true);

      expect(harness.server.revoked, ['rt-guest']);
      expect(await const FlutterSecureStorage().read(key: kept), isNull);
    });

    test(
      '게스트로 계속하기는 따로 둔 토큰을 로그인 토큰으로 되돌려 그 모임의 게스트가 되고 따로 둔 것을 지운다',
      () async {
        final container = await bootGuest();
        final notifier = container.read(authProvider.notifier);
        await notifier.keepGuestForImport(login: meetingLogin);
        await notifier.freshAccessToken();
        expect(container.read(authProvider), isA<AuthUnauthenticated>());

        expect(await notifier.continueAsKeptGuest('meeting-1'), isTrue);

        expect(container.read(currentGuestProvider)?.meetingId, 'meeting-1');
        expect((await harness.storedTokens())?.refreshToken, 'rt-guest');
        expect(await store.read('meeting-1'), isNull);
        expect(
          await notifier.continueAsKeptGuest('meeting-1'),
          isFalse,
          reason: '한 번만',
        );
      },
    );

    test('따로 둔 토큰의 갱신이 거절되면 게스트로 계속하기는 미인증으로 두고 따로 둔 것을 지운다', () async {
      final container = await bootGuest();
      final notifier = container.read(authProvider.notifier);
      await notifier.keepGuestForImport(login: meetingLogin);
      await notifier.freshAccessToken();
      await harness.tokenStore.clear();
      await store.keep(
        'meeting-1',
        testTokens(
          guestJwt(testGuest, expiresIn: const Duration(seconds: -1)),
          'rt-gone',
        ),
      );
      harness.server.reply = TokenReply.invalidGrant;

      expect(await notifier.continueAsKeptGuest('meeting-1'), isFalse);

      expect(container.read(authProvider), isA<AuthUnauthenticated>());
      expect(await store.read('meeting-1'), isNull);
      expect(await harness.storedTokens(), isNull);
    });
  });
}
