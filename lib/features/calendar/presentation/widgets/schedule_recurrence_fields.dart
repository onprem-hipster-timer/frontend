import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/calendar/domain/recurrence.dart';
import 'package:momeet/features/calendar/presentation/utils/recurrence_labels.dart';
import 'package:momeet/features/calendar/presentation/widgets/recurrence_count_sheet.dart';
import 'package:momeet/features/calendar/presentation/widgets/recurrence_custom_sheet.dart';
import 'package:momeet/shared/ui/ui.dart';

/// 일정 폼의 반복 칸과, 반복이 있을 때의 종료 칸
///
/// 반복 칸은 시작([anchor])에서 요일·날짜를 정한 선택지와 직접 설정을 고르고, 종료 칸은 계속 반복·날짜·횟수를 고른다.
/// 폼이 고를 수 없는 규칙은 풀어 쓴 글로 보이고 다른 반복을 고르기 전까지 그대로 둔다(종료 칸 없음).
/// [value]가 null이면 아직 모르는 것이라 누를 수 없다([errorText]가 없으면 불러오는 중).
/// [ruleFlash]·[endFlash]가 바뀌면 그 칸을 잠깐 밝혀 앱이 고쳤음을 알린다. [helperText]는 반복 칸 아래에 늘 보인다.
class ScheduleRecurrenceFields extends StatelessWidget {
  const ScheduleRecurrenceFields({
    super.key,
    required this.value,
    required this.anchor,
    required this.onChanged,
    this.helperText,
    this.errorText,
    this.ruleFlash,
    this.endFlash,
  });

  final ScheduleRecurrence? value;
  final DateTime anchor;
  final ValueChanged<ScheduleRecurrence> onChanged;
  final String? helperText;
  final String? errorText;
  final Object? ruleFlash;
  final Object? endFlash;

  @override
  Widget build(BuildContext context) {
    final value = this.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppFormSheet.fieldSpacing,
      children: [
        AppChangeFlash(
          token: ruleFlash,
          child: AppPickerField(
            label: '반복',
            icon: Icons.repeat,
            value: value == null || value is NoRecurrence
                ? null
                : recurrenceLabel(value, anchor),
            placeholder: value == null
                ? (errorText == null ? '불러오는 중' : null)
                : '반복 안 함',
            helperText: helperText,
            errorText: errorText,
            onTap: value == null
                ? null
                : () => _pickRecurrence(context, value, anchor, onChanged),
          ),
        ),
        if (value case final RepeatRule rule)
          AppChangeFlash(
            token: endFlash,
            child: AppPickerField(
              label: '반복 종료',
              icon: Icons.event_busy,
              value: recurrenceEndLabel(rule.end),
              onTap: () => _pickEnd(context, rule, anchor, onChanged),
            ),
          ),
      ],
    );
  }
}

Future<void> _pickRecurrence(
  BuildContext context,
  ScheduleRecurrence current,
  DateTime anchor,
  ValueChanged<ScheduleRecurrence> onChanged,
) async {
  final selected = presetOf(current, anchor);
  final preset = await showAppChoiceDialog<RecurrencePreset>(
    context,
    title: '반복',
    selected: selected,
    choices: [
      for (final preset in RecurrencePreset.values)
        AppDialogChoice(
          value: preset,
          label: presetLabel(preset, anchor),
          description:
              preset == RecurrencePreset.custom &&
                  selected == RecurrencePreset.custom
              ? recurrenceLabel(current, anchor)
              : null,
        ),
    ],
  );
  if (preset == null || !context.mounted) return;
  final end = current is RepeatRule ? current.end : const RecurrenceForever();
  if (presetValue(preset, end) case final picked?) {
    onChanged(picked);
    return;
  }
  final custom = await showAppSheet<RepeatRule>(
    context,
    builder: (context) => RecurrenceCustomSheet(
      initial: current is RepeatRule
          ? current
          : RepeatRule(
              RecurrenceFreq.weekly,
              weekdays: {anchor.toLocal().weekday},
              end: end,
            ),
      anchor: anchor,
    ),
  );
  if (custom != null) onChanged(custom);
}

enum _EndKind { forever, until, count }

Future<void> _pickEnd(
  BuildContext context,
  RepeatRule rule,
  DateTime anchor,
  ValueChanged<ScheduleRecurrence> onChanged,
) async {
  final end = rule.end;
  final kind = await showAppChoiceDialog<_EndKind>(
    context,
    title: '반복 종료',
    selected: switch (end) {
      RecurrenceForever() => _EndKind.forever,
      RecurrenceUntil() => _EndKind.until,
      RecurrenceCount() => _EndKind.count,
    },
    choices: const [
      AppDialogChoice(value: _EndKind.forever, label: '계속 반복'),
      AppDialogChoice(value: _EndKind.until, label: '날짜 지정'),
      AppDialogChoice(value: _EndKind.count, label: '횟수 지정'),
    ],
  );
  if (kind == null || !context.mounted) return;
  final start = anchor.toLocal();
  final first = DateTime(start.year, start.month, start.day);
  final RecurrenceEnd? picked;
  switch (kind) {
    case _EndKind.forever:
      picked = const RecurrenceForever();
    case _EndKind.until:
      final date = await showAppDatePicker(
        context,
        initial: end is RecurrenceUntil
            ? end.date
            : DateTime(first.year, first.month + 1, first.day),
        first: first,
        last: DateTime(first.year + 5, first.month, first.day),
      );
      picked = date == null ? null : RecurrenceUntil(date);
    case _EndKind.count:
      final count = await showAppSheet<int>(
        context,
        builder: (context) => RecurrenceCountSheet(
          initial: end is RecurrenceCount ? end.count : 10,
        ),
      );
      picked = count == null ? null : RecurrenceCount(count);
  }
  if (picked != null) onChanged(rule.copyWith(end: picked));
}
