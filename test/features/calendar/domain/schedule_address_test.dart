import 'package:flutter_test/flutter_test.dart';
import 'package:momeet/features/calendar/domain/schedule_address.dart';

import '../../../helpers/schedule_fixtures.dart';

void main() {
  final instanceStart = DateTime.utc(2026, 11, 18, 5);

  test('반복 일정의 회차는 원본 일정 id와 회차 시작 시각으로 가리킨다', () {
    final occurrence = makeSchedule(
      id: 'occurrence-1',
    ).copyWith(parentId: 'series-1', instanceStart: instanceStart);

    expect(
      ScheduleAddress.of(occurrence),
      ScheduleAddress('series-1', instanceStart: instanceStart),
    );
  });

  test('회차가 아닌 일정은 제 id로 가리킨다', () {
    expect(
      ScheduleAddress.of(makeSchedule(id: 'schedule-1')),
      ScheduleAddress('schedule-1'),
    );
  });

  test('원본 일정 id나 회차 시작 시각 하나만 있으면 제 id로 가리킨다', () {
    final schedule = makeSchedule(id: 'schedule-1');

    expect(
      ScheduleAddress.of(schedule.copyWith(parentId: 'series-1')),
      ScheduleAddress('schedule-1'),
    );
    expect(
      ScheduleAddress.of(schedule.copyWith(instanceStart: instanceStart)),
      ScheduleAddress('schedule-1'),
    );
  });

  test('회차 시작 시각은 시간대가 달라도 같은 순간이면 같은 값이다', () {
    final local = ScheduleAddress(
      'series-1',
      instanceStart: instanceStart.toLocal(),
    );
    final offset = ScheduleAddress(
      'series-1',
      instanceStart: DateTime.parse('2026-11-18T14:00:00+09:00'),
    );
    final utc = ScheduleAddress('series-1', instanceStart: instanceStart);

    expect(local, utc);
    expect(offset, utc);
    expect(local.hashCode, utc.hashCode);
    expect(local.instanceStart!.isUtc, isTrue);
  });

  test('회차 시작 시각이 다르거나 회차가 아니면 다른 값이다', () {
    final utc = ScheduleAddress('series-1', instanceStart: instanceStart);

    expect(
      ScheduleAddress(
        'series-1',
        instanceStart: instanceStart.add(const Duration(days: 7)),
      ),
      isNot(utc),
    );
    expect(ScheduleAddress('series-1'), isNot(utc));
  });
}
