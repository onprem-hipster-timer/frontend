import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/calendar/presentation/providers/calendar_providers.dart';
import 'package:momeet/features/calendar/presentation/utils/schedule_formatters.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:momeet/shared/ui/ui.dart';

/// 할 일의 마감 일정으로 연결할 일정을 고르는 화면을 연다. 고르지 않고 닫으면 null.
///
/// [linkableSchedulesProvider]의 일정을 시작 순으로 보이고, 제목으로 찾는다. 한 줄을 누르면 그 일정을 돌려준다.
///
/// 테스트: test/features/calendar/presentation/pages/schedule_picker_page_test.dart
Future<ScheduleRead?> showSchedulePicker(BuildContext context) =>
    Navigator.of(context, rootNavigator: true).push<ScheduleRead>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => const SchedulePickerPage(),
      ),
    );

/// 일정 고르기 화면. [showSchedulePicker]로 연다.
class SchedulePickerPage extends ConsumerStatefulWidget {
  const SchedulePickerPage({super.key});

  @override
  ConsumerState<SchedulePickerPage> createState() => _SchedulePickerPageState();
}

class _SchedulePickerPageState extends ConsumerState<SchedulePickerPage> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final schedules = ref.watch(linkableSchedulesProvider);
    final query = _query.text.trim().toLowerCase();
    return Scaffold(
      appBar: AppBar(title: const Text('일정 고르기')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              controller: _query,
              decoration: const InputDecoration(
                hintText: '제목으로 찾기',
                hintMaxLines: 2,
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          Expanded(
            child: schedules.when(
              loading: () => const AppLoading(),
              error: (error, _) => AppErrorState(
                title: '일정을 불러오지 못했습니다',
                error: error,
                onRetry: () => ref.invalidate(linkableSchedulesProvider),
              ),
              data: (schedules) => _ScheduleList(
                schedules: [
                  for (final schedule in schedules)
                    if (schedule.title.toLowerCase().contains(query)) schedule,
                ],
                onPick: (schedule) => Navigator.of(context).pop(schedule),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ScheduleList extends StatelessWidget {
  const _ScheduleList({required this.schedules, required this.onPick});

  final List<ScheduleRead> schedules;
  final ValueChanged<ScheduleRead> onPick;

  @override
  Widget build(BuildContext context) {
    if (schedules.isEmpty) {
      return const AppEmptyState(
        icon: Icons.event_busy,
        title: '연결할 수 있는 일정이 없습니다',
      );
    }
    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        for (final schedule in schedules)
          ListTile(
            leading: const Icon(Icons.event),
            title: Text(schedule.title),
            subtitle: Text(formatScheduleTime(schedule)),
            onTap: () => onPick(schedule),
          ),
      ],
    );
  }
}
