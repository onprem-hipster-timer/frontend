import 'package:go_router/go_router.dart';
import 'package:momeet/app_route.dart';
import 'package:momeet/features/calendar/domain/schedule_address.dart';

/// [address] 일정의 상세로 간다. 회차면 회차 시작 시각(UTC)을 주소에 담아 다시 열어도 같은 회차를 읽는다
///
/// 테스트: test/features/calendar/schedule_detail_route_test.dart
void goToScheduleDetail(GoRouter router, ScheduleAddress address) =>
    switch (address.instanceStart) {
      final at? => router.goNamed(
        AppRoute.scheduleOccurrenceDetail.name,
        pathParameters: {
          'scheduleId': address.id,
          'instanceStart': at.toIso8601String(),
        },
      ),
      null => router.goNamed(
        AppRoute.scheduleDetail.name,
        pathParameters: {'scheduleId': address.id},
      ),
    };

/// 일정 상세 주소 [state]가 가리키는 일정. 회차 시작 시각을 읽지 못하면 일정 id만 쓴다
ScheduleAddress scheduleAddressOf(GoRouterState state) {
  final instanceStart = state.pathParameters['instanceStart'];
  return ScheduleAddress(
    state.pathParameters['scheduleId']!,
    instanceStart: instanceStart == null
        ? null
        : DateTime.tryParse(instanceStart),
  );
}
