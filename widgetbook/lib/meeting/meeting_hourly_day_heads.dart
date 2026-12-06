import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/meeting/presentation/widgets/meeting_hourly_day_heads.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import 'samples_grid.dart';

@widgetbook.UseCase(
  name: '시간별 날짜 머리',
  type: MeetingHourlyDayHeads,
  path: '[모임]/내 시간 선택하기',
)
Widget meetingHourlyDayHeads(BuildContext context) {
  final knobs = context.knobs;
  final pressable = knobs.boolean(
    label: '누를 수 있음',
    description:
        '칠하는 중에는 날짜를 누르면 빈 날은 하루 전체를 칠하고, 답한 날은 초기화한다(마우스를 올리면 그 말이 뜬다). '
        '모두의 시간을 보는 동안은 날짜만 읽힌다',
    initialValue: true,
  );
  final mine = knobs.boolean(
    label: '내 시간 칠해 둠',
    description: '칠해 둔 날을 누르면 그날을 초기화한다',
    initialValue: true,
  );
  var last = '아직 누르지 않았어요';
  final board = gridBoard(gridMeeting(MeetingMode.hourly), mine: mine);
  // 앱에서는 시간별 격자의 칸 위, 시각 축 오른쪽에 놓인다
  return Padding(
    padding: const EdgeInsets.all(16),
    child: StatefulBuilder(
      builder: (context, setState) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 48,
            child: MeetingHourlyDayHeads(
              shading: board,
              gap: 6,
              onTap: pressable
                  ? (column) => setState(
                      () =>
                          last = '${board.grid.columnDays[column].day}일을 눌렀어요',
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 16),
          Text(last),
        ],
      ),
    ),
  );
}
