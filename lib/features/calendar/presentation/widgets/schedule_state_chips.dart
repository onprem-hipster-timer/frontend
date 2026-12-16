import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/calendar/presentation/utils/schedule_formatters.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:momeet/shared/ui/ui.dart';

/// 일정 폼의 상태 고르기: 예정·확정·취소 중 하나
///
/// [selected]가 null이면 아직 모르는 것이라 누를 수 없다. [helperText]는 칩 아래에 늘 보인다.
class ScheduleStateChips extends StatelessWidget {
  const ScheduleStateChips({
    super.key,
    required this.selected,
    required this.onChanged,
    this.helperText,
  });

  final ScheduleState? selected;
  final ValueChanged<ScheduleState> onChanged;
  final String? helperText;

  static const _icons = {
    ScheduleState.planned: Icons.event_outlined,
    ScheduleState.confirmed: Icons.check_circle_outline,
    ScheduleState.cancelled: Icons.cancel_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final onPrimary = theme.colorScheme.onPrimary;
    final helperText = this.helperText;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const AppSectionHeader('상태'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final MapEntry(key: state, value: icon) in _icons.entries)
              ChoiceChip(
                label: Text(getScheduleStatusText(state)),
                selected: selected == state,
                onSelected: selected == null
                    ? null
                    : (on) {
                        if (on) onChanged(state);
                      },
                avatar: Icon(
                  icon,
                  size: 18,
                  color: selected == state
                      ? onPrimary
                      : getScheduleStatusColor(context, state),
                ),
                selectedColor: getScheduleStatusColor(context, state),
                labelStyle: selected == state
                    ? TextStyle(color: onPrimary)
                    : null,
                showCheckmark: false,
              ),
          ],
        ),
        if (helperText != null) ...[
          const SizedBox(height: 6),
          Text(
            helperText,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}
