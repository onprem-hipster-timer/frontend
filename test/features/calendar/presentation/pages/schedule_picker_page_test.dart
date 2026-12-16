import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/calendar/presentation/pages/schedule_picker_page.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:momeet/shared/providers/api_providers.dart';

import '../../../../helpers/fake_rest_clients.dart';
import '../../../../helpers/schedule_fixtures.dart';
import '../../../../helpers/sheet_host.dart';

void main() {
  late _RangeRecordingSchedulesClient schedules;
  late List<ScheduleRead?> results;

  setUpAll(() async {
    await initializeDateFormatting('ko');
  });

  setUp(() {
    results = [];
    schedules = _RangeRecordingSchedulesClient([
      makeSchedule(
        id: 'review',
        title: '분기 리뷰',
        startTime: DateTime(2026, 4, 9, 14),
        endTime: DateTime(2026, 4, 9, 15),
      ),
      makeSchedule(
        id: 'dentist',
        title: '치과 예약',
        startTime: DateTime(2026, 4, 8, 10),
        endTime: DateTime(2026, 4, 8, 11),
      ),
      makeSchedule(
        id: 'standup',
        title: '주간 회의',
        recurrenceRule: 'FREQ=WEEKLY;BYDAY=MO',
      ),
      makeSchedule(
        id: 'occurrence',
        title: '요가 수업',
      ).copyWith(parentId: 'yoga-series'),
      makeSchedule(id: 'deadline', title: '보고서 마감', sourceTodoId: 'todo-1'),
    ]);
  });

  Future<void> open(WidgetTester tester) => pumpSheetHost(
    tester,
    overrides: [schedulesApiProvider.overrideWithValue(schedules)],
    open: (context) async => results.add(await showSchedulePicker(context)),
  );

  Finder row(String title) => find.widgetWithText(ListTile, title);

  testWidgets('반복 일정과 할 일에 연결된 일정은 빼고 시작이 이른 일정부터 보인다', (tester) async {
    await open(tester);

    expect(find.text('일정 고르기'), findsOneWidget);
    expect(row('주간 회의'), findsNothing);
    expect(row('요가 수업'), findsNothing);
    expect(row('보고서 마감'), findsNothing);
    expect(
      tester.getTopLeft(row('치과 예약')).dy,
      lessThan(tester.getTopLeft(row('분기 리뷰')).dy),
    );
    expect(find.text('2026년 04월 08일 (수)\n10:00 ~ 11:00'), findsOneWidget);
  });

  testWidgets('오늘 0시부터 1년 뒤 같은 날 0시까지의 내 일정만 받는다', (tester) async {
    await open(tester);

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    expect(schedules.readScopes, [ResourceScope.mine]);
    expect(schedules.ranges.single, (
      today.toUtc(),
      DateTime(today.year + 1, today.month, today.day).toUtc(),
    ));
  });

  testWidgets('한 줄을 누르면 그 일정을 돌려주며 닫는다', (tester) async {
    await open(tester);
    await tapVisible(tester, row('분기 리뷰'));

    expect(find.text('일정 고르기'), findsNothing);
    expect(results.single?.id, 'review');
  });

  testWidgets('닫기를 누르면 아무 일정도 돌려주지 않는다', (tester) async {
    await open(tester);
    await tapVisible(tester, find.byType(CloseButton));

    expect(results.single, isNull);
  });

  testWidgets('제목으로 찾으면 제목에 그 글자가 든 일정만 남는다', (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextField), '치과');
    await tester.pumpAndSettle();

    expect(row('치과 예약'), findsOneWidget);
    expect(row('분기 리뷰'), findsNothing);
  });

  testWidgets('연결할 수 있는 일정이 없으면 없다고 알린다', (tester) async {
    schedules.schedules.removeWhere(
      (s) => s.id == 'review' || s.id == 'dentist',
    );
    await open(tester);

    expect(find.text('연결할 수 있는 일정이 없습니다'), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
  });

  testWidgets('일정을 불러오지 못하면 오류를 보이고, 다시 시도하면 목록을 보인다', (tester) async {
    schedules.readError = Exception('끊김');
    await open(tester);

    expect(find.text('일정을 불러오지 못했습니다'), findsOneWidget);
    schedules.readError = null;
    await tapVisible(tester, find.text('다시 시도'));
    expect(row('치과 예약'), findsOneWidget);
  });
}

/// 목록 조회마다 받은 기간을 남기는 일정 API
class _RangeRecordingSchedulesClient extends FakeSchedulesClient {
  _RangeRecordingSchedulesClient(super.schedules);

  final ranges = <(DateTime, DateTime)>[];

  @override
  Future<List<ScheduleRead>> readSchedulesV1SchedulesGet({
    required DateTime startDate,
    required DateTime endDate,
    List<String>? tagIds,
    List<String>? groupIds,
    String? timezone,
    ResourceScope? scope = ResourceScope.mine,
    RequestOptions? options,
  }) {
    ranges.add((startDate, endDate));
    return super.readSchedulesV1SchedulesGet(
      startDate: startDate,
      endDate: endDate,
      scope: scope,
    );
  }
}
