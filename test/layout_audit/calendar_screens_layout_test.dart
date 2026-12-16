@Tags(['layout_audit'])
library;

import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:intl/date_symbol_data_local.dart';
import 'package:layout_audit/layout_audit.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:momeet/features/calendar/domain/schedule_address.dart';
import 'package:momeet/features/calendar/presentation/pages/calendar_page.dart';
import 'package:momeet/features/calendar/presentation/pages/schedule_detail_page.dart';
import 'package:momeet/features/calendar/presentation/pages/schedule_picker_page.dart';
import 'package:momeet/features/calendar/presentation/providers/calendar_providers.dart';
import 'package:momeet/features/calendar/presentation/providers/schedule_detail_providers.dart';
import 'package:momeet/features/calendar/presentation/state/calendar_state.dart';
import 'package:momeet/features/calendar/presentation/utils/schedule_visibility_sheet.dart';
import 'package:momeet/features/calendar/presentation/widgets/holiday_detail_sheet.dart';
import 'package:momeet/features/calendar/presentation/widgets/schedule_form_sheet.dart';
import 'package:momeet/features/calendar/presentation/widgets/schedule_appointment_block.dart';
import 'package:momeet/features/calendar/presentation/widgets/schedule_list_sheet.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:momeet/shared/providers/api_providers.dart';
import 'package:momeet/shared/providers/friend_providers.dart';
import 'package:syncfusion_flutter_calendar/calendar.dart';

import '../helpers/fake_rest_clients.dart';
import '../helpers/layout_audit_app.dart';
import '../helpers/schedule_fixtures.dart';
import '../helpers/timer_fixtures.dart';

/// 달력 화면과 일정 시트를 화면 크기 × 글자 배율 × 긴 문구로 점검한다.
///
/// 사용자가 넣는 글자(일정 제목·설명·태그 이름, 공휴일 이름)에 [StressText]를 넣는다.
void main() {
  setUpAll(() async {
    await initializeDateFormatting('ko');
  });

  final day = DateTime(2026, 4, 8);

  // 하루(4월 8일)에 제목이 서로 다른 일정 넷과 여러 날에 걸친 일정 하나가 겹친다.
  // 첫 일정만 스트레스 문구이고 나머지는 짧은 앱 밖 제목이라, 접히거나 사라지는 제목을 서로 가를 수 있다.
  const otherTitles = ['팀 회의', '고객 미팅', '보고서 마감'];
  List<ScheduleRead> schedules(String text) => [
    for (var i = 0; i < 4; i++)
      makeSchedule(
        id: 'schedule-$i',
        title: i == 0 ? text : otherTitles[i - 1],
        description: text,
        startTime: DateTime(2026, 4, 8, 9 + i * 2),
        endTime: DateTime(2026, 4, 8, 10 + i * 2),
        tags: [makeTag(id: 'tag-$i', name: text)],
      ),
    makeSchedule(
      id: 'schedule-long',
      title: '출장',
      startTime: DateTime(2026, 4, 6),
      endTime: DateTime(2026, 4, 10),
    ),
  ];

  // 일정이 몰린 날(8일)과 그 다음 이틀(9·10일)에 공휴일이 이어진다.
  List<HolidayItem> holidays(String text) => [
    for (final (day, name) in [(8, text), (9, '식목일'), (10, '대체공휴일')])
      HolidayItem(
        locdate: '202604${day.toString().padLeft(2, '0')}',
        seq: 1,
        dateKind: '01',
        dateName: name,
        isHoliday: true,
      ),
  ];

  // 스트레스 문구 일정을 친구(이름도 [text])가 공유한 것으로 바꾼다
  List<ScheduleRead> withShared(String text) => [
    schedules(
      text,
    ).first.copyWith(isShared: true, ownerId: 'friend-1', sourceTodoId: null),
    ...schedules(text).skip(1),
  ];

  Override friendsNamed(String text) => friendsProvider.overrideWith(
    (ref) async => [makeFriend('friend-1', displayName: text)],
  );

  List<Override> calendarOverrides(
    String text,
    CalendarViewType viewType, {
    bool shared = false,
  }) => [
    calendarSettingsProvider.overrideWith(
      () => _FixedSettings(
        CalendarSettingsState(
          viewType: viewType,
          selectedDate: day,
          displayDate: day,
          firstDayOfWeek: DateTime.sunday,
        ),
      ),
    ),
    currentSchedulesProvider.overrideWith(
      (ref) async => shared ? withShared(text) : schedules(text),
    ),
    currentHolidaysProvider.overrideWith((ref) async => holidays(text)),
  ];

  for (final viewType in [
    CalendarViewType.month,
    CalendarViewType.week,
    CalendarViewType.day,
  ]) {
    testLayoutAudit(
      'calendar_page_${viewType.name}',
      subject: '${viewType.name} 보기 일정·공휴일',
      build: (text) => wrapWithApp(
        overrides: calendarOverrides(text.value, viewType),
      )(const CalendarPage()),
      verify: (tester) {
        expectNoHiddenSchedule(tester);
        if (viewType == CalendarViewType.month) {
          // 일정이 몰린 날과 이어지는 공휴일 이름이 칸에 남아 있다
          for (final name in ['식목일', '대체공휴일']) {
            expect(find.text(name), findsWidgets);
          }
        }
      },
    );

    testLayoutAudit(
      'calendar_page_${viewType.name}_shared',
      subject: '${viewType.name} 보기 공유받은 일정',
      build: (text) => wrapWithApp(
        overrides: calendarOverrides(text.value, viewType, shared: true),
      )(const CalendarPage()),
      verify: expectNoHiddenSchedule,
    );
  }

  testLayoutAudit(
    'schedule_detail_page',
    subject: '일정 제목·설명·태그',
    build: (text) => wrapWithApp(
      overrides: [
        scheduleDetailProvider(
          ScheduleAddress('schedule-0'),
        ).overrideWith((ref) async => schedules(text.value).first),
        scheduleTimersProvider('schedule-0').overrideWith(
          (ref) async => [
            makeTimer(
              id: 'timer-1',
              status: TimerStatus.completed,
              elapsedTime: 1800,
            ),
          ],
        ),
      ],
    )(ScheduleDetailPage(address: ScheduleAddress('schedule-0'))),
  );

  testLayoutAudit(
    'schedule_detail_page_shared',
    subject: '일정 제목·공유한 친구 이름',
    build: (text) => wrapWithApp(
      overrides: [
        scheduleDetailProvider(
          ScheduleAddress('schedule-0'),
        ).overrideWith((ref) async => withShared(text.value).first),
        friendsNamed(text.value),
      ],
    )(ScheduleDetailPage(address: ScheduleAddress('schedule-0'))),
  );

  // 일정 입력 시트가 고르는 태그와 할 일 목록. 그룹·목록 이름과 첫 태그 이름에 [text]를 넣는다
  List<Override> formOverrides(String text) => [
    todosApiProvider.overrideWithValue(
      FakeTodosClient(const [], [makeTodoGroup(id: 'group-1', name: text)]),
    ),
    tagsApiProvider.overrideWithValue(
      FakeTagsClient([
        makeTagGroup(
          id: 'group-1',
          name: text,
          tags: [
            makeTag(id: 'tag-0', name: text),
            makeTag(id: 'tag-short', name: '짧은 태그'),
          ],
        ),
      ]),
    ),
  ];

  testLayoutAudit(
    'schedule_form_sheet',
    subject: '일정 제목·설명·태그',
    build: (text) => wrapWithApp(overrides: formOverrides(text.value))(
      SingleChildScrollView(
        child: ScheduleFormSheet(existingSchedule: schedules(text.value).first),
      ),
    ),
  );

  testLayoutAudit(
    'schedule_form_sheet_recurring',
    subject: '반복 일정 제목·설명·태그',
    build: (text) => wrapWithApp(overrides: formOverrides(text.value))(
      SingleChildScrollView(
        child: ScheduleFormSheet(
          existingSchedule: schedules(text.value).first.copyWith(
            recurrenceRule: 'FREQ=WEEKLY;INTERVAL=2;BYDAY=MO,WE,FR',
            recurrenceEnd: DateTime.utc(2026, 12, 31, 14, 59, 59),
            state: ScheduleState.confirmed,
          ),
        ),
      ),
    ),
  );

  // 반복 일정의 한 날짜를 고친다. 반복·상태 칸에 모든 반복 일정에 적용된다는 안내가 붙는다
  testLayoutAudit(
    'schedule_form_sheet_occurrence',
    subject: '반복 일정 한 날짜의 제목·설명·태그',
    build: (text) {
      final series = schedules(
        text.value,
      ).first.copyWith(id: 'series-0', recurrenceRule: 'FREQ=WEEKLY');
      final occurrence = series.copyWith(
        id: 'occurrence-0',
        recurrenceRule: null,
        parentId: 'series-0',
        instanceStart: series.startTime.add(const Duration(days: 7)),
        startTime: series.startTime.add(const Duration(days: 7)),
        endTime: series.endTime.add(const Duration(days: 7)),
      );
      return wrapWithApp(
        overrides: [
          ...formOverrides(text.value),
          scheduleDetailProvider(
            ScheduleAddress('series-0'),
          ).overrideWith((ref) async => series),
        ],
      )(
        SingleChildScrollView(
          child: ScheduleFormSheet(existingSchedule: occurrence),
        ),
      );
    },
  );

  testLayoutAudit(
    'schedule_form_sheet_new',
    subject: '일정 제목·태그',
    build: (text) => wrapWithApp(overrides: formOverrides(text.value))(
      SingleChildScrollView(
        child: ScheduleFormSheet(
          initialStartTime: DateTime(2026, 3, 2, 10),
          initialEndTime: DateTime(2026, 3, 2, 11),
          initialTitle: text.value,
        ),
      ),
    ),
  );

  testLayoutAudit(
    'schedule_picker_page',
    subject: '일정 제목',
    build: (text) => wrapWithApp(
      overrides: [
        linkableSchedulesProvider.overrideWith(
          (ref) async => schedules(text.value),
        ),
      ],
    )(const SchedulePickerPage()),
  );

  testLayoutAudit(
    'schedule_list_sheet',
    subject: '일정 제목',
    build: (text) => wrapWithApp()(
      ScheduleListSheet(date: day, schedules: schedules(text.value)),
    ),
  );

  // 저장된 설정 [saved]로 할 일 마감에서 만든 일정의 공유 설정 시트를 연다. 친구 이름에 [text]를 넣는다
  Widget visibilitySheet(String text, VisibilityUpdate? saved) {
    final client = FakeResourceVisibilityClient();
    if (saved != null) client.put(ResourceType.schedule, 'schedule-0', saved);
    return wrapWithApp(
      overrides: [
        visibilityApiProvider.overrideWithValue(client),
        friendsProvider.overrideWith(
          (ref) async => [
            makeFriend('friend-1', displayName: text),
            makeFriend('friend-2', displayName: '민수'),
          ],
        ),
      ],
    )(
      OpenOnStart(
        open: (context) => showScheduleVisibilitySheet(
          context,
          schedules(text).first.copyWith(sourceTodoId: 'todo-1'),
        ),
      ),
    );
  }

  testLayoutAudit(
    'schedule_visibility_sheet',
    subject: '친구 이름',
    build: (text) => visibilitySheet(text.value, null),
  );

  testLayoutAudit(
    'schedule_visibility_sheet_selected',
    subject: '친구 이름',
    build: (text) => visibilitySheet(
      text.value,
      const VisibilityUpdate(
        level: VisibilityLevel.selected,
        allowedUserIds: ['friend-1'],
      ),
    ),
  );

  testLayoutAudit(
    'schedule_visibility_sheet_emails',
    subject: '허용한 이메일·도메인',
    build: (text) => visibilitySheet(
      text.value,
      VisibilityUpdate(
        level: VisibilityLevel.allowedEmails,
        allowedEmails: ['${text.value}@example.com', 'kim@partner.com'],
        allowedDomains: [text.value, 'company.co.kr'],
      ),
    ),
  );

  testLayoutAudit(
    'schedule_list_sheet_shared',
    subject: '일정 제목·공유한 친구 이름',
    build: (text) => wrapWithApp(overrides: [friendsNamed(text.value)])(
      ScheduleListSheet(date: day, schedules: withShared(text.value)),
    ),
  );

  testLayoutAudit(
    'holiday_detail_sheet',
    subject: '공휴일 이름',
    build: (text) =>
        wrapWithApp()(HolidayDetailSheet(holiday: holidays(text.value).first)),
  );
}

class _FixedSettings extends CalendarSettings {
  _FixedSettings(this.initial);

  final CalendarSettingsState initial;

  @override
  CalendarSettingsState build() => initial;
}

/// 4월 8일에 겹친 일정 다섯이 화면에서 모두 셀 수 있다. 일정 막대는 하나, +N 막대는 N으로 센다.
/// 칸이 낮아 점으로만 보이는 월 보기는 뺀다
void expectNoHiddenSchedule(WidgetTester tester) {
  final calendar = tester.widget<SfCalendar>(find.byType(SfCalendar));
  if (calendar.view == CalendarView.month &&
      calendar.monthViewSettings.appointmentDisplayMode ==
          MonthAppointmentDisplayMode.indicator) {
    return;
  }
  final more = RegExp(r'^\+(\d+)$');
  var counted = 0;
  for (final block in find.byType(ScheduleAppointmentBlock).evaluate()) {
    final texts = find.descendant(
      of: find.byWidget(block.widget),
      matching: find.byType(Text),
    );
    final count = [
      for (final text in tester.widgetList<Text>(texts))
        if (more.firstMatch(text.data ?? '') case final match?)
          int.parse(match.group(1)!),
    ];
    counted += count.isEmpty ? 1 : count.single;
  }
  expect(counted, greaterThanOrEqualTo(5), reason: '막대와 +N으로 셀 수 없는 일정이 있다');
}
