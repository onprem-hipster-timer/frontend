import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:momeet/core/network/explicit_null_interceptor.dart';
import 'package:momeet/features/calendar/presentation/providers/schedule_mutations.dart';
import 'package:momeet/features/calendar/presentation/utils/schedule_form_submit.dart';
import 'package:momeet/shared/domain/terms.dart';

/// [patches]를 차례로 보낸다. 하나가 실패해도 나머지를 보내고, 실패한 요청과 오류를 돌려준다
///
/// 시트가 먼저 닫혀도 끝까지 보내도록 [container]로 보낸다.
Future<List<(SchedulePatch, Object)>> sendSchedulePatches(
  ProviderContainer container,
  List<SchedulePatch> patches,
) async {
  final failed = <(SchedulePatch, Object)>[];
  for (final patch in patches) {
    try {
      await updateScheduleMutation.run(
        container,
        (tsx) => tsx
            .get(scheduleMutationsProvider.notifier)
            .updateSchedule(
              patch.address,
              patch.body,
              options: explicitNulls(patch.nullFields),
              sourceTodoChanged: patch.body.sourceTodoPolicy != null,
            ),
      );
    } catch (error) {
      failed.add((patch, error));
    }
  }
  return failed;
}

/// 일부만 저장하지 못했을 때의 알림. 모두 실패했으면 null
String? schedulePartialFailureMessage(
  List<SchedulePatch> patches,
  List<(SchedulePatch, Object)> failed,
) {
  if (failed.isEmpty || failed.length == patches.length) return null;
  final series = patches
      .where((patch) => patch.part == ScheduleEditPart.series)
      .firstOrNull;
  if (series == null) return null;
  final name = _seriesPartName(series);
  const own = '이 날짜의 변경';
  return failed.single.$1.part == ScheduleEditPart.series
      ? '${name.withJosa('을', '를')} 저장하지 못했습니다. ${own.withJosa('은', '는')} 저장했습니다'
      : '${own.withJosa('을', '를')} 저장하지 못했습니다. ${name.withJosa('은', '는')} 저장했습니다';
}

/// 반복 일정 전체에 보낸 칸의 이름
String _seriesPartName(SchedulePatch patch) {
  final body = patch.body;
  final recurrence =
      body.recurrenceRule != null ||
      body.recurrenceEnd != null ||
      patch.nullFields.isNotEmpty;
  final state = body.state != null;
  return switch ((recurrence, state)) {
    (true, true) => '반복·상태',
    (true, false) => '반복',
    _ => '상태',
  };
}
