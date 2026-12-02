import 'package:material_ui/material_ui.dart';
import 'package:momeet/shared/ui/ui.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:momeet/core/utils/color_utils.dart';
import 'package:momeet/features/calendar/domain/schedule_address.dart';
import 'package:momeet/features/calendar/presentation/utils/schedule_detail_route.dart';
import 'package:momeet/features/visibility/presentation/widgets/shared_by_text.dart';
import 'package:momeet/features/calendar/presentation/utils/schedule_formatters.dart'
    as fmt;
import 'package:momeet/shared/api/rest/export.dart';

/// 특정 날짜의 일정 목록을 표시하는 바텀시트
///
/// 다중 일정이 있는 날짜를 탭하거나 "+N more"를 탭했을 때
/// 해당 날짜의 모든 일정을 리스트로 표시합니다.
/// 일정을 선택하면 시트를 닫고 [onScheduleTap]을, 없으면 상세 페이지로 이동합니다.
class ScheduleListSheet extends StatelessWidget {
  static final _headerDateFormat = DateFormat('M월 d일 (E)', 'ko');

  final DateTime date;
  final List<ScheduleRead> schedules;

  /// 시트를 닫은 뒤 누른 일정으로 부른다. 체험하기 흐름이 상세 화면 대신 제 단계로 가려고 받는다
  final ValueChanged<ScheduleRead>? onScheduleTap;

  const ScheduleListSheet({
    super.key,
    required this.date,
    required this.schedules,
    this.onScheduleTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 날짜 헤더
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
          // 한 줄에 다 들어가지 않으면 일정 개수를 날짜 아래로 내린다
          child: OverflowBar(
            spacing: 8,
            overflowSpacing: 4,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.calendar_today,
                    size: 20,
                    color: colorScheme.primary,
                  ),
                  const SizedBox(width: 12),
                  Flexible(
                    child: Text(
                      _headerDateFormat.format(date),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                '${schedules.length}개 일정',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurface.withValues(alpha: 0.6),
                ),
              ),
            ],
          ),
        ),

        const Divider(height: 1),

        // 일정 목록
        Flexible(
          child: ListView.separated(
            shrinkWrap: true,
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: schedules.length,
            separatorBuilder: (context, index) =>
                const Divider(height: 1, indent: 56),
            itemBuilder: (context, index) {
              final schedule = schedules[index];
              return _ScheduleTile(schedule: schedule, onTap: onScheduleTap);
            },
          ),
        ),

        // 안전 영역
        SizedBox(height: MediaQuery.paddingOf(context).bottom + 16),
      ],
    );
  }
}

/// 일정 한 줄. 누르면 시트를 닫고 [onTap]을, 없으면 상세로 간다. 공유받은 일정은 시간 옆에 공유한 사람을 보인다
class _ScheduleTile extends StatelessWidget {
  static final _timeFormat = DateFormat('HH:mm');

  const _ScheduleTile({required this.schedule, required this.onTap});

  final ScheduleRead schedule;
  final ValueChanged<ScheduleRead>? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasTag = schedule.tags.isNotEmpty;
    final tagColor = hasTag
        ? HexColor.fromHex(schedule.tags.first.color)
        : theme.colorScheme.outlineVariant;

    final start = schedule.startTime.toLocal();
    final end = schedule.endTime.toLocal();
    final allDay = fmt.isAllDay(start, end);

    final subtitleStyle = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurface.withValues(alpha: 0.6),
    );
    final timeText = allDay
        ? '종일'
        : '${_timeFormat.format(start)} - ${_timeFormat.format(end)}';

    return ListTile(
      leading: Container(
        width: 4,
        height: 40,
        decoration: BoxDecoration(
          color: tagColor,
          borderRadius: AppRadius.xsAll,
        ),
      ),
      title: Text(
        schedule.title,
        style: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w500,
        ),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: schedule.isShared
          ? SharedByText(
              ownerId: schedule.ownerId,
              prefix: '$timeText · ',
              style: subtitleStyle,
              maxLines: 1,
            )
          : Text(timeText, style: subtitleStyle),
      trailing: const Icon(Icons.chevron_right, size: 20),
      onTap: () {
        Navigator.of(context).pop();
        final onTap = this.onTap;
        if (onTap != null) return onTap(schedule);
        goToScheduleDetail(GoRouter.of(context), ScheduleAddress.of(schedule));
      },
    );
  }
}

/// 일정 목록 바텀시트를 표시하는 헬퍼 함수. 일정을 누르면 [onScheduleTap]을, 없으면 상세로 간다
Future<void> showScheduleListSheet(
  BuildContext context,
  DateTime date,
  List<ScheduleRead> schedules, {
  ValueChanged<ScheduleRead>? onScheduleTap,
}) {
  return showAppSheet<void>(
    context,
    builder: (context) => ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.5,
      ),
      child: ScheduleListSheet(
        date: date,
        schedules: schedules,
        onScheduleTap: onScheduleTap,
      ),
    ),
  );
}
