import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momeet/core/analytics/analytics_consent.dart';
import 'package:momeet/core/auth/oauth/oauth_session.dart';
import 'package:momeet/core/auth/sign_in_callback.dart';
import 'package:momeet/core/providers/account_scope.dart';
import 'package:momeet/core/providers/auth_provider.dart';
import 'package:momeet/core/providers/browser_provider.dart';
import 'package:momeet/core/providers/kept_guest_session_store.dart';
import 'package:momeet/core/providers/retry_policy.dart';
import 'package:momeet/core/providers/timezone_provider.dart';
import 'package:momeet/features/auth/presentation/pages/login_page.dart';
import 'package:momeet/features/timer/presentation/providers/timer_providers.dart';
import 'package:momeet/router.dart';
import 'package:momeet/core/auth/oauth/oauth_token_store.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:momeet/shared/providers/api_providers.dart';
import 'package:timezone/data/latest.dart' as tz;

import '../../helpers/fake_rest_clients.dart';
import '../../helpers/fake_turnstile.dart';
import '../../helpers/auth_harness.dart';
import 'guest_fixtures.dart';
import 'meeting_fixtures.dart';

/// 서울 2027년 3월 [day]일 [hour]시의 UTC 시각
DateTime seoul(int day, int hour) => DateTime.utc(2027, 3, day, hour - 9);

/// backend처럼 옮긴다: 게스트 참여자를 지우고 그 시간을 회원의 참여자(없으면 새로 만든다)에 합친다
class _ServerMeetings extends FakeMeetingsClient {
  _ServerMeetings({super.meeting});

  /// 받은 옮기기 요청의 게스트 JWT
  final tokens = <String>[];

  @override
  Future<AvailabilityRead> importGuestV1MeetingsMeetingIdGuestImportPost({
    required String meetingId,
    required GuestImport body,
    String? timezone,
    RequestOptions? options,
  }) async {
    tokens.add(body.guestToken);
    final guest = availability.firstWhere((e) => e.participant.isGuest);
    availability.remove(guest);
    final at = availability.indexWhere((e) => e.participant.userId == userId);
    final merged = AvailabilityRead(
      participant: at >= 0
          ? availability[at].participant
          : ParticipantRead(
              id: 'participant-$userId',
              meetingId: meetingId,
              displayName: '지현',
              createdAt: DateTime.utc(2027),
              isOwner: false,
              userId: userId,
            ),
      timeSlots: [
        if (at >= 0) ...availability[at].timeSlots,
        ...guest.timeSlots,
      ],
    );
    if (at >= 0) {
      availability[at] = merged;
    } else {
      availability.add(merged);
    }
    return merged;
  }
}

void main() {
  late AuthTestHarness harness;
  late _ServerMeetings meetings;

  setUpAll(() async {
    tz.initializeTimeZones();
    await initializeDateFormatting('ko');
  });

  setUp(() async {
    harness = await AuthTestHarness.create();
    await harness.stubGuestSession();
    await harness.prefs.setString(guestMeetingKey, 'guest-uid meeting-1');
    meetings =
        _ServerMeetings(meeting: makeMeeting().copyWith(allowGuests: true))
          ..guestName = '민수'
          ..availability = [
            availabilityOf(
              'b',
              name: '서연',
              slots: [(seoul(1, 9), seoul(1, 11))],
            ),
            availabilityOf(
              'participant-guest',
              name: '민수',
              guest: true,
              slots: [(seoul(1, 10), seoul(1, 12))],
            ),
          ];
  });

  /// 모임에 따로 둔 게스트 토큰의 리프레시 토큰
  Future<String?> keptRefreshToken(WidgetTester tester) async =>
      (await tester.runAsync(
        () => const KeptGuestSessionStore(
          FlutterSecureStorage(),
        ).read('meeting-1'),
      ))?.refreshToken;

  Future<void> pumpAWhile(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  GoRouter routerOf(WidgetTester tester) => ProviderScope.containerOf(
    tester.element(find.byType(Router<Object>)),
  ).read(routerProvider);

  String location(WidgetTester tester) =>
      routerOf(tester).routerDelegate.currentConfiguration.uri.toString();

  /// 실제 앱처럼 계정이 바뀌면 컨테이너와 라우터를 새로 만들고([AccountScope]), 새 라우터는 브라우저 주소에서
  /// 시작한다. 브라우저 주소는 웹 엔진처럼 라우터가 알린 경로를 따른다
  /// [at]은 앱이 뜰 때의 브라우저 주소다. [web]이면 로그인 화면이 바로 로그인을 시작한다
  Future<void> pumpApp(
    WidgetTester tester, {
    String at = '/meetings/meeting-1',
    bool web = false,
  }) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var address = at;
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.navigation, (call) async {
      if (call.method == 'routeInformationUpdated') {
        final args = call.arguments as Map<Object?, Object?>;
        address = (args['uri'] ?? args['location'])! as String;
      }
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(SystemChannels.navigation, null),
    );
    await tester.pumpWidget(
      AccountScope(
        createContainer: () => ProviderContainer(
          retry: appRetry,
          overrides: [
            ...harness.overrides,
            browserRouteProvider.overrideWith((ref) => address),
            meetingsApiProvider.overrideWithValue(meetings),
            visibilityApiProvider.overrideWithValue(FakeVisibilityClient()),
            guestsApiProvider.overrideWithValue(FakeGuestsClient()),
            usersApiProvider.overrideWithValue(
              FakeUsersClient(consentRequired: false),
            ),
            timezoneProvider.overrideWith(() => FixedTimezone('Asia/Seoul')),
            appOriginProvider.overrideWithValue('https://app.example.com'),
            isWebProvider.overrideWithValue(web),
            timerWsClientProvider.overrideWithValue(null),
            analyticsConsentBridgeProvider.overrideWithValue(
              InMemoryAnalyticsConsentBridge(),
            ),
            FakeTurnstiles().override,
          ],
        ),
        child: Consumer(
          builder: (context, ref, _) =>
              MaterialApp.router(routerConfig: ref.watch(routerProvider)),
        ),
      ),
    );
    await pumpAWhile(tester);
  }

  /// 회원으로 로그인하고 로그인 콜백이 모임으로 돌려보내 앱이 새로 뜬 것처럼 한다
  Future<void> signInAsMember(WidgetTester tester) async {
    await tester.runAsync(
      () => OAuthTokenStore(
        const FlutterSecureStorage(),
      ).save(testTokens(testJwt(), 'rt-member')),
    );
    await tester.runAsync(harness.restart);
    meetings
      ..guestName = null
      ..userId = testUser.id;
    await tester.pumpWidget(const SizedBox());
    await pumpApp(tester);
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await pumpAWhile(tester);
  }

  Future<void> chooseUpgrade(WidgetTester tester) async {
    await tester.tap(find.text('안전한 정규 유저로 바꾸기'));
    await pumpAWhile(tester);
    await tester.tap(find.text('로그인하고 옮기기'));
    await pumpAWhile(tester);
  }

  testWidgets('게스트가 로그인하고 옮기기를 고르면 게스트 토큰을 따로 두고 로그인으로 가며, 회원으로 로그인해 모임으로 돌아오면 '
      '게스트 시간을 한 번 옮겨 참여자는 회원 하나다', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpApp(tester);
    final guestAccess = harness.accessToken;
    expect(find.text('게스트 민수로 진행 중입니다'), findsOneWidget);

    await chooseUpgrade(tester);

    expect(find.byType(LoginPage), findsOneWidget);
    expect(
      location(tester),
      '${AppRoute.login.path}?redirect=${Uri.encodeComponent('/meetings/meeting-1')}',
    );
    expect(await keptRefreshToken(tester), 'rt-guest');
    expect(await tester.runAsync(harness.storedTokens), isNull);
    expect(harness.server.paths, isEmpty, reason: '인증 서버에 요청하지 않고 로그인으로 간다');

    // 따로 둔 게스트 토큰은 그대로인 채 회원으로 돌아온다
    await signInAsMember(tester);

    expect(location(tester), '/meetings/meeting-1');
    expect(meetings.tokens, [guestAccess], reason: '따로 둔 게스트 토큰으로 한 번');
    expect(find.text('게스트로 넣은 시간을 계정으로 옮겼어요'), findsOneWidget);
    expect(find.bySemanticsLabel('지현, 나'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^민수')), findsNothing);
    expect(await keptRefreshToken(tester), isNull);
    expect(harness.server.revoked, ['rt-guest']);
    semantics.dispose();
  });

  testWidgets('편집 시트에서 정규 유저로 바꾸기를 골라도 계정 줄과 같이 게스트 토큰을 따로 두고 로그인으로 간다', (
    tester,
  ) async {
    await pumpApp(tester);
    await tester.tap(find.widgetWithText(TextButton, '편집'));
    await pumpAWhile(tester);
    final sheet = find.byType(BottomSheet);
    expect(
      find.descendant(of: sheet, matching: find.text('민수')),
      findsOneWidget,
    );

    await tester.tap(
      find.descendant(of: sheet, matching: find.text('안전한 정규 유저로 바꾸기')),
    );
    await pumpAWhile(tester);
    await tester.tap(find.text('로그인하고 옮기기'));
    await pumpAWhile(tester);

    expect(find.byType(LoginPage), findsOneWidget);
    expect(
      location(tester),
      '${AppRoute.login.path}?redirect=${Uri.encodeComponent('/meetings/meeting-1')}',
    );
    expect(await keptRefreshToken(tester), 'rt-guest');
    expect(await tester.runAsync(harness.storedTokens), isNull);
  });

  testWidgets(
    '게스트의 ID 토큰이 있으면 옮기기를 고를 때 인증 서버의 로그아웃 주소를 거쳐, 페이지가 새로 뜨면 게스트 선택 없이 '
    '모임 로그인을 시작하고, 회원으로 돌아오면 따로 둔 게스트 토큰으로 시간을 옮긴다',
    (tester) async {
      await tester.runAsync(
        () => harness.addIdToken(testIdToken(sub: 'guest-uid')),
      );
      await pumpApp(tester, web: true);
      final guestAccess = harness.accessToken;

      await chooseUpgrade(tester);

      final out = harness.redirects.single;
      expect(out.path, '/oauth2/sessions/logout');
      expect(
        out.queryParameters['id_token_hint'],
        testIdToken(sub: 'guest-uid'),
      );
      expect(
        out.queryParameters['post_logout_redirect_uri'],
        'https://app.example.com/oauth/callback',
      );
      expect(find.byType(LoginPage), findsNothing, reason: '로그인은 돌아온 뒤에 시작한다');
      expect(await keptRefreshToken(tester), 'rt-guest');

      // 인증 서버가 콜백 주소로 돌려보내 페이지가 새로 뜬다. 앱이 뜨기 전에 콜백을 처리한다
      await tester.runAsync(harness.restart);
      final callback = ProviderContainer(
        overrides: [
          ...harness.overrides,
          isWebProvider.overrideWithValue(true),
          appOriginProvider.overrideWithValue('https://app.example.com'),
        ],
      );
      addTearDown(callback.dispose);
      final next = await tester.runAsync(
        () => completeSignInCallback(
          Uri.parse(
            'https://app.example.com/#/oauth/callback?state=${out.queryParameters['state']}',
          ),
          () => callback.read(oauthSessionProvider),
          harness.prefs,
        ),
      );
      await tester.pumpWidget(const SizedBox());
      await pumpApp(tester, at: next!, web: true);

      expect(find.byType(LoginPage), findsOneWidget);
      final login = harness.redirects.last;
      expect(login.path, '/oauth2/auth');
      expect(login.queryParameters, isNot(contains('guest_meeting')));
      expect(login.queryParametersAll['prompt'], ['login']);
      expect(await keptRefreshToken(tester), 'rt-guest');

      await signInAsMember(tester);

      expect(location(tester), '/meetings/meeting-1');
      expect(meetings.tokens, [guestAccess], reason: '따로 둔 게스트 토큰으로 한 번');
      expect(find.text('게스트로 넣은 시간을 계정으로 옮겼어요'), findsOneWidget);
      expect(await keptRefreshToken(tester), isNull);
    },
  );

  testWidgets(
    '게스트의 ID 토큰에 sid 클레임이 없으면 옮기기를 고를 때 게스트 토큰을 따로 두고 로그아웃 주소를 거치지 않은 채 '
    '게스트 선택 없는 모임 로그인을 바로 시작한다',
    (tester) async {
      await tester.runAsync(
        () => harness.addIdToken(testIdToken(sub: 'guest-uid', sid: null)),
      );
      await pumpApp(tester, web: true);

      await chooseUpgrade(tester);

      expect(find.byType(LoginPage), findsOneWidget);
      final login = harness.redirects.single;
      expect(login.path, '/oauth2/auth');
      expect(login.queryParameters, isNot(contains('guest_meeting')));
      expect(login.queryParametersAll['prompt'], ['login']);
      expect(
        Uri.parse(login.queryParameters['redirect_uri']!).path,
        '/oauth/callback',
      );
      expect(await keptRefreshToken(tester), 'rt-guest');
      expect(await tester.runAsync(harness.storedTokens), isNull);
    },
  );
}
