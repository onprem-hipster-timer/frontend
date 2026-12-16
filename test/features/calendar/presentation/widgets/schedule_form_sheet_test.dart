import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momeet/core/providers/retry_policy.dart';
import 'package:momeet/features/calendar/presentation/providers/calendar_providers.dart';
import 'package:momeet/features/calendar/presentation/widgets/schedule_form_sheet.dart';
import 'package:momeet/router.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:momeet/shared/providers/api_providers.dart';
import 'package:momeet/shared/providers/friend_providers.dart';
import 'package:momeet/shared/ui/ui.dart';

import '../../../../helpers/fake_rest_clients.dart';
import '../../../../helpers/schedule_fixtures.dart';
import '../../../../helpers/sheet_host.dart';
import '../../../../helpers/timer_fixtures.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ko');
  });

  late FakeSchedulesClient schedules;
  late FakeResourceVisibilityClient visibility;
  late FakeTagsClient tags;
  late GoRouter router;

  /// 달력 일정 목록을 읽은 횟수
  late int listReads;

  // 날짜 고르기 창은 오늘 기준 1년 전~2년 뒤만 받으므로 이번 달 안에서 고른다
  final now = DateTime.now();
  final start = DateTime(now.year, now.month, 10, 9);
  final end = DateTime(now.year, now.month, 10, 10);

  setUp(() {
    schedules = FakeSchedulesClient();
    visibility = FakeResourceVisibilityClient();
    tags = FakeTagsClient([
      makeTagGroup(
        id: 'group-work',
        name: '업무',
        tags: [
          makeTag(id: 'tag-team', name: '팀', groupId: 'group-work'),
          makeTag(id: 'tag-report', name: '보고', groupId: 'group-work'),
        ],
      ),
    ]);
    listReads = 0;
  });

  List<Override> overrides() => [
    schedulesApiProvider.overrideWithValue(schedules),
    visibilityApiProvider.overrideWithValue(visibility),
    tagsApiProvider.overrideWithValue(tags),
    todosApiProvider.overrideWithValue(
      FakeTodosClient(const [], [makeTodoGroup(id: 'group-study', name: '공부')]),
    ),
    friendsProvider.overrideWith(
      (ref) async => [
        makeFriend('friend-1', displayName: '영희'),
        makeFriend('friend-2', displayName: '철수'),
      ],
    ),
    currentSchedulesProvider.overrideWith((ref) async {
      listReads++;
      return const [];
    }),
  ];

  /// 일정 상세 자리. 받은 id를 글자로 보인다
  final detailRoute = GoRoute(
    path: AppRoute.scheduleDetail.path,
    name: AppRoute.scheduleDetail.name,
    builder: (context, state) =>
        Text('일정 상세 ${state.pathParameters['scheduleId']}'),
  );

  Future<void> openCreate(
    WidgetTester tester, {
    DateTime? initialStartTime,
    DateTime? initialEndTime,
    DateTime? initialDate,
    String? initialTitle,
  }) async {
    router = await pumpSheetHost(
      tester,
      overrides: overrides(),
      routes: [detailRoute],
      open: (context) => showScheduleFormSheet(
        context,
        initialStartTime: initialStartTime,
        initialEndTime: initialEndTime,
        initialDate: initialDate,
        initialTitle: initialTitle,
      ),
    );
  }

  Future<void> openEdit(WidgetTester tester, ScheduleRead schedule) async {
    schedules.schedules.add(schedule);
    router = await pumpSheetHost(
      tester,
      overrides: overrides(),
      routes: [detailRoute],
      open: (context) => showScheduleEditSheet(context, schedule),
    );
  }

  Finder viewAction() => find.widgetWithText(SnackBarAction, '일정 보기');

  Finder field(String label) => find.widgetWithText(TextFormField, label);

  String hm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  group('새 일정', () {
    testWidgets('제목이 비면 오류를 보이고 보내지 않는다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);

      expect(find.text('새 일정'), findsOneWidget);
      await tapVisible(tester, find.text('저장'));
      expect(find.text('제목을 입력해주세요'), findsOneWidget);
      expect(schedules.created, isEmpty);
    });

    testWidgets('열면 글 칸에 커서가 없고, 시간·공유 설정·설명·제목 순으로 놓인다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);

      expect(
        find.byWidgetPredicate(
          (w) => w is EditableText && w.focusNode.hasFocus,
        ),
        findsNothing,
      );
      final tops = [
        find.text('시작'),
        find.widgetWithText(ListTile, '공유 설정'),
        field('설명 (선택사항)'),
        field('제목'),
      ].map((f) => tester.getTopLeft(f).dy).toList();
      expect(tops, [...tops]..sort());
    });

    testWidgets('받은 시각을 보이고, 제목·설명을 다듬어 UTC 시각과 함께 보낸 뒤 닫는다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);

      expect(find.textContaining('${start.month}월 10일'), findsNWidgets(2));
      expect(find.textContaining('09:00'), findsOneWidget);
      expect(find.textContaining('10:00'), findsOneWidget);
      await tester.enterText(field('제목'), '  회의  ');
      await tester.enterText(field('설명 (선택사항)'), '  안건 정리  ');
      await tapVisible(tester, find.text('저장'));

      final body = schedules.created.single;
      expect(body.title, '회의');
      expect(body.description, '안건 정리');
      expect(body.startTime, start.toUtc());
      expect(body.startTime.isUtc, isTrue);
      expect(body.endTime, end.toUtc());
      expect(find.text('새 일정'), findsNothing);
      expect(find.text('일정이 생성되었습니다'), findsOneWidget);
    });

    testWidgets('설명이 비면 null로 보낸다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await tester.enterText(field('제목'), '회의');
      await tapVisible(tester, find.text('저장'));

      expect(schedules.created.single.description, isNull);
    });

    testWidgets('날짜만 받으면 그날 지금의 다음 정각부터 1시간으로 잡는다', (tester) async {
      final day = DateTime(now.year, now.month, 12);
      await openCreate(tester, initialDate: day);
      final hour = DateTime.now().hour;
      final next = hour < 23 ? hour + 1 : hour;
      await tester.enterText(field('제목'), '회의');
      await tapVisible(tester, find.text('저장'));

      final body = schedules.created.single;
      expect(body.startTime.toLocal(), DateTime(day.year, day.month, 12, next));
      expect(
        body.endTime.toLocal(),
        DateTime(day.year, day.month, 12, next).add(const Duration(hours: 1)),
      );
    });

    testWidgets('종일을 켜면 시작은 그날 00:00, 종료는 종료일 23:59로 보내고 시각을 숨긴다', (
      tester,
    ) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await tapVisible(tester, find.text('종일'));

      expect(find.text('하루 종일 일정으로 설정됩니다'), findsOneWidget);
      expect(find.textContaining(':'), findsNothing);
      await tester.enterText(field('제목'), '휴가');
      await tapVisible(tester, find.text('저장'));

      final body = schedules.created.single;
      expect(body.startTime.toLocal(), DateTime(now.year, now.month, 10));
      expect(body.endTime.toLocal(), DateTime(now.year, now.month, 10, 23, 59));
    });

    testWidgets('제목을 받으면 채워 열고 그대로 보낼 수 있다', (tester) async {
      await openCreate(
        tester,
        initialStartTime: start,
        initialEndTime: end,
        initialTitle: '팀 회의',
      );
      await tapVisible(tester, find.text('저장'));

      expect(schedules.created.single.title, '팀 회의');
    });

    testWidgets('받은 시각이 그날 00:00부터 마지막 날 23:59까지면 종일로 연다', (tester) async {
      await openCreate(
        tester,
        initialStartTime: DateTime(now.year, now.month, 10),
        initialEndTime: DateTime(now.year, now.month, 11, 23, 59),
      );

      expect(
        tester
            .widget<SwitchListTile>(find.widgetWithText(SwitchListTile, '종일'))
            .value,
        isTrue,
      );
      expect(find.textContaining(':'), findsNothing);
    });

    testWidgets('종료가 시작보다 이르면 오류를 보이고 보내지 않는다', (tester) async {
      await openCreate(tester, initialStartTime: end, initialEndTime: start);

      expect(find.text('종료 시간은 시작 시간보다 늦어야 합니다'), findsOneWidget);
      await tester.enterText(field('제목'), '회의');
      await tapVisible(tester, find.text('저장'));

      expect(find.text('종료 시간은 시작 시간보다 늦어야 합니다'), findsNWidgets(2));
      expect(schedules.created, isEmpty);
    });

    testWidgets('시작을 종료보다 늦은 날로 고르면 종료를 그 1시간 뒤로 민다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await tapVisible(tester, find.textContaining('09:00'));
      await tapVisible(tester, find.text('20'));
      await tapVisible(tester, find.text('확인'));
      await tapVisible(tester, find.text('확인'));
      await tester.enterText(field('제목'), '회의');
      await tapVisible(tester, find.text('저장'));

      final body = schedules.created.single;
      expect(body.startTime.toLocal(), DateTime(now.year, now.month, 20, 9));
      expect(body.endTime.toLocal(), DateTime(now.year, now.month, 20, 10));
    });

    testWidgets('종료를 시작보다 이른 날로 고르면 시작을 그 1시간 앞으로 당긴다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await tapVisible(tester, find.textContaining('10:00'));
      await tapVisible(tester, find.text('5'));
      await tapVisible(tester, find.text('확인'));
      await tapVisible(tester, find.text('확인'));
      await tester.enterText(field('제목'), '회의');
      await tapVisible(tester, find.text('저장'));

      final body = schedules.created.single;
      expect(body.startTime.toLocal(), DateTime(now.year, now.month, 5, 9));
      expect(body.endTime.toLocal(), DateTime(now.year, now.month, 5, 10));
    });

    testWidgets('날짜 고르기를 취소하면 시각을 바꾸지 않는다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await tapVisible(tester, find.textContaining('09:00'));
      await tapVisible(tester, find.text('20'));
      await tapVisible(
        tester,
        find.descendant(
          of: find.byType(DatePickerDialog),
          matching: find.text('취소'),
        ),
      );

      expect(find.textContaining('${start.month}월 10일'), findsNWidgets(2));
      expect(find.textContaining(hm(start)), findsOneWidget);
    });

    testWidgets('보내기에 실패하면 시트를 두고 오류를 알린다', (tester) async {
      schedules.writeError = Exception('서버 오류');
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await tester.enterText(field('제목'), '회의');
      await tapVisible(tester, find.text('저장'));

      expect(find.text('새 일정'), findsOneWidget);
      expect(find.textContaining('일정 생성에 실패했습니다'), findsOneWidget);
    });

    testWidgets('취소는 보내지 않고 닫는다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await tester.enterText(field('제목'), '회의');
      await tapVisible(tester, find.widgetWithText(OutlinedButton, '취소'));

      expect(find.text('새 일정'), findsNothing);
      expect(schedules.created, isEmpty);
    });

    testWidgets('만든 뒤 알림에 일정 보기가 있고, 누르기 전에는 화면을 옮기지 않는다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await tester.enterText(field('제목'), '회의');
      await tapVisible(tester, find.text('저장'));

      expect(viewAction(), findsOneWidget);
      expect(router.state.uri.path, '/');
      expect(find.text('열기'), findsOneWidget);
    });

    testWidgets('닫힌 시트의 알림에서 일정 보기를 누르면 만든 일정의 상세로 간다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await tester.enterText(field('제목'), '회의');
      await tapVisible(tester, find.text('저장'));
      expect(find.text('새 일정'), findsNothing);

      await tester.tap(viewAction());
      await tester.pumpAndSettle();

      expect(router.state.uri.path, '/schedule/schedule-new-1');
      expect(find.text('일정 상세 schedule-new-1'), findsOneWidget);
    });

    testWidgets('보내기에 실패하면 일정 보기가 없다', (tester) async {
      schedules.writeError = Exception('서버 오류');
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await tester.enterText(field('제목'), '회의');
      await tapVisible(tester, find.text('저장'));

      expect(find.textContaining('일정 생성에 실패했습니다'), findsOneWidget);
      expect(find.text('일정 보기'), findsNothing);
    });

    testWidgets('일정을 이어서 두 번 만들면 알림의 일정 보기는 두 번째 일정을 연다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await tester.enterText(field('제목'), '회의');
      await tapVisible(tester, find.text('저장'));
      await tapVisible(tester, find.text('열기'));
      await tester.enterText(field('제목'), '점심');
      await tapVisible(tester, find.text('저장'));

      await tester.tap(viewAction());
      await tester.pumpAndSettle();

      expect(router.state.uri.path, '/schedule/schedule-new-2');
    });

    testWidgets('모임 화면에서 일정을 만든 뒤 알림의 일정 보기를 누르면 상세로 가고, 거기서 뒤로 가면 달력이 나온다', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(800, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      router = GoRouter(
        initialLocation: '/m/meeting-1',
        routes: [
          GoRoute(
            path: '/m/:id',
            builder: (context, state) => Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () => showScheduleFormSheet(
                    context,
                    initialStartTime: start,
                    initialEndTime: end,
                    initialTitle: '팀 모임',
                  ),
                  child: const Text('모임 화면'),
                ),
              ),
            ),
          ),
          StatefulShellRoute.indexedStack(
            builder: (context, state, shell) => Scaffold(body: shell),
            branches: [
              StatefulShellBranch(
                routes: [
                  GoRoute(
                    path: AppRoute.calendar.path,
                    name: AppRoute.calendar.name,
                    builder: (context, state) => const Text('달력 화면'),
                    routes: [
                      GoRoute(
                        path: 'schedule/:scheduleId',
                        name: AppRoute.scheduleDetail.name,
                        builder: (context, state) =>
                            Text('일정 상세 ${state.pathParameters['scheduleId']}'),
                      ),
                    ],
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
          overrides: overrides(),
          child: MaterialApp.router(
            routerConfig: router,
            localizationsDelegates: const [
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [Locale('ko', 'KR')],
            locale: const Locale('ko', 'KR'),
          ),
        ),
      );
      await tester.tap(find.text('모임 화면'));
      await tester.pumpAndSettle();
      await tapVisible(tester, find.text('저장'));

      expect(schedules.created.single.title, '팀 모임');
      await tester.tap(viewAction());
      await tester.pumpAndSettle();
      expect(find.text('일정 상세 schedule-new-1'), findsOneWidget);
      expect(find.text('모임 화면'), findsNothing);

      router.pop();
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/');
      expect(find.text('달력 화면'), findsOneWidget);
    });
  });

  group('새 일정의 공유 설정', () {
    Finder row() => find.widgetWithText(ListTile, '공유 설정');

    /// 공유 설정 시트(폼 위에 올라온 시트)의 저장
    Finder sheetSave() => find.widgetWithText(FilledButton, '저장').last;

    Future<void> choose(WidgetTester tester, String level) async {
      await tapVisible(tester, row());
      await tapVisible(
        tester,
        find.widgetWithText(RadioListTile<VisibilityLevel>, level),
      );
    }

    /// 달력 일정 목록을 지켜본다(화면에 달력이 있는 것처럼)
    void watchList(WidgetTester tester) {
      ProviderScope.containerOf(
        tester.element(find.byType(ScheduleFormSheet)),
      ).listen(currentSchedulesProvider, (_, _) {});
    }

    testWidgets('처음에는 나만 보기이고, 그대로 만들면 공유 설정을 보내지 않는다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);

      expect(
        find.descendant(of: row(), matching: find.text('나만 보기')),
        findsOneWidget,
      );
      await tester.enterText(field('제목'), '회의');
      await tapVisible(tester, find.text('저장'));

      expect(schedules.created, hasLength(1));
      expect(visibility.calls, isEmpty);
      expect(find.text('일정이 생성되었습니다'), findsOneWidget);
    });

    testWidgets('친구 공개를 고르면 줄에 보이고, 알림 없이 시트만 닫히며 아직 보내지 않는다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await choose(tester, '친구 공개');
      await tapVisible(tester, sheetSave());

      expect(find.byType(RadioListTile<VisibilityLevel>), findsNothing);
      expect(find.text('새 일정'), findsOneWidget);
      expect(
        find.descendant(of: row(), matching: find.text('친구 공개')),
        findsOneWidget,
      );
      expect(find.text('공유 설정을 저장했습니다'), findsNothing);
      expect(visibility.calls, isEmpty);
      expect(schedules.created, isEmpty);
    });

    testWidgets('친구 공개를 고르고 만들면 일정을 만든 뒤 그 일정 id로 PUT을 보내고 목록을 다시 읽는다', (
      tester,
    ) async {
      int? createdAtPut;
      int? readsAtPut;
      visibility.onWrite = (_, _, _) {
        createdAtPut = schedules.created.length;
        readsAtPut = listReads;
      };
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      watchList(tester);
      await choose(tester, '친구 공개');
      await tapVisible(tester, sheetSave());
      await tester.enterText(field('제목'), '회의');
      await tapVisible(tester, find.text('저장'));

      expect(createdAtPut, 1);
      expect(visibility.calls, ['put:schedule/schedule-new-1']);
      expect(visibility.saved.single.toJson(), {'level': 'friends'});
      expect(listReads, greaterThan(readsAtPut!));
      expect(find.text('새 일정'), findsNothing);
      expect(find.text('일정이 생성되었습니다'), findsOneWidget);
    });

    testWidgets('선택한 친구를 고르고 만들면 고른 친구 id만 보낸다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await choose(tester, '선택한 친구');
      await tapVisible(tester, find.widgetWithText(CheckboxListTile, '철수'));
      await tapVisible(tester, sheetSave());
      await tester.enterText(field('제목'), '회의');
      await tapVisible(tester, find.text('저장'));

      expect(visibility.saved.single.toJson(), {
        'level': 'selected',
        'allowed_user_ids': ['friend-2'],
      });
    });

    testWidgets('이메일·도메인 허용을 고르고 만들면 넣은 이메일과 도메인을 보낸다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await choose(tester, '이메일·도메인 허용');
      await tester.enterText(
        find.descendant(
          of: find.byType(BottomSheet).last,
          matching: find.byType(TextField),
        ),
        'Kim@Example.com, @school.ac.kr',
      );
      await tapVisible(tester, sheetSave());
      await tester.enterText(field('제목'), '회의');
      await tapVisible(tester, find.text('저장'));

      expect(visibility.saved.single.toJson(), {
        'level': 'allowed_emails',
        'allowed_emails': ['kim@example.com'],
        'allowed_domains': ['school.ac.kr'],
      });
    });

    testWidgets('공유 설정을 다시 열면 앞서 고른 친구가 골라져 있다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await choose(tester, '선택한 친구');
      await tapVisible(tester, find.widgetWithText(CheckboxListTile, '영희'));
      await tapVisible(tester, sheetSave());
      await tapVisible(tester, row());

      expect(
        tester
            .widget<RadioGroup<VisibilityLevel>>(
              find.byType(RadioGroup<VisibilityLevel>),
            )
            .groupValue,
        VisibilityLevel.selected,
      );
      expect(
        tester
            .widget<CheckboxListTile>(
              find.widgetWithText(CheckboxListTile, '영희'),
            )
            .value,
        isTrue,
      );
      expect(
        tester
            .widget<CheckboxListTile>(
              find.widgetWithText(CheckboxListTile, '철수'),
            )
            .value,
        isFalse,
      );
    });

    testWidgets('친구 공개를 골랐다가 나만 보기로 되돌리고 만들면 공유 설정을 보내지 않는다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await choose(tester, '친구 공개');
      await tapVisible(tester, sheetSave());
      await choose(tester, '나만 보기');
      await tapVisible(tester, sheetSave());

      expect(
        find.descendant(of: row(), matching: find.text('나만 보기')),
        findsOneWidget,
      );
      await tester.enterText(field('제목'), '회의');
      await tapVisible(tester, find.text('저장'));

      expect(schedules.created, hasLength(1));
      expect(visibility.calls, isEmpty);
    });

    testWidgets('공유 설정을 보내지 못하면 일정은 두고 시트를 닫은 뒤 나만 보기로 만들었다고 알린다', (
      tester,
    ) async {
      visibility.writeError = Exception('서버 오류');
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      watchList(tester);
      await choose(tester, '친구 공개');
      await tapVisible(tester, sheetSave());
      await tester.enterText(field('제목'), '회의');
      final readsBefore = listReads;
      await tapVisible(tester, find.text('저장'));

      expect(schedules.created, hasLength(1));
      expect(schedules.schedules.map((s) => s.id), ['schedule-new-1']);
      expect(schedules.deleted, isEmpty);
      expect(visibility.calls, ['put:schedule/schedule-new-1']);
      expect(find.text('새 일정'), findsNothing);
      expect(find.text('공유 설정을 저장하지 못했습니다. 나만 보기로 만들었습니다'), findsOneWidget);
      expect(find.text('일정이 생성되었습니다'), findsNothing);
      expect(listReads, greaterThan(readsBefore));
    });

    testWidgets('일정을 만들지 못하면 공유 설정을 보내지 않는다', (tester) async {
      schedules.writeError = Exception('서버 오류');
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await choose(tester, '친구 공개');
      await tapVisible(tester, sheetSave());
      await tester.enterText(field('제목'), '회의');
      await tapVisible(tester, find.text('저장'));

      expect(visibility.calls, isEmpty);
      expect(find.text('새 일정'), findsOneWidget);
      expect(find.textContaining('일정 생성에 실패했습니다'), findsOneWidget);
    });

    testWidgets('저장을 연달아 누르거나 공유 설정을 보내는 중에 다시 눌러도 일정은 하나만 만든다', (
      tester,
    ) async {
      final gate = Completer<void>();
      visibility.gate = gate.future;
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await choose(tester, '친구 공개');
      await tapVisible(tester, sheetSave());
      await tester.enterText(field('제목'), '회의');
      final submit = find.widgetWithText(FilledButton, '저장');
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();

      await tester.tap(submit);
      await tester.tap(submit);
      await tester.pump();
      await tester.pump();
      expect(visibility.calls, hasLength(1));
      await tester.tap(find.byType(FilledButton), warnIfMissed: false);
      await tester.pump();

      gate.complete();
      await tester.pumpAndSettle();

      expect(schedules.created, hasLength(1));
      expect(visibility.calls, hasLength(1));
      expect(find.text('일정이 생성되었습니다'), findsOneWidget);
    });

    testWidgets('친구 공개를 고르고 저장하지 않은 채 공유 설정을 닫으면 나만 보기 그대로다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await choose(tester, '친구 공개');
      tester.state<NavigatorState>(find.byType(Navigator).last).pop();
      await tester.pumpAndSettle();

      expect(find.text('새 일정'), findsOneWidget);
      expect(
        find.descendant(of: row(), matching: find.text('나만 보기')),
        findsOneWidget,
      );
      await tester.enterText(field('제목'), '회의');
      await tapVisible(tester, find.text('저장'));

      expect(schedules.created, hasLength(1));
      expect(visibility.calls, isEmpty);
    });

    testWidgets('공유 설정을 보내는 중에 폼이 닫혀도 보내기를 마치고 오류 없이 끝난다', (tester) async {
      final gate = Completer<void>();
      visibility.gate = gate.future;
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await choose(tester, '친구 공개');
      await tapVisible(tester, sheetSave());
      await tester.enterText(field('제목'), '회의');
      final submit = find.widgetWithText(FilledButton, '저장');
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await tester.pump();
      await tester.pump();
      expect(visibility.calls, hasLength(1));

      tester.state<NavigatorState>(find.byType(Navigator).last).pop();
      await tester.pump();
      gate.complete();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(schedules.created, hasLength(1));
      expect(find.text('새 일정'), findsNothing);
    });
  });

  group('일정 수정', () {
    ScheduleRead existing({String? description = '안건'}) => makeSchedule(
      id: 'schedule-1',
      title: '회의',
      description: description,
      startTime: start.toUtc(),
      endTime: end.toUtc(),
    );

    testWidgets('기존 값을 채우고, 제목만 고치면 제목만 보낸 뒤 닫는다', (tester) async {
      await openEdit(tester, existing());

      expect(find.text('일정 수정'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, '회의'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, '안건'), findsOneWidget);
      expect(find.textContaining('09:00'), findsOneWidget);

      await tester.enterText(field('제목'), '회의 2');
      await tapVisible(tester, find.text('수정'));

      final (id, body, options) = schedules.updated.single;
      expect(id, 'schedule-1');
      expect(body, const ScheduleUpdate(title: '회의 2'));
      expect(explicitNullFields(options), isEmpty);
      expect(find.text('일정 수정'), findsNothing);
      expect(find.text('일정이 수정되었습니다'), findsOneWidget);
      expect(find.byType(SnackBarAction), findsNothing);
    });

    testWidgets('설명을 비우면 description을 null로 보내라고 표시한다', (tester) async {
      await openEdit(tester, existing());
      await tester.enterText(field('설명 (선택사항)'), '');
      await tapVisible(tester, find.text('수정'));

      final (_, body, options) = schedules.updated.single;
      expect(body.description, isNull);
      expect(explicitNullFields(options), ['description']);
    });

    testWidgets('다음 날 00:00에 끝나는 하루짜리 일정은 종일로 연다', (tester) async {
      final day = DateTime(now.year, now.month, 10);
      await openEdit(
        tester,
        makeSchedule(
          id: 'schedule-2',
          title: '휴가',
          startTime: day.toUtc(),
          endTime: day.add(const Duration(days: 1)).toUtc(),
        ),
      );

      expect(
        tester
            .widget<SwitchListTile>(find.widgetWithText(SwitchListTile, '종일'))
            .value,
        isTrue,
      );
    });

    testWidgets('폼에서 종일로 만든 일정(00:00~23:59)은 종일로 연다', (tester) async {
      final day = DateTime(now.year, now.month, 10);
      await openEdit(
        tester,
        makeSchedule(
          id: 'schedule-3',
          title: '휴가',
          startTime: day.toUtc(),
          endTime: DateTime(now.year, now.month, 10, 23, 59).toUtc(),
        ),
      );

      expect(
        tester
            .widget<SwitchListTile>(find.widgetWithText(SwitchListTile, '종일'))
            .value,
        isTrue,
      );
    });

    testWidgets('수정 시트에는 공유 설정 줄이 없다', (tester) async {
      await openEdit(tester, existing());

      expect(find.text('일정 수정'), findsOneWidget);
      expect(find.text('공유 설정'), findsNothing);
    });

    testWidgets('아무것도 고치지 않고 수정을 누르면 보내지 않고 닫는다', (tester) async {
      await openEdit(tester, existing());
      await tapVisible(tester, find.text('수정'));

      expect(schedules.updated, isEmpty);
      expect(find.text('일정 수정'), findsNothing);
    });

    testWidgets('다음 날 00:00에 끝나는 종일 일정을 그대로 수정하면 보내지 않는다', (tester) async {
      final day = DateTime(now.year, now.month, 10);
      await openEdit(
        tester,
        makeSchedule(
          id: 'schedule-2',
          title: '휴가',
          startTime: day.toUtc(),
          endTime: day.add(const Duration(days: 1)).toUtc(),
        ),
      );
      await tapVisible(tester, find.text('수정'));

      expect(schedules.updated, isEmpty);
    });

    testWidgets('시작을 옮기면 시작과 끝을 함께 보낸다', (tester) async {
      await openEdit(tester, existing());
      await tapVisible(tester, find.textContaining('09:00'));
      await tapVisible(tester, find.text('20'));
      await tapVisible(tester, find.text('확인'));
      await tapVisible(tester, find.text('확인'));
      await tapVisible(tester, find.text('수정'));

      final (_, body, _) = schedules.updated.single;
      expect(body.startTime, DateTime(now.year, now.month, 20, 9).toUtc());
      expect(body.endTime, DateTime(now.year, now.month, 20, 10).toUtc());
      expect(body.title, isNull);
      expect(body.description, isNull);
    });

    testWidgets('수정에 실패하면 시트를 두고 오류를 알린다', (tester) async {
      schedules.writeError = Exception('서버 오류');
      await openEdit(tester, existing());
      await tester.enterText(field('제목'), '회의 2');
      await tapVisible(tester, find.text('수정'));

      expect(find.text('일정 수정'), findsOneWidget);
      expect(find.textContaining('일정 수정에 실패했습니다'), findsOneWidget);
    });
  });

  group('반복', () {
    const dayNames = ['월', '화', '수', '목', '금', '토', '일'];
    String weekly(DateTime day) => '매주 ${dayNames[day.weekday - 1]}요일';
    Finder picker(String label) => find.widgetWithText(AppPickerField, label);

    Future<void> choose(WidgetTester tester, String row, String option) async {
      await tapVisible(tester, picker(row));
      await tapVisible(tester, find.text(option).last);
    }

    Future<void> moveStartTo(WidgetTester tester, int day) async {
      await tapVisible(tester, picker('시작'));
      await tapVisible(tester, find.text('$day'));
      await tapVisible(tester, find.text('확인'));
      await tapVisible(tester, find.text('확인'));
    }

    Future<void> save(WidgetTester tester, String label) async {
      await tester.enterText(field('제목'), '회의');
      await tapVisible(tester, find.widgetWithText(FilledButton, label));
    }

    testWidgets('처음에는 반복 안 함이고 종료 칸이 없으며, 그대로 만들면 반복을 보내지 않는다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);

      expect(
        find.descendant(of: picker('반복'), matching: find.text('반복 안 함')),
        findsOneWidget,
      );
      expect(picker('반복 종료'), findsNothing);
      await save(tester, '저장');

      final json = schedules.created.single.toJson();
      expect(json.containsKey('recurrence_rule'), isFalse);
      expect(json.containsKey('recurrence_end'), isFalse);
    });

    testWidgets('매주를 고르면 시작 요일로 보이고, 계속 반복하는 규칙을 보낸다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await choose(tester, '반복', weekly(start));

      expect(
        find.descendant(of: picker('반복'), matching: find.text(weekly(start))),
        findsOneWidget,
      );
      expect(
        find.descendant(of: picker('반복 종료'), matching: find.text('계속 반복')),
        findsOneWidget,
      );
      await save(tester, '저장');

      expect(schedules.created.single.recurrenceRule, 'FREQ=WEEKLY');
      expect(schedules.created.single.recurrenceEnd, isNull);
    });

    testWidgets('매주를 고른 뒤 시작을 다른 요일로 옮기면 반복 칸이 새 요일을 보인다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await choose(tester, '반복', weekly(start));
      await moveStartTo(tester, 20);

      final moved = DateTime(now.year, now.month, 20);
      expect(
        find.descendant(of: picker('반복'), matching: find.text(weekly(moved))),
        findsOneWidget,
      );
    });

    testWidgets('종료에서 횟수를 하나 늘려 확인하면 COUNT만 넣고 종료일은 보내지 않는다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await choose(tester, '반복', '매일');
      await choose(tester, '반복 종료', '횟수 지정');
      await tapVisible(tester, find.byTooltip('횟수 늘리기'));
      await tapVisible(tester, find.widgetWithText(FilledButton, '확인'));

      expect(
        find.descendant(of: picker('반복 종료'), matching: find.text('11회')),
        findsOneWidget,
      );
      await save(tester, '저장');

      expect(schedules.created.single.recurrenceRule, 'FREQ=DAILY;COUNT=11');
      expect(
        schedules.created.single.toJson().containsKey('recurrence_end'),
        isFalse,
      );
    });

    testWidgets('종료 날짜는 시작 날짜부터 고를 수 있고, 고른 날 마지막 순간까지로 보낸다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await choose(tester, '반복', '매일');
      await choose(tester, '반복 종료', '날짜 지정');

      final picker = tester.widget<DatePickerDialog>(
        find.byType(DatePickerDialog),
      );
      expect(picker.firstDate, DateTime(now.year, now.month, 10));
      await tapVisible(tester, find.text('확인'));

      final until = DateTime(now.year, now.month + 1, 10);
      expect(
        find.text('${until.year}년 ${until.month}월 ${until.day}일까지'),
        findsOneWidget,
      );
      await save(tester, '저장');
      expect(schedules.created.single.recurrenceRule, 'FREQ=DAILY');
      expect(
        schedules.created.single.recurrenceEnd,
        DateTime(until.year, until.month, until.day, 23, 59, 59).toUtc(),
      );
    });

    testWidgets('직접 설정에서 2주마다 월·수를 고르면 간격과 요일을 보낸다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await choose(tester, '반복', '직접 설정');
      await tapVisible(tester, find.byTooltip('간격 늘리기'));
      final startDay = dayNames[start.weekday - 1];
      for (final day in ['월', '수']) {
        if (day != startDay) {
          await tapVisible(tester, find.widgetWithText(FilterChip, day));
        }
      }
      if (!['월', '수'].contains(startDay)) {
        await tapVisible(tester, find.widgetWithText(FilterChip, startDay));
      }
      expect(find.text('2주마다 월·수'), findsOneWidget);
      await tapVisible(tester, find.widgetWithText(FilledButton, '확인'));

      expect(
        find.descendant(of: picker('반복'), matching: find.text('2주마다 월·수')),
        findsOneWidget,
      );
      await save(tester, '저장');
      expect(
        schedules.created.single.recurrenceRule,
        'FREQ=WEEKLY;INTERVAL=2;BYDAY=MO,WE',
      );
    });

    testWidgets('직접 설정에서 마지막 남은 요일은 빼지 않는다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await choose(tester, '반복', '직접 설정');
      final startDay = dayNames[start.weekday - 1];
      await tapVisible(tester, find.widgetWithText(FilterChip, startDay));

      expect(
        tester
            .widget<FilterChip>(find.widgetWithText(FilterChip, startDay))
            .selected,
        isTrue,
      );
    });

    testWidgets('직접 설정 시트를 닫으면 반복을 바꾸지 않는다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await choose(tester, '반복', '매일');
      await choose(tester, '반복', '직접 설정');
      await tapVisible(tester, find.widgetWithText(OutlinedButton, '취소').last);

      expect(
        find.descendant(of: picker('반복'), matching: find.text('매일')),
        findsOneWidget,
      );
    });

    group('일정 수정', () {
      ScheduleRead recurring({String? rule = 'FREQ=WEEKLY', DateTime? until}) =>
          makeSchedule(
            id: 'schedule-1',
            title: '회의',
            startTime: start.toUtc(),
            endTime: end.toUtc(),
            recurrenceRule: rule,
          ).copyWith(recurrenceEnd: until);

      testWidgets('반복 일정을 열면 지금 반복과 종료를 보인다', (tester) async {
        await openEdit(
          tester,
          recurring(
            until: DateTime(now.year, now.month, 28, 23, 59, 59).toUtc(),
          ),
        );

        expect(
          find.descendant(of: picker('반복'), matching: find.text(weekly(start))),
          findsOneWidget,
        );
        expect(find.text('${now.year}년 ${now.month}월 28일까지'), findsOneWidget);
      });

      testWidgets('반복 안 함으로 바꾸면 두 칸을 null로 보낸다', (tester) async {
        await openEdit(tester, recurring());
        await choose(tester, '반복', '반복 안 함');
        await tapVisible(tester, find.text('수정'));

        final (_, body, options) = schedules.updated.single;
        expect(body.recurrenceRule, isNull);
        expect(explicitNullFields(options), [
          'recurrence_rule',
          'recurrence_end',
        ]);
      });

      testWidgets('시작을 종료 날짜 뒤로 옮기면 종료 날짜를 시작 날짜로 밀어 함께 보낸다', (tester) async {
        await openEdit(
          tester,
          recurring(
            until: DateTime(now.year, now.month, 12, 23, 59, 59).toUtc(),
          ),
        );
        await moveStartTo(tester, 20);

        expect(find.text('${now.year}년 ${now.month}월 20일까지'), findsOneWidget);
        await tapVisible(tester, find.text('수정'));

        final (_, body, _) = schedules.updated.single;
        expect(
          body.recurrenceEnd,
          DateTime(now.year, now.month, 20, 23, 59, 59).toUtc(),
        );
        expect(body.recurrenceRule, 'FREQ=WEEKLY');
      });

      testWidgets('폼으로 고를 수 없는 규칙은 풀어 쓰고, 제목만 고치면 반복을 보내지 않는다', (tester) async {
        await openEdit(tester, recurring(rule: 'FREQ=MONTHLY;BYDAY=2TU'));

        expect(find.text('매월 둘째 화요일'), findsOneWidget);
        expect(picker('반복 종료'), findsNothing);
        await tester.enterText(field('제목'), '회의 2');
        await tapVisible(tester, find.text('수정'));

        final (_, body, options) = schedules.updated.single;
        expect(body, const ScheduleUpdate(title: '회의 2'));
        expect(explicitNullFields(options), isEmpty);
      });
    });
  });

  group('할 일과 연결된 일정', () {
    Finder picker(String label) => find.widgetWithText(AppPickerField, label);
    const question = '반복 일정은 할 일 마감일과 연결할 수 없어요. 할 일의 마감일을 어떻게 할까요?';

    ScheduleRead linked() => makeSchedule(
      id: 'schedule-1',
      title: '보고서 마감',
      startTime: start.toUtc(),
      endTime: end.toUtc(),
      sourceTodoId: 'todo-1',
    );

    Future<void> makeDaily(WidgetTester tester) async {
      await tapVisible(tester, picker('반복'));
      await tapVisible(tester, find.text('매일').last);
      await tapVisible(tester, find.text('수정'));
    }

    testWidgets('반복으로 바꿔 수정을 누르면 할 일 마감일 처리를 묻고, 고른 처리를 함께 보낸다', (
      tester,
    ) async {
      await openEdit(tester, linked());
      await makeDaily(tester);

      expect(find.text(question), findsOneWidget);
      expect(schedules.updated, isEmpty);
      await tapVisible(tester, find.text('마감일 유지'));

      final (_, body, _) = schedules.updated.single;
      expect(body.recurrenceRule, 'FREQ=DAILY');
      expect(body.sourceTodoPolicy, SourceTodoPolicy.keepDeadline);
      expect(find.text('일정 수정'), findsNothing);
    });

    testWidgets('마감일 처리 질문을 닫으면 보내지 않고 입력 시트로 돌아간다', (tester) async {
      await openEdit(tester, linked());
      await makeDaily(tester);
      await tapVisible(tester, find.widgetWithText(TextButton, '취소'));

      expect(schedules.updated, isEmpty);
      expect(find.text('일정 수정'), findsOneWidget);
      expect(
        find.descendant(of: picker('반복'), matching: find.text('매일')),
        findsOneWidget,
      );
    });

    testWidgets('반복을 건드리지 않고 시간만 옮기면 묻지 않고 마감일 처리도 보내지 않는다', (tester) async {
      await openEdit(tester, linked());
      await tapVisible(tester, picker('시작'));
      await tapVisible(tester, find.text('20'));
      await tapVisible(tester, find.text('확인'));
      await tapVisible(tester, find.text('확인'));
      await tapVisible(tester, find.text('수정'));

      expect(find.text(question), findsNothing);
      final (_, body, _) = schedules.updated.single;
      expect(body.sourceTodoPolicy, isNull);
      expect(body.toJson().containsKey('source_todo_policy'), isFalse);
    });

    testWidgets('이미 반복인 일정의 반복을 바꿀 때는 묻지 않는다', (tester) async {
      await openEdit(tester, linked().copyWith(recurrenceRule: 'FREQ=WEEKLY'));
      await makeDaily(tester);

      expect(find.text(question), findsNothing);
      expect(schedules.updated.single.$2.sourceTodoPolicy, isNull);
    });
  });

  group('태그', () {
    Finder chip(String name) => find.widgetWithText(FilterChip, name);

    testWidgets('태그 칩을 누르면 고른 태그를 보낸다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await tapVisible(tester, chip('보고'));
      await tester.enterText(field('제목'), '주간 보고');
      await tapVisible(tester, find.widgetWithText(FilledButton, '저장'));

      expect(schedules.created.single.tagIds, ['tag-report']);
    });

    testWidgets('붙은 태그를 모두 빼고 고치면 빈 목록을 보낸다', (tester) async {
      await openEdit(
        tester,
        makeSchedule(
          id: 'schedule-1',
          title: '주간 보고',
          startTime: start.toUtc(),
          endTime: end.toUtc(),
          tags: [makeTag(id: 'tag-report', name: '보고', groupId: 'group-work')],
        ),
      );

      expect(tester.widget<FilterChip>(chip('보고')).selected, isTrue);
      await tapVisible(tester, chip('보고'));
      await tapVisible(tester, find.text('수정'));

      final (_, body, _) = schedules.updated.single;
      expect(body.tagIds, isEmpty);
      expect(body.toJson()['tag_ids'], <String>[]);
    });

    testWidgets('할 일과 연결된 일정에는 태그 칸이 없고 태그를 보내지 않는다', (tester) async {
      await openEdit(
        tester,
        makeSchedule(
          id: 'schedule-1',
          title: '보고서 마감',
          startTime: start.toUtc(),
          endTime: end.toUtc(),
          sourceTodoId: 'todo-1',
          tags: [makeTag(id: 'tag-report', name: '보고', groupId: 'group-work')],
        ),
      );

      expect(find.text('태그'), findsNothing);
      expect(chip('보고'), findsNothing);
      await tester.enterText(field('제목'), '보고서 마감 2');
      await tapVisible(tester, find.text('수정'));
      expect(
        schedules.updated.single.$2.toJson().containsKey('tag_ids'),
        isFalse,
      );
    });
  });

  group('상태', () {
    Finder chip(String label) => find.widgetWithText(ChoiceChip, label);

    testWidgets('새 일정에는 상태 칸이 없다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);

      expect(find.byType(ChoiceChip), findsNothing);
    });

    testWidgets('고칠 때 지금 상태가 골라져 있고, 확정을 누르면 상태만 보낸다', (tester) async {
      await openEdit(
        tester,
        makeSchedule(
          id: 'schedule-1',
          title: '회의',
          startTime: start.toUtc(),
          endTime: end.toUtc(),
        ),
      );

      expect(tester.widget<ChoiceChip>(chip('예정')).selected, isTrue);
      await tapVisible(tester, chip('확정'));
      await tapVisible(tester, find.text('수정'));

      final (_, body, _) = schedules.updated.single;
      expect(body, const ScheduleUpdate(state: ScheduleState.confirmed));
    });

    testWidgets('상태를 바꿨다가 처음 상태로 되돌리면 상태를 보내지 않는다', (tester) async {
      await openEdit(
        tester,
        makeSchedule(
          id: 'schedule-1',
          title: '회의',
          startTime: start.toUtc(),
          endTime: end.toUtc(),
          state: ScheduleState.confirmed,
        ),
      );
      await tapVisible(tester, chip('취소'));
      await tapVisible(tester, chip('확정'));
      await tapVisible(tester, find.text('수정'));

      expect(schedules.updated, isEmpty);
    });
  });

  group('할 일도 만들기', () {
    Finder toggle() => find.widgetWithText(SwitchListTile, '할 일도 만들기');
    Finder picker(String label) => find.widgetWithText(AppPickerField, label);
    const blockedNote = '반복 일정에는 할 일을 함께 만들 수 없어요';

    Future<void> save(WidgetTester tester) async {
      await tester.enterText(field('제목'), '보고서 쓰기');
      await tapVisible(tester, find.widgetWithText(FilledButton, '저장'));
    }

    testWidgets('처음에는 꺼져 있고 목록 칸이 없으며, 그대로 만들면 할 일 옵션을 보내지 않는다', (
      tester,
    ) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);

      expect(tester.widget<SwitchListTile>(toggle()).value, isFalse);
      expect(picker('할 일 목록'), findsNothing);
      await save(tester);

      expect(schedules.created.single.createTodoOptions, isNull);
    });

    testWidgets('켜고 목록을 고르지 않으면 기본 목록으로 만들라고 보낸다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await tapVisible(tester, toggle());

      expect(
        find.descendant(of: picker('할 일 목록'), matching: find.text('기본')),
        findsOneWidget,
      );
      await save(tester);

      expect(
        schedules.created.single.createTodoOptions,
        const CreateTodoOptions(),
      );
    });

    testWidgets('켜고 목록을 고르면 그 목록을 보낸다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await tapVisible(tester, toggle());
      await tapVisible(tester, picker('할 일 목록'));
      await tapVisible(tester, find.text('공부'));
      await save(tester);

      expect(
        schedules.created.single.createTodoOptions,
        const CreateTodoOptions(todoGroupId: 'group-study'),
      );
    });

    testWidgets('켠 뒤 반복을 고르면 꺼지고 누를 수 없으며 까닭을 보이고, 할 일 옵션 없이 반복만 보낸다', (
      tester,
    ) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await tapVisible(tester, toggle());
      await tapVisible(tester, picker('반복'));
      await tapVisible(tester, find.text('매일').last);

      final tile = tester.widget<SwitchListTile>(toggle());
      expect(tile.value, isFalse);
      expect(tile.onChanged, isNull);
      expect(find.text(blockedNote), findsOneWidget);
      expect(picker('할 일 목록'), findsNothing);
      await save(tester);

      expect(schedules.created.single.recurrenceRule, 'FREQ=DAILY');
      expect(schedules.created.single.createTodoOptions, isNull);
    });

    testWidgets('반복을 반복 안 함으로 되돌리면 다시 켤 수 있고, 저절로 켜지지는 않는다', (tester) async {
      await openCreate(tester, initialStartTime: start, initialEndTime: end);
      await tapVisible(tester, toggle());
      await tapVisible(tester, picker('반복'));
      await tapVisible(tester, find.text('매일').last);
      await tapVisible(tester, picker('반복'));
      await tapVisible(tester, find.text('반복 안 함').last);

      final tile = tester.widget<SwitchListTile>(toggle());
      expect(tile.value, isFalse);
      expect(tile.onChanged, isNotNull);
      expect(find.text(blockedNote), findsNothing);
    });

    testWidgets('수정 시트에는 할 일도 만들기가 없다', (tester) async {
      await openEdit(
        tester,
        makeSchedule(
          id: 'schedule-1',
          startTime: start.toUtc(),
          endTime: end.toUtc(),
        ),
      );

      expect(toggle(), findsNothing);
    });
  });

  group('반복 일정의 한 날짜 고치기', () {
    const note = '모든 반복 일정에 적용';
    Finder picker(String label) => find.widgetWithText(AppPickerField, label);
    Finder chip(String label) => find.widgetWithText(ChoiceChip, label);
    const dayNames = ['월', '화', '수', '목', '금', '토', '일'];

    // 원본은 이번 달 10일에 시작해 매주 반복하고, 고치는 날짜는 그 다음 주(17일)다
    final instance = DateTime(now.year, now.month, 17, 9);
    ScheduleRead series() => makeSchedule(
      id: 'series-1',
      title: '주간 회의',
      startTime: start.toUtc(),
      endTime: end.toUtc(),
      recurrenceRule: 'FREQ=WEEKLY',
      tags: [makeTag(id: 'tag-team', name: '팀', groupId: 'group-work')],
    );
    ScheduleRead occurrence() => makeSchedule(
      id: 'occurrence-x',
      title: '주간 회의',
      startTime: instance.toUtc(),
      endTime: instance.add(const Duration(hours: 1)).toUtc(),
      tags: [makeTag(id: 'tag-team', name: '팀', groupId: 'group-work')],
    ).copyWith(parentId: 'series-1', instanceStart: instance.toUtc());

    Future<void> openOccurrence(WidgetTester tester) async {
      schedules.schedules.add(series());
      await openEdit(tester, occurrence());
    }

    String occurrenceCall(String method) =>
        '$method:series-1@${instance.toUtc().toIso8601String()}';

    testWidgets('원본의 반복·상태를 보이고, 두 칸 아래에 모든 반복 일정에 적용된다고 보인다', (tester) async {
      await openOccurrence(tester);

      expect(schedules.calls, contains('get:series-1'));
      expect(
        find.descendant(
          of: picker('반복'),
          matching: find.text('매주 ${dayNames[start.weekday - 1]}요일'),
        ),
        findsOneWidget,
      );
      expect(tester.widget<ChoiceChip>(chip('예정')).selected, isTrue);
      expect(find.text(note), findsNWidgets(2));
      expect(find.textContaining('17일'), findsNWidgets(2));
    });

    testWidgets('제목만 고치면 그 날짜에만 보낸다', (tester) async {
      await openOccurrence(tester);
      await tester.enterText(field('제목'), '이번 주는 짧게');
      await tapVisible(tester, find.text('수정'));

      expect(schedules.calls.where((c) => c.startsWith('patch')), [
        occurrenceCall('patch'),
      ]);
      expect(
        schedules.updated.single.$2,
        const ScheduleUpdate(title: '이번 주는 짧게'),
      );
      expect(find.text('일정 수정'), findsNothing);
    });

    testWidgets('상태만 바꾸면 원본에만 보낸다', (tester) async {
      await openOccurrence(tester);
      await tapVisible(tester, chip('취소'));
      await tapVisible(tester, find.text('수정'));

      expect(schedules.calls.where((c) => c.startsWith('patch')), [
        'patch:series-1',
      ]);
      expect(
        schedules.updated.single.$2,
        const ScheduleUpdate(state: ScheduleState.cancelled),
      );
    });

    testWidgets('제목과 반복을 함께 고치면 그 날짜 먼저, 원본은 다음에 보낸다', (tester) async {
      await openOccurrence(tester);
      await tapVisible(tester, picker('반복'));
      await tapVisible(tester, find.text('반복 안 함').last);
      await tester.enterText(field('제목'), '이번 주는 짧게');
      await tapVisible(tester, find.text('수정'));

      expect(schedules.calls.where((c) => c.startsWith('patch')), [
        occurrenceCall('patch'),
        'patch:series-1',
      ]);
      final (_, seriesBody, options) = schedules.updated.last;
      expect(seriesBody.title, isNull);
      expect(explicitNullFields(options), [
        'recurrence_rule',
        'recurrence_end',
      ]);
    });

    testWidgets('그 날짜의 시간을 옮겨도 반복 칸은 원본 요일 그대로이고 원본에 보내지 않는다', (tester) async {
      await openOccurrence(tester);
      await tapVisible(tester, picker('시작'));
      await tapVisible(tester, find.text('18'));
      await tapVisible(tester, find.text('확인'));
      await tapVisible(tester, find.text('확인'));

      expect(
        find.descendant(
          of: picker('반복'),
          matching: find.text('매주 ${dayNames[start.weekday - 1]}요일'),
        ),
        findsOneWidget,
      );
      await tapVisible(tester, find.text('수정'));
      expect(schedules.calls.where((c) => c.startsWith('patch')), [
        occurrenceCall('patch'),
      ]);
    });

    testWidgets('원본에 보내지 못하면 반복·상태를 저장하지 못했다고 알리고 시트를 둔다', (tester) async {
      await openOccurrence(tester);
      schedules.failingCalls.add('patch:series-1');
      await tapVisible(tester, chip('확정'));
      await tester.enterText(field('제목'), '이번 주는 짧게');
      await tapVisible(tester, find.text('수정'));

      expect(find.text('상태를 저장하지 못했습니다. 이 날짜의 변경은 저장했습니다'), findsOneWidget);
      expect(find.text('일정 수정'), findsOneWidget);
      expect(schedules.updated.single.$2.title, '이번 주는 짧게');
    });

    testWidgets('그 날짜에 보내지 못해도 원본에는 보내고, 저장하지 못한 쪽을 알린다', (tester) async {
      await openOccurrence(tester);
      schedules.failingCalls.add(occurrenceCall('patch'));
      await tapVisible(tester, chip('확정'));
      await tester.enterText(field('제목'), '이번 주는 짧게');
      await tapVisible(tester, find.text('수정'));

      expect(find.text('이 날짜의 변경을 저장하지 못했습니다. 상태는 저장했습니다'), findsOneWidget);
      expect(schedules.updated.single.$1, 'series-1');
    });

    testWidgets('원본을 불러오지 못하면 반복·상태를 누를 수 없고, 그 날짜의 칸만 보낸다', (tester) async {
      await openEdit(tester, occurrence());

      expect(find.text('반복을 불러오지 못했습니다'), findsOneWidget);
      expect(tester.widget<ChoiceChip>(chip('예정')).onSelected, isNull);
      await tester.enterText(field('제목'), '이번 주는 짧게');
      await tapVisible(tester, find.text('수정'));

      expect(schedules.calls.where((c) => c.startsWith('patch')), [
        occurrenceCall('patch'),
      ]);
    });

    testWidgets('원본 반복 일정을 바로 열어 고치면 원본 한 곳에만 보내고 안내를 보이지 않는다', (tester) async {
      await openEdit(tester, series());

      expect(find.text(note), findsNothing);
      await tapVisible(tester, chip('확정'));
      await tester.enterText(field('제목'), '주간 회의 2');
      await tapVisible(tester, find.text('수정'));

      expect(schedules.calls.where((c) => c.startsWith('patch')), [
        'patch:series-1',
      ]);
      expect(
        schedules.updated.single.$2,
        const ScheduleUpdate(title: '주간 회의 2', state: ScheduleState.confirmed),
      );
    });
  });
}
