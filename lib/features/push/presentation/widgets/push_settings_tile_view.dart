import 'package:material_ui/material_ui.dart';
import 'package:momeet/core/push/push_status.dart';
import 'package:momeet/features/push/presentation/utils/push_texts.dart';

/// 설정의 알림 줄. 지금 상태와, 그 상태에서 할 수 있는 일이나 켜는 방법을 보인다
class PushSettingsTileView extends StatelessWidget {
  const PushSettingsTileView({
    super.key,
    required this.status,
    required this.busy,
    required this.onEnable,
    required this.onSendTest,
  });

  final PushStatus status;

  /// 알림을 켜거나 시험 알림을 보내는 중. 버튼을 막는다
  final bool busy;
  final VoidCallback onEnable;
  final VoidCallback onSendTest;

  @override
  Widget build(BuildContext context) {
    final texts = switch (status) {
      PushStatus.on => const ['켜짐'],
      PushStatus.denied => const [pushDeniedTitle, pushDeniedBody],
      PushStatus.needsInstall => const [
        '꺼짐',
        pushInstallTitle,
        pushInstallBody,
      ],
      PushStatus.off || PushStatus.unavailable => const ['꺼짐'],
    };
    final action = switch (status) {
      PushStatus.on => ('시험 알림 보내기', onSendTest),
      PushStatus.off => ('알림 켜기', onEnable),
      _ => null,
    };
    return ListTile(
      leading: Icon(
        Icons.notifications_outlined,
        color: Theme.of(context).colorScheme.onSurface,
      ),
      title: const Text('알림'),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final text in texts) Text(text),
          if (action case (final label, final onPressed))
            TextButton(
              onPressed: busy ? null : onPressed,
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                alignment: Alignment.centerLeft,
              ),
              child: Text(label),
            ),
        ],
      ),
    );
  }
}
