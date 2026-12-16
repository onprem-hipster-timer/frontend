import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/calendar/domain/recurrence.dart';
import 'package:momeet/features/calendar/presentation/utils/recurrence_labels.dart';
import 'package:momeet/features/calendar/presentation/widgets/recurrence_stepper.dart';
import 'package:momeet/shared/ui/ui.dart';

/// 반복을 직접 정하는 시트: 간격, 단위(일·주·개월·년), 매주면 요일. 확인하면 고른 반복으로 닫힌다
///
/// [initial]의 끝은 그대로 이어 간다. 요일·날짜를 정하지 않은 단위는 [anchor](일정의 시작)를 따른다.
class RecurrenceCustomSheet extends StatefulWidget {
  const RecurrenceCustomSheet({
    super.key,
    required this.initial,
    required this.anchor,
  });

  final RepeatRule initial;
  final DateTime anchor;

  @override
  State<RecurrenceCustomSheet> createState() => _RecurrenceCustomSheetState();
}

class _RecurrenceCustomSheetState extends State<RecurrenceCustomSheet> {
  late var _freq = widget.initial.freq;
  late var _interval = widget.initial.interval;
  late var _weekdays = {...widget.initial.weekdays};

  static const _units = {
    RecurrenceFreq.daily: '일',
    RecurrenceFreq.weekly: '주',
    RecurrenceFreq.monthly: '개월',
    RecurrenceFreq.yearly: '년',
  };

  /// 칩에 보일 요일. 고른 것이 없으면 시작 요일
  Set<int> get _shownWeekdays =>
      _weekdays.isEmpty ? {widget.anchor.toLocal().weekday} : _weekdays;

  RepeatRule get _rule => widget.initial.copyWith(
    freq: _freq,
    interval: _interval,
    weekdays: _freq == RecurrenceFreq.weekly ? _shownWeekdays : const {},
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppFormSheet(
      title: '직접 설정',
      actions: AppFormActionBar(
        submitLabel: '확인',
        onSubmit: () => Navigator.of(context).pop(_rule),
      ),
      children: [
        Text(
          recurrenceLabel(_rule, widget.anchor),
          style: theme.textTheme.titleMedium?.copyWith(
            color: theme.colorScheme.primary,
          ),
        ),
        RecurrenceStepper(
          label: '간격',
          value: _interval,
          onChanged: (value) => setState(() => _interval = value),
        ),
        SegmentedButton<RecurrenceFreq>(
          segments: [
            for (final MapEntry(key: freq, value: unit) in _units.entries)
              ButtonSegment(value: freq, label: Text(unit)),
          ],
          selected: {_freq},
          showSelectedIcon: false,
          onSelectionChanged: (picked) => setState(() => _freq = picked.single),
        ),
        if (_freq == RecurrenceFreq.weekly)
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var day = DateTime.monday; day <= DateTime.sunday; day++)
                FilterChip(
                  label: Text(weekdayName(day)),
                  selected: _shownWeekdays.contains(day),
                  onSelected: (on) => _toggle(day, on),
                ),
            ],
          ),
      ],
    );
  }

  /// 요일을 넣거나 뺀다. 마지막 하나는 빼지 않는다
  void _toggle(int day, bool on) {
    final next = {..._shownWeekdays};
    on ? next.add(day) : next.remove(day);
    if (next.isEmpty) return;
    setState(() => _weekdays = next);
  }
}
