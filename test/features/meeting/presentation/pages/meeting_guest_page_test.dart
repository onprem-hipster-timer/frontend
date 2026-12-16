import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momeet/app_route.dart';
import 'package:momeet/core/providers/auth_provider.dart';
import 'package:momeet/core/providers/browser_provider.dart';
import 'package:momeet/core/providers/retry_policy.dart';
import 'package:momeet/core/providers/timezone_provider.dart';
import 'package:momeet/core/turnstile/turnstile.dart';
import 'package:momeet/features/meeting/presentation/pages/meeting_page.dart';
import 'package:momeet/features/meeting/presentation/widgets/meeting_login_panel.dart';
import 'package:momeet/shared/providers/api_providers.dart';
import 'package:momeet/shared/ui/ui.dart';
import 'package:timezone/data/latest.dart' as tz;

import '../../../../helpers/fake_rest_clients.dart';
import '../../../../helpers/fake_turnstile.dart';
import '../../../../helpers/auth_harness.dart';
import '../../guest_fixtures.dart';
import '../../meeting_fixtures.dart';
import '../../meeting_grid_finders.dart';

/// 서울 2027년 3월 [day]일 [hour]시의 UTC 시각
DateTime seoul(int day, int hour) => DateTime.utc(2027, 3, day, hour - 9);

/// 모임 meeting-1의 게스트(민수)가 자기 모임 화면을 연다
void main() {
  late AuthTestHarness harness;
  late FakeMeetingsClient meetings;
  late FakeGuestsClient guests;
  late FakeUsersClient users;
  late FakeTurnstiles turnstiles;

  setUpAll(() async {
    tz.initializeTimeZones();
    await initializeDateFormatting('ko');
  });

  setUp(() async {
    harness = await AuthTestHarness.create();
    await harness.stubGuestSession();
    await harness.prefs.setString(guestMeetingKey, 'guest-uid meeting-1');
    meetings =
        FakeMeetingsClient(meeting: makeMeeting().copyWith(allowGuests: true))
          ..guestName = '민수'
          ..availability = [
            availabilityOf(
              'owner',
              name: '지현',
              owner: true,
              slots: [(seoul(1, 9), seoul(1, 12))],
            ),
            availabilityOf(
              'b',
              name: '서연',
              slots: [(seoul(1, 9), seoul(1, 11))],
            ),
          ];
    guests = FakeGuestsClient();
    users = FakeUsersClient(consentRequired: false);
    turnstiles = FakeTurnstiles();
  });

  Future<void> pumpGuest(
    WidgetTester tester, {
    Size size = const Size(1280, 900),
    bool turnstile = true,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: '/meetings/meeting-1',
      routes: [
        GoRoute(
          path: AppRoute.login.path,
          name: AppRoute.login.name,
          builder: (context, state) => const Text('로그인 화면'),
        ),
        GoRoute(
          path: AppRoute.meeting.path,
          name: AppRoute.meeting.name,
          builder: (context, state) =>
              MeetingPage(meetingId: state.pathParameters['meetingId']!),
        ),
      ],
    );
    final scope = ProviderContainer(
      retry: appRetry,
      overrides: [
        ...harness.overrides,
        meetingsApiProvider.overrideWithValue(meetings),
        visibilityApiProvider.overrideWithValue(FakeVisibilityClient()),
        guestsApiProvider.overrideWithValue(guests),
        usersApiProvider.overrideWithValue(users),
        timezoneProvider.overrideWith(() => FixedTimezone('Asia/Seoul')),
        appOriginProvider.overrideWithValue('https://app.example.com'),
        if (turnstile)
          turnstiles.override
        else
          turnstileFactoryProvider.overrideWithValue(null),
      ],
    );
    addTearDown(scope.dispose);
    // 앱의 요청 파이프라인처럼 거절을 인증 상태에 적는다
    meetings.onRefused = scope.read(authProvider.notifier).guestRefused;
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: scope,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  ProviderContainer container(WidgetTester tester) =>
      ProviderScope.containerOf(tester.element(find.byType(MeetingPage)));

  testWidgets('시간을 답해 둔 게스트는 회원처럼 모두의 시간을 보며 시작하고 수정하기로 칠한다', (tester) async {
    meetings.availability.add(
      availabilityOf(
        'g',
        name: '민수',
        guest: true,
        slots: [(seoul(1, 9), seoul(1, 10))],
      ),
    );
    await pumpGuest(tester);
    final edit = find.widgetWithText(FilledButton, '수정하기');

    expect(find.text('모두의 시간'), findsOneWidget);
    expect(edit, findsOneWidget);

    await tester.ensureVisible(edit);
    await tester.pumpAndSettle();
    await tester.tap(edit);
    await tester.pumpAndSettle();

    expect(find.text('내 시간 선택하기'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, '저장하기'), findsOneWidget);
  });

  testWidgets('처음 그릴 때 게스트 이름으로 한 번 참여하고 회원처럼 격자·참여자·추천 시간을 보인다', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpGuest(tester);

    expect(meetings.participations, ['민수']);
    expect(meetings.reads, ['meeting-1']);
    expect(find.widgetWithText(AppBar, '팀 회의'), findsOneWidget);
    expect(find.bySemanticsLabel('민수, 게스트, 나'), findsOneWidget);
    expect(find.bySemanticsLabel('지현, 주인'), findsOneWidget);
    expect(find.text('추천 시간'), findsOneWidget);
    expect(find.text('게스트 민수로 진행 중입니다'), findsOneWidget);
    expect(find.byType(MeetingLoginPanel), findsNothing);
    expect(users.reads, 0, reason: '회원 경로는 부르지 않는다');
    semantics.dispose();
  });

  testWidgets('좁으면 게스트 줄은 격자 앞의 상자 없는 한 줄이고 로그아웃이 그 줄 끝에 있다', (tester) async {
    await pumpGuest(tester, size: const Size(360, 800));

    final line = find.text('게스트 민수로 진행 중입니다');
    expect(find.ancestor(of: line, matching: find.byType(Card)), findsNothing);
    expect(
      tester.getTopLeft(line).dy,
      lessThan(tester.getTopLeft(find.text('내 시간 선택하기')).dy),
    );
    final signOut = find.text('로그아웃');
    expect(
      (tester.getCenter(signOut).dy - tester.getCenter(line).dy).abs(),
      lessThan(8),
    );

    await tester.tap(signOut);
    await tester.pumpAndSettle();
    expect(find.textContaining('민수'), findsNothing);
  });

  for (final (name, size) in [
    ('넓으면', const Size(1280, 900)),
    ('좁으면', const Size(400, 900)),
  ]) {
    testWidgets('$name 계정 자리에 로그아웃과 안전한 정규 유저로 바꾸기가 함께 있고 수정하기는 막혀 있다', (
      tester,
    ) async {
      await pumpGuest(tester, size: size);

      expect(find.text('로그아웃'), findsOneWidget);
      expect(find.text('안전한 정규 유저로 바꾸기'), findsOneWidget);
      final edit = find.ancestor(
        of: find.text('수정하기'),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      );
      expect(tester.widget<ButtonStyleButton>(edit).enabled, isFalse);
      expect(find.byTooltip('모임을 만든 사람만 수정할 수 있어요'), findsOneWidget);
    });
  }

  testWidgets('게스트가 보는 추천 시간 카드에는 달력 단추가 없다', (tester) async {
    await pumpGuest(tester);

    expect(find.text('3월 1일 (월)'), findsWidgets);
    expect(find.text('내 달력에 넣기'), findsNothing);
  });

  testWidgets('칠하면 참여해 받은 내 참여자로 저장한다', (tester) async {
    await pumpGuest(tester);

    await tester.tapAt(cellCenter(tester, '3월 2일 (화) 9:00 ~ 9:30'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();

    expect(meetings.participations, ['민수'], reason: '다시 참여하지 않는다');
    final (participantId, slots) = meetings.puts.single;
    expect(participantId, 'participant-guest');
    expect(slots.single.startTime, seoul(2, 9));
    expect(find.text('자동 저장됐어요'), findsOneWidget);
  });

  testWidgets('이미 참여한 게스트가 다시 열면 그 참여자를 그대로 쓴다', (tester) async {
    meetings.availability.add(
      availabilityOf(
        'participant-guest',
        name: '민수',
        guest: true,
        slots: [(seoul(1, 9), seoul(1, 10))],
      ),
    );
    await pumpGuest(tester);

    expect(
      meetings.availability.where((e) => e.participant.isGuest),
      hasLength(1),
    );
    expect(cellData('3월 1일 (월) 9:00 ~ 9:30').value, '가능');
  });

  testWidgets('로그아웃하면 세션을 끝내고 방문자 화면으로 바뀐다', (tester) async {
    await pumpGuest(tester);

    await tester.tap(find.text('로그아웃'));
    await tester.pumpAndSettle();

    expect(harness.server.revoked, ['rt-guest']);
    expect(find.byType(MeetingLoginPanel), findsOneWidget);
    expect(find.textContaining('민수'), findsNothing);
  });

  testWidgets('보는 중에 게스트 세션이 끝나면 그 자리에서 방문자 화면으로 바뀐다', (tester) async {
    await pumpGuest(tester);
    harness.server.reply = TokenReply.invalidGrant;

    await tester.runAsync(
      () => container(tester).read(authProvider.notifier).refreshAccessToken(),
    );
    await tester.pumpAndSettle();

    expect(find.byType(MeetingLoginPanel), findsOneWidget);
    expect(find.text('3명 참여 중'), findsOneWidget);
  });

  testWidgets('확인 위젯이 없는 환경이면 편집과 약관 동의 대신 로그아웃 길만 둔다', (tester) async {
    meetings.participateError = guestError(428, 'ConsentRequiredError');
    await pumpGuest(tester, turnstile: false);

    expect(find.text('동의하고 계속하기'), findsNothing);
    expect(find.text('로그아웃'), findsOneWidget);

    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(find.text('게스트 민수로 진행 중입니다'), findsOneWidget);
    expect(find.widgetWithText(TextButton, '편집'), findsNothing);
  });

  group('거절', () {
    testWidgets('약관이 바뀌었으면(428) 다시 동의를 받고 이어서 불러온다', (tester) async {
      meetings.participateError = guestError(428, 'ConsentRequiredError');
      guests.consentVersion = '2026-12-01';
      await pumpGuest(tester);

      expect(find.text('약관이 바뀌었습니다. 계속하려면 다시 동의해 주세요.'), findsOneWidget);
      final agree = find.widgetWithText(FilledButton, '동의하고 계속하기');
      expect(tester.widget<FilledButton>(agree).onPressed, isNull);

      await tester.tap(find.text('전체 동의'));
      await tester.pumpAndSettle();
      await tester.tap(agree);
      await tester.pumpAndSettle();

      expect(guests.log, [
        'consent GET',
        'consent PUT',
      ], reason: '이름을 찾지 않고 지금 약관 버전을 받아 동의한다');
      expect(turnstiles.issued, isEmpty, reason: '확인 상자의 토큰을 쓰지 않는다');
      final (consent, token) = guests.consents.single;
      expect(token, isNull, reason: '동의 기록에는 토큰을 담지 않는다');
      expect(consent.version, '2026-12-01');
      expect(meetings.participations, ['민수', '민수']);
      expect(find.text('게스트 민수로 진행 중입니다'), findsOneWidget);
    });

    for (final (name, refuse) in [
      (
        '참여가',
        (FakeMeetingsClient m) =>
            m.participateError = guestError(428, 'ConsentRequiredError'),
      ),
      (
        '모임 조회가',
        (FakeMeetingsClient m) =>
            m.readError = guestError(428, 'ConsentRequiredError'),
      ),
    ]) {
      testWidgets('$name 약관 동의를 요구해 동의한 뒤 다시 불러오는 동안 오류 대신 불러오는 중을 보인다', (
        tester,
      ) async {
        refuse(meetings);
        await pumpGuest(tester);
        meetings.readError = null;
        final gate = Completer<void>();
        meetings.availabilityGate = gate;
        await tester.tap(find.text('전체 동의'));
        await tester.pumpAndSettle();

        await tester.tap(find.widgetWithText(FilledButton, '동의하고 계속하기'));
        for (var i = 0; i < 30; i++) {
          await tester.pump(const Duration(milliseconds: 16));
          expect(find.text('모임을 불러오지 못했습니다'), findsNothing);
        }
        expect(find.byType(AppLoading), findsOneWidget);

        gate.complete();
        await tester.pumpAndSettle();
        expect(find.text('게스트 민수로 진행 중입니다'), findsOneWidget);
      });
    }

    testWidgets('동의하는 사이 약관이 또 바뀌면 알리고 체크를 지운다', (tester) async {
      meetings.participateError = guestError(428, 'ConsentRequiredError');
      guests.consentError = guestError(409, 'ConsentVersionMismatchError');
      await pumpGuest(tester);
      await tester.tap(find.text('전체 동의'));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(FilledButton, '동의하고 계속하기'));
      await tester.pumpAndSettle();

      expect(find.text('약관이 바뀌었습니다. 바뀐 내용을 확인하고 다시 동의해 주세요'), findsOneWidget);
      expect(
        tester
            .widget<FilledButton>(
              find.widgetWithText(FilledButton, '동의하고 계속하기'),
            )
            .onPressed,
        isNull,
      );
    });

    testWidgets('다시 동의할 때마다 약관 버전을 새로 받아 마지막에 받은 버전으로 남긴다', (tester) async {
      meetings.participateError = guestError(428, 'ConsentRequiredError');
      guests.consentError = guestError(409, 'ConsentVersionMismatchError');
      await pumpGuest(tester);
      await tester.tap(find.text('전체 동의'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, '동의하고 계속하기'));
      await tester.pumpAndSettle();

      guests.consentVersion = '2026-12-01';
      await tester.tap(find.text('전체 동의'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, '동의하고 계속하기'));
      await tester.pumpAndSettle();

      expect(guests.consents.map((c) => c.$1.version), [
        '2026-11-13',
        '2026-12-01',
      ]);
      expect(find.text('게스트 민수로 진행 중입니다'), findsOneWidget);
    });

    testWidgets('동의하지 않으면 로그아웃해 방문자 화면이 된다', (tester) async {
      meetings.participateError = guestError(428, 'ConsentRequiredError');
      await pumpGuest(tester);

      await tester.tap(find.text('동의하지 않고 로그아웃'));
      await tester.pumpAndSettle();

      expect(find.byType(MeetingLoginPanel), findsOneWidget);
      expect(guests.consents, isEmpty);
    });

    testWidgets('거절됐는데(403) 세션이 남았으면 지금은 게스트로 볼 수 없다고 하고 다시 시도한다', (
      tester,
    ) async {
      meetings.readError = guestError(403, 'GuestAccessDeniedError');
      await pumpGuest(tester);

      expect(find.text('지금은 게스트로 이 모임을 볼 수 없습니다'), findsOneWidget);
      expect(find.textContaining('다시 열리면 남긴 시간 그대로'), findsOneWidget);
      expect(container(tester).read(currentGuestProvider), isNotNull);

      meetings.readError = null;
      await tester.tap(find.text('다시 시도'));
      await tester.pumpAndSettle();
      expect(find.text('게스트 민수로 진행 중입니다'), findsOneWidget);
    });

    testWidgets('거절됐는데(403) 세션도 끝났으면 게스트가 지워졌다고 알리고 방문자 화면이 된다', (
      tester,
    ) async {
      meetings.readError = guestError(403, 'GuestAccessDeniedError');
      // 저장된 토큰으로 게스트가 되고, 세션을 확인하면 게스트 계정이 지워져 있다
      harness.server.reply = TokenReply.accessDenied;
      await pumpGuest(tester);

      expect(find.text('이 모임의 게스트 정보가 지워졌습니다'), findsOneWidget);
      expect(find.byType(MeetingLoginPanel), findsOneWidget);
      expect(await harness.storedTokens(), isNull);
      expect(harness.prefs.getString(guestMeetingKey), isNull);
    });

    testWidgets('칠한 것을 저장하다 거절되면(403) 다시 불러와 게스트를 받지 않는다고 보인다', (tester) async {
      await pumpGuest(tester);
      meetings
        ..putError = guestError(403, 'GuestAccessDeniedError')
        ..readError = guestError(403, 'GuestAccessDeniedError');

      await tester.tapAt(cellCenter(tester, '3월 2일 (화) 9:00 ~ 9:30'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(find.text('저장하지 못했어요'), findsNothing);
      expect(find.text('지금은 게스트로 이 모임을 볼 수 없습니다'), findsOneWidget);
    });

    testWidgets('칠한 것을 저장하다 거절된 뒤에는 Ctrl+Z를 눌러도 되돌려 다시 보내지 않는다', (
      tester,
    ) async {
      await pumpGuest(tester);
      meetings.putError = guestError(403, 'GuestAccessDeniedError');
      await tester.tapAt(cellCenter(tester, '3월 2일 (화) 9:00 ~ 9:30'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('지금은 게스트로 이 모임을 볼 수 없습니다'), findsOneWidget);
      expect(meetings.puts, hasLength(1));

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(meetings.puts, hasLength(1));
      expect(find.text('지금은 게스트로 이 모임을 볼 수 없습니다'), findsOneWidget);
    });

    testWidgets('칠한 것을 저장하다 거절됐는데(403) 세션도 끝났으면 게스트가 지워졌다고 알리고 방문자 화면이 된다', (
      tester,
    ) async {
      harness.server.reply = TokenReply.accessDenied;
      await pumpGuest(tester);
      meetings
        ..putError = guestError(403, 'GuestAccessDeniedError')
        ..readError = guestError(403, 'GuestAccessDeniedError');

      await tester.tapAt(cellCenter(tester, '3월 2일 (화) 9:00 ~ 9:30'));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();

      expect(find.text('이 모임의 게스트 정보가 지워졌습니다'), findsOneWidget);
      expect(find.byType(MeetingLoginPanel), findsOneWidget);
    });
  });

  group('편집', () {
    Future<void> openEdit(WidgetTester tester) async {
      await tester.tap(find.widgetWithText(TextButton, '편집'));
      await tester.pumpAndSettle();
    }

    final confirm = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.widgetWithText(FilledButton, '지우기'),
    );

    Future<void> tapDelete(WidgetTester tester) async {
      await tester.tap(find.widgetWithText(FilledButton, '지우기').first);
      await tester.pumpAndSettle();
    }

    testWidgets('편집 시트는 닉네임을 보이고 바꾸려면 정규 유저가 되어야 한다고 알린다', (tester) async {
      await pumpGuest(tester);
      await openEdit(tester);

      final sheet = find.byType(BottomSheet);
      expect(
        find.descendant(of: sheet, matching: find.text('민수')),
        findsOneWidget,
      );
      expect(find.text('닉네임은 정규 유저가 되면 바꿀 수 있습니다.'), findsOneWidget);
      expect(find.byType(TextField), findsNothing, reason: '닉네임은 고칠 수 없다');
    });

    testWidgets('편집 시트에서 정규 유저로 바꾸기를 누르면 확인 상자의 토큰 없이 시트를 닫고 무엇이 바뀌는지 묻는다', (
      tester,
    ) async {
      await pumpGuest(tester);
      await openEdit(tester);

      await tester.tap(
        find.descendant(
          of: find.byType(BottomSheet),
          matching: find.text('안전한 정규 유저로 바꾸기'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('게스트 정보 편집'), findsNothing);
      expect(find.text('로그인하고 옮기기'), findsOneWidget);
      expect(turnstiles.issued, isEmpty);
      expect(guests.deletes, isEmpty);
    });

    testWidgets('지우기를 누르면 되돌릴 수 없다고 한 번 더 묻고 아직 보내지 않는다', (tester) async {
      await pumpGuest(tester);
      await openEdit(tester);

      await tapDelete(tester);

      expect(find.text('게스트 계정 삭제'), findsOneWidget);
      expect(
        find.text('이 모임에 남긴 내 시간과 닉네임이 지워집니다. 지운 뒤에는 되돌릴 수 없습니다.'),
        findsOneWidget,
      );
      expect(guests.deletes, isEmpty);
    });

    testWidgets('확인 창에서 취소하면 시트로 돌아오고 보내지 않는다', (tester) async {
      await pumpGuest(tester);
      await openEdit(tester);
      await tapDelete(tester);

      await tester.tap(find.widgetWithText(TextButton, '취소'));
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('게스트 계정 지우기'), findsOneWidget);
      expect(guests.deletes, isEmpty);
      expect(turnstiles.issued, isEmpty);
      expect(container(tester).read(currentGuestProvider), isNotNull);
    });

    testWidgets('확인하면 시트의 토큰으로 바로 지우고 알린 뒤 세션을 끝낸다', (tester) async {
      await pumpGuest(tester);
      await openEdit(tester);
      await tapDelete(tester);

      await tester.tap(confirm);
      await tester.pumpAndSettle();

      expect(guests.deletes, ['token-1']);
      expect(find.text('게스트 계정을 지웠습니다'), findsOneWidget);
      expect(find.text('되돌리기'), findsNothing);
      expect(harness.server.revoked, ['rt-guest']);
      expect(await harness.storedTokens(), isNull);
      expect(find.byType(MeetingLoginPanel), findsOneWidget);
    });

    testWidgets('확인을 두 번 눌러도 한 번만 보낸다', (tester) async {
      await pumpGuest(tester);
      await openEdit(tester);
      await tapDelete(tester);

      await tester.tap(confirm);
      await tester.pump();
      await tester.tap(confirm, warnIfMissed: false);
      await tester.pumpAndSettle();

      expect(guests.deletes, ['token-1']);
      expect(find.byType(MeetingLoginPanel), findsOneWidget);
    });

    testWidgets('지우는 동안에는 시트가 남아 보내는 중이다', (tester) async {
      await pumpGuest(tester);
      await openEdit(tester);
      final gate = guests.deleteGate = Completer<void>();
      await tapDelete(tester);

      await tester.tap(confirm);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('게스트 계정 지우기'), findsOneWidget);
      final submit = find.descendant(
        of: find.byType(AppFormActionBar),
        matching: find.byType(FilledButton),
      );
      expect(tester.widget<FilledButton>(submit).onPressed, isNull);

      gate.complete();
      await tester.pumpAndSettle();
      expect(guests.deletes, ['token-1']);
    });

    testWidgets('지운 뒤 방문자 화면의 참여자 수는 나를 뺀 수다', (tester) async {
      await pumpGuest(tester);
      await openEdit(tester);
      final gate = guests.deleteGate = Completer<void>();
      await tapDelete(tester);

      await tester.tap(confirm);
      await tester.pump();
      meetings.availability.removeWhere((e) => e.participant.isGuest);
      gate.complete();
      await tester.pumpAndSettle();

      expect(find.text('2명 참여 중'), findsOneWidget);
    });

    testWidgets('지우지 못하면 시트에 까닭을 보이고 게스트로 남는다', (tester) async {
      guests.deleteError = guestError(403, 'GuestVerificationFailedError');
      await pumpGuest(tester);
      await openEdit(tester);
      await tapDelete(tester);

      await tester.tap(confirm);
      await tester.pumpAndSettle();

      expect(guests.deletes, ['token-1']);
      expect(find.text('게스트 계정 지우기'), findsOneWidget);
      expect(find.text('사람인지 확인하지 못했습니다. 다시 시도해 주세요'), findsOneWidget);
      expect(container(tester).read(currentGuestProvider), isNotNull);
      expect(harness.server.revoked, isEmpty);
    });
  });
}
