import 'package:dio/dio.dart';
import 'package:momeet/features/calendar/domain/schedule_address.dart';
import 'package:momeet/core/providers/retry_policy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:momeet/features/calendar/presentation/pages/schedule_detail_page.dart';
import 'package:momeet/features/calendar/presentation/providers/schedule_detail_providers.dart';
import 'package:momeet/features/calendar/presentation/providers/schedule_mutations.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:momeet/shared/providers/api_providers.dart';

import '../../../../helpers/linked_timer_policy_backend.dart';
import '../../../../helpers/pump_app.dart';
import '../../../../helpers/schedule_fixtures.dart';
import '../../../../helpers/timer_fixtures.dart';
import 'package:momeet/shared/domain/terms.dart';

/// '할 일로 변환' 버튼
final _convertLabel = '${Terms.todo.withJosa('으로', '로')} 변환';

/// '연결된 할 일 보기' 버튼
final _linkedTodoLabel = '연결된 ${Terms.todo} 보기';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ko');
  });

  const testScheduleId = 'schedule-1';

  late ScheduleRead testSchedule;
  late List<TimerRead> testTimers;

  setUp(() {
    testSchedule = makeSchedule(
      id: testScheduleId,
      title: '팀 회의',
      description: '주간 팀 미팅입니다',
      state: ScheduleState.confirmed,
      tags: [makeTag(name: '업무', color: '#4CAF50')],
    );
    testTimers = [
      makeTimer(
        id: 'timer-1',
        status: TimerStatus.completed,
        elapsedTime: 1800,
      ),
    ];
  });

  Widget buildPage({
    ScheduleRead? schedule,
    List<TimerRead>? timers,
    Object? scheduleError,
  }) {
    return pumpApp(
      ScheduleDetailPage(address: ScheduleAddress(testScheduleId)),
      overrides: [
        scheduleDetailProvider(ScheduleAddress(testScheduleId)).overrideWith(
          (ref) => scheduleError != null
              ? Future<ScheduleRead>.error(scheduleError)
              : Future.value(schedule ?? testSchedule),
        ),
        scheduleTimersProvider(
          testScheduleId,
        ).overrideWith((ref) => Future.value(timers ?? testTimers)),
        scheduleMutationsProvider.overrideWith(ScheduleMutations.new),
      ],
    );
  }

  // ============================================================
  // 기본 렌더링
  // ============================================================
  group('기본 렌더링', () {
    testWidgets('AppBar에 "일정 상세" 제목이 표시된다', (tester) async {
      await tester.pumpWidget(buildPage());
      await tester.pumpAndSettle();

      expect(find.text('일정 상세'), findsOneWidget);
    });

    testWidgets('일정 제목이 표시된다', (tester) async {
      await tester.pumpWidget(buildPage());
      await tester.pumpAndSettle();

      expect(find.text('팀 회의'), findsOneWidget);
    });

    testWidgets('일정 설명이 표시된다', (tester) async {
      await tester.pumpWidget(buildPage());
      await tester.pumpAndSettle();

      expect(find.text('주간 팀 미팅입니다'), findsOneWidget);
    });

    testWidgets('일정 상태가 표시된다', (tester) async {
      await tester.pumpWidget(buildPage());
      await tester.pumpAndSettle();

      expect(find.text('확정'), findsOneWidget); // 상태 배지
    });

    testWidgets('태그가 표시된다', (tester) async {
      await tester.pumpWidget(buildPage());
      await tester.pumpAndSettle();

      expect(find.text('업무'), findsOneWidget);
    });

    testWidgets('수정/삭제 버튼이 표시된다', (tester) async {
      await tester.pumpWidget(buildPage());
      await tester.pumpAndSettle();

      expect(find.text('수정'), findsOneWidget);
      expect(find.text('삭제'), findsOneWidget);
    });
  });

  // ============================================================
  // 타이머 섹션
  // ============================================================
  group('타이머 섹션', () {
    testWidgets('타이머가 있으면 타이머 섹션이 표시된다', (tester) async {
      await tester.pumpWidget(buildPage());
      await tester.pumpAndSettle();

      expect(find.text('타이머'), findsOneWidget); // 섹션 헤더만
      expect(find.text('1'), findsAtLeastNWidgets(1)); // 타이머 개수 배지
    });

    testWidgets('타이머가 없으면 타이머 섹션이 숨겨진다', (tester) async {
      await tester.pumpWidget(buildPage(timers: []));
      await tester.pumpAndSettle();

      expect(find.text('타이머'), findsNothing);
    });

    testWidgets('제목 없는 타이머는 "제목 없음"으로 표시된다', (tester) async {
      await tester.pumpWidget(buildPage());
      await tester.pumpAndSettle();

      expect(find.text('제목 없음'), findsOneWidget);
    });

    testWidgets('완료된 타이머의 상태 텍스트가 표시된다', (tester) async {
      await tester.pumpWidget(buildPage());
      await tester.pumpAndSettle();

      expect(find.text('완료'), findsOneWidget);
    });
  });

  // ============================================================
  // TODO 변환
  // ============================================================
  group('할 일로 변환', () {
    testWidgets('연결된 할 일이 없으면 변환 버튼이 표시된다', (tester) async {
      await tester.pumpWidget(buildPage());
      await tester.pumpAndSettle();

      expect(find.text(_convertLabel), findsOneWidget);
    });

    testWidgets('연결된 할 일이 있으면 "연결된 할 일 보기" 버튼이 표시된다', (tester) async {
      final linkedSchedule = makeSchedule(
        id: testScheduleId,
        title: '연결된 일정',
        sourceTodoId: 'todo-123',
      );

      await tester.pumpWidget(buildPage(schedule: linkedSchedule));
      await tester.pumpAndSettle();

      expect(find.text(_linkedTodoLabel), findsOneWidget);
      expect(find.text(_convertLabel), findsNothing);
    });

    testWidgets('반복 일정이면 변환 버튼이 표시되지 않는다', (tester) async {
      await tester.pumpWidget(
        buildPage(
          schedule: makeSchedule(
            id: testScheduleId,
            title: '주간 회의',
            recurrenceRule: 'FREQ=WEEKLY',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('주간 회의'), findsOneWidget);
      expect(find.text(_convertLabel), findsNothing);
    });

    testWidgets('반복 일정의 회차면 변환 버튼이 표시되지 않는다', (tester) async {
      final instanceStart = DateTime.utc(2026, 4, 14, 10);
      await tester.pumpWidget(
        buildPage(
          schedule: makeSchedule(
            id: 'occurrence-1',
            title: '주간 회의',
          ).copyWith(parentId: testScheduleId, instanceStart: instanceStart),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('주간 회의'), findsOneWidget);
      expect(find.text(_convertLabel), findsNothing);
    });
  });

  // ============================================================
  // 에러 상태
  // ============================================================
  group('에러 상태', () {
    testWidgets('로딩 실패 시 에러 메시지와 재시도 버튼이 표시된다', (tester) async {
      await tester.pumpWidget(buildPage(scheduleError: Exception('네트워크 오류')));
      await tester.pumpAndSettle();

      expect(find.text('일정을 불러올 수 없습니다'), findsOneWidget);
      expect(find.text('다시 시도'), findsOneWidget);
    });
  });

  // ============================================================
  // 일정 상태별 표시
  // ============================================================
  group('일정 상태별 표시', () {
    testWidgets('예정 상태가 올바르게 표시된다', (tester) async {
      final planned = makeSchedule(
        id: testScheduleId,
        title: '계획된 일정',
        state: ScheduleState.planned,
      );
      await tester.pumpWidget(buildPage(schedule: planned));
      await tester.pumpAndSettle();

      expect(find.text('예정'), findsOneWidget); // 상태 배지
    });

    testWidgets('취소 상태가 올바르게 표시된다', (tester) async {
      final cancelled = makeSchedule(
        id: testScheduleId,
        title: '취소된 일정',
        state: ScheduleState.cancelled,
      );
      await tester.pumpWidget(buildPage(schedule: cancelled));
      await tester.pumpAndSettle();

      expect(find.text('취소'), findsOneWidget); // 상태 배지
    });
  });

  // ============================================================
  // 설명 없는 일정
  // ============================================================
  group('선택적 필드', () {
    testWidgets('설명이 없으면 설명 영역이 표시되지 않는다', (tester) async {
      final noDesc = makeSchedule(id: testScheduleId, title: '설명 없는 일정');
      await tester.pumpWidget(buildPage(schedule: noDesc));
      await tester.pumpAndSettle();

      expect(find.text('설명'), findsNothing);
    });

    testWidgets('태그가 없으면 태그 영역이 표시되지 않는다', (tester) async {
      final noTags = makeSchedule(
        id: testScheduleId,
        title: '태그 없는 일정',
        tags: [],
      );
      await tester.pumpWidget(buildPage(schedule: noTags));
      await tester.pumpAndSettle();

      expect(find.text('태그'), findsNothing);
    });

    testWidgets('요일 없는 매주 반복은 시작 요일을 붙여 보인다', (tester) async {
      final recurring = makeSchedule(
        id: testScheduleId,
        title: '주간 회의',
        recurrenceRule: 'FREQ=WEEKLY',
      );
      await tester.pumpWidget(buildPage(schedule: recurring));
      await tester.pumpAndSettle();

      // 시작(2026년 4월 7일)은 화요일이다
      expect(find.text('매주 화요일'), findsOneWidget);
      expect(find.text('반복'), findsOneWidget); // label
    });

    testWidgets('요일을 고른 반복은 그 요일들을 보인다', (tester) async {
      final recurring = makeSchedule(
        id: testScheduleId,
        title: '요일 반복',
        recurrenceRule: 'FREQ=WEEKLY;BYDAY=MO,WE,FR',
      );
      await tester.pumpWidget(buildPage(schedule: recurring));
      await tester.pumpAndSettle();

      expect(find.text('매주 월·수·금'), findsOneWidget);
    });
  });

  // ============================================================
  // 삭제
  // ============================================================
  group('삭제', () {
    testWidgets('서버가 연결 타이머 정책을 요구하면 고른 정책으로 다시 삭제하고 닫는다', (tester) async {
      final backend = LinkedTimerPolicyBackend();
      final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
        ..httpClientAdapter = backend;
      final router = GoRouter(
        initialLocation: '/detail',
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) => const Scaffold(body: Text('목록')),
            routes: [
              GoRoute(
                path: 'detail',
                builder: (context, state) => ScheduleDetailPage(
                  address: ScheduleAddress(testScheduleId),
                ),
              ),
            ],
          ),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          retry: appRetry,
          overrides: [
            scheduleDetailProvider(
              ScheduleAddress(testScheduleId),
            ).overrideWith((ref) => Future.value(testSchedule)),
            scheduleTimersProvider(
              testScheduleId,
            ).overrideWith((ref) => Future.value(testTimers)),
            schedulesApiProvider.overrideWithValue(SchedulesClient(dio)),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      // 상세 화면은 한 화면보다 길어 삭제 버튼까지 내린다
      await tester.ensureVisible(find.text('삭제'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('삭제'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('삭제'),
        ),
      );
      // 다이얼로그 뒤의 삭제 버튼 스피너가 계속 돌아 pumpAndSettle은 끝나지 않는다
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));

      expect(backend.requests, hasLength(1));
      expect(find.text('연결된 타이머 처리'), findsOneWidget);

      await tester.tap(find.text('타이머 삭제'));
      await tester.pumpAndSettle();

      expect(backend.requests, hasLength(2));
      expect(
        backend.requests.last.uri.queryParameters['linked_timer_policy'],
        'delete',
      );
      expect(find.text('목록'), findsOneWidget);
    });
  });
}
