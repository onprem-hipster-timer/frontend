import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/calendar/presentation/widgets/shared_schedule_body.dart';
import 'package:momeet_widgetbook/visibility/samples_visibility.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../sample_provider_scope.dart';
import 'samples_plan.dart';

@widgetbook.UseCase(name: '공유받은 일정 상세', type: SharedScheduleBody, path: '[달력]')
Widget sharedScheduleBody(BuildContext context) {
  final owner = context.knobs.object.dropdown(
    label: '공유한 사람',
    description: '친구가 아니면 누가 공유했는지 밝히지 않고 \'공유받음\'으로 보인다',
    options: sampleOwners.keys.toList(),
  );
  final schedule = planSchedule(
    id: 'schedule-shared',
    title: '영희 생일 저녁',
    start: DateTime(2026, 3, 6, 19),
    end: DateTime(2026, 3, 6, 21),
    tags: planTags.take(1).toList(),
    description: '역 앞 식당에서 7시에 만나요.',
  ).copyWith(isShared: true, ownerId: sampleOwners[owner]);
  // 앱에서는 일정 상세 화면의 본문이다. 수정·삭제·공유 설정·타이머 기록은 없다
  return SampleProviderScope(
    overrides: sampleFriendsOverrides,
    child: SharedScheduleBody(schedule: schedule),
  );
}
