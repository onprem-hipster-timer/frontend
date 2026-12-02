import 'package:flutter/foundation.dart';
import 'package:momeet/shared/api/rest/export.dart';

/// 서버에서 일정 하나를 가리키는 값. 조회·수정·삭제와 일정 상세 주소가 쓴다
///
/// 서버는 반복 일정의 회차를 돌려줄 때마다 새 id를 붙이므로, 회차는 원본 일정 id와
/// 회차 시작 시각([instanceStart])으로 가리키고 그 밖의 일정은 제 id로 가리킨다.
///
/// 테스트: test/features/calendar/domain/schedule_address_test.dart,
/// test/features/calendar/schedule_detail_route_test.dart
@immutable
class ScheduleAddress {
  /// [instanceStart]는 UTC로 맞춰 둔다. 같은 순간이면 같은 값이다
  ScheduleAddress(this.id, {DateTime? instanceStart})
    : instanceStart = instanceStart?.toUtc();

  /// [schedule]을 가리키는 값. 회차(`parentId`와 `instanceStart`가 있음)면 원본 일정과 회차 시작 시각이다
  factory ScheduleAddress.of(ScheduleRead schedule) => switch (schedule) {
    ScheduleRead(:final parentId?, :final instanceStart?) => ScheduleAddress(
      parentId,
      instanceStart: instanceStart,
    ),
    _ => ScheduleAddress(schedule.id),
  };

  /// 일정 id. 회차면 원본 반복 일정의 id다
  final String id;

  /// 회차의 시작 시각(UTC). 회차가 아니면 null
  final DateTime? instanceStart;

  @override
  bool operator ==(Object other) =>
      other is ScheduleAddress &&
      other.id == id &&
      other.instanceStart == instanceStart;

  @override
  int get hashCode => Object.hash(id, instanceStart);

  @override
  String toString() => switch (instanceStart) {
    final at? => '$id@${at.toIso8601String()}',
    null => id,
  };
}
