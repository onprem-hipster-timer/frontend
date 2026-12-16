import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/calendar/presentation/widgets/schedule_state_chips.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

const _states = {
  '예정': ScheduleState.planned,
  '확정': ScheduleState.confirmed,
  '취소': ScheduleState.cancelled,
  '불러오는 중': null,
};

@widgetbook.UseCase(name: '일정 상태 고르기', type: ScheduleStateChips, path: '[달력]')
Widget scheduleStateChips(BuildContext context) {
  final knobs = context.knobs;
  final state = knobs.object.dropdown(
    label: '처음 상태',
    description: '새 일정에는 칸이 없고 예정으로 만든다. 반복 일정의 한 날짜는 원본 일정을 받기 전까지 누를 수 없다',
    options: _states.keys.toList(),
  );
  final occurrence = knobs.boolean(
    label: '반복 일정의 한 날짜',
    description: '상태는 반복 일정 전체에 하나라, 한 날짜에서 바꾸면 모든 날짜가 바뀐다고 늘 보인다',
  );
  // 일정 수정 시트의 입력 칸 여백. 노브를 바꾸면 그 상태에서 다시 시작한다
  return SingleChildScrollView(
    padding: const EdgeInsets.all(24),
    child: _StateDemo(
      key: ValueKey((state, occurrence)),
      initial: _states[state],
      helperText: occurrence ? '모든 반복 일정에 적용' : null,
    ),
  );
}

/// 칩을 누르면 바로 골라지도록 상태를 들고 있는다
class _StateDemo extends StatefulWidget {
  const _StateDemo({super.key, required this.initial, this.helperText});

  final ScheduleState? initial;
  final String? helperText;

  @override
  State<_StateDemo> createState() => _StateDemoState();
}

class _StateDemoState extends State<_StateDemo> {
  late ScheduleState? _state = widget.initial;

  @override
  Widget build(BuildContext context) {
    return ScheduleStateChips(
      selected: _state,
      onChanged: (state) => setState(() => _state = state),
      helperText: widget.helperText,
    );
  }
}
