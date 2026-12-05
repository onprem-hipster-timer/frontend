import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/meeting/domain/meeting_shading.dart';
import 'package:momeet/features/meeting/domain/my_availability.dart';
import 'package:momeet/features/meeting/presentation/utils/meeting_formatters.dart';
import 'package:momeet/features/meeting/presentation/widgets/meeting_grid_geometry.dart';
import 'package:momeet/shared/ui/ui.dart';

/// 시간별 격자의 날짜 머리 줄. 누르면 [onTap]에 그 날짜 열을 넘기고, [onTap]이 없으면 누를 수 없다
class MeetingHourlyDayHeads extends StatelessWidget {
  const MeetingHourlyDayHeads({
    super.key,
    required this.shading,
    required this.gap,
    required this.onTap,
  });

  final MeetingShading shading;
  final double gap;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final grid = shading.grid;
    final onTap = this.onTap;
    return Row(
      children: [
        for (final (i, day) in grid.columnDays.indexed) ...[
          if (i > 0) SizedBox(width: gap),
          Expanded(
            child: _DayHead(
              day: day,
              answers: [
                for (final cell in grid.cells)
                  if (cell.column == i) shading.answerAt(cell),
              ],
              onTap: onTap == null ? null : () => onTap(i),
            ),
          ),
        ],
      ],
    );
  }
}

/// 시간별의 날짜 머리: 요일과 '3.1'. 누르면 답하지 않은 날은 그날 전체를 되는 칸으로, 답한 날은 지운다.
/// [onTap]이 없으면 날짜만 읽힌다
class _DayHead extends StatelessWidget {
  const _DayHead({
    required this.day,
    required this.answers,
    required this.onTap,
  });

  final DateTime day;

  /// 그날 칸마다 내 답
  final List<MeetingAnswer> answers;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final head = FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        children: [
          Text(
            weekdayName(day.weekday - 1),
            style: theme.textTheme.labelSmall?.copyWith(
              color:
                  meetingWeekendColor(context, day.weekday % 7) ??
                  theme.colorScheme.onSurfaceVariant,
            ),
          ),
          Text(
            '${day.month}.${day.day}',
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
    if (onTap == null) {
      return Semantics(
        label: meetingDayLabel(day),
        excludeSemantics: true,
        child: head,
      );
    }
    final hint = answers.any((answer) => answer != MeetingAnswer.unanswered)
        ? '그날 일정을 초기화합니다'
        : '하루 전체를 되는 시간으로 칠합니다';
    return Semantics(
      label: '${meetingDayLabel(day)} 하루 전체',
      hint: hint,
      button: true,
      excludeSemantics: true,
      child: Tooltip(
        message: hint,
        child: InkWell(
          borderRadius: AppRadius.smAll,
          onTap: onTap,
          child: head,
        ),
      ),
    );
  }
}
