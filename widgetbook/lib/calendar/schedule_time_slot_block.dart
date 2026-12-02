import 'package:material_ui/material_ui.dart';
import 'package:momeet/core/utils/color_utils.dart';
import 'package:momeet/features/calendar/presentation/widgets/schedule_time_slot_block.dart';
import 'package:syncfusion_flutter_calendar/calendar.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import 'samples_plan.dart';

@widgetbook.UseCase(
  name: '주간·일간 일정 블록',
  type: ScheduleTimeSlotBlock,
  path: '[달력]',
)
Widget scheduleTimeSlotBlock(BuildContext context) {
  final knobs = context.knobs;
  final minutes = knobs.int.slider(
    label: '일정 길이(분)',
    description: '블록 높이가 된다(한 시간에 60). 40보다 낮으면 제목만 작게 보인다',
    initialValue: 90,
    min: 15,
    max: 240,
    divisions: 15,
  );
  final shared = knobs.boolean(
    label: '공유받은 일정',
    description: '옅은 바탕에 테두리를 두르고 제목 앞에 공유 표시를 둔다',
  );
  final start = DateTime(2026, 3, 2, 10);
  final height = MediaQuery.textScalerOf(context).scale(60) * minutes / 60;
  // 폭 360 화면의 일간 보기에서 시간 눈금(60)을 뺀 폭
  return ColoredBox(
    color: Theme.of(context).colorScheme.surface,
    child: Center(
      child: SizedBox(
        width: 300,
        height: height,
        child: ScheduleTimeSlotBlock(
          appointment: Appointment(
            subject: '분기 계획 회의',
            notes: '지난 분기 회고 자료 같이 보기',
            startTime: start,
            endTime: start.add(Duration(minutes: minutes)),
            color: HexColor.fromHex(planTags.first.color),
          ),
          height: height,
          active: false,
          shared: shared,
        ),
      ),
    ),
  );
}
