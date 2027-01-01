import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momeet/core/push/push_notifications_provider.dart';
import 'package:momeet/features/push/presentation/utils/push_notices.dart';
import 'package:momeet/features/push/presentation/widgets/push_settings_tile_view.dart';
import 'package:momeet/shared/ui/ui.dart';

/// 설정의 알림 줄과 그 아래 구분선. 알림을 켜거나 시험 알림을 보낸다. 모양은 [PushSettingsTileView]
///
/// 알림을 쓸 수 없으면([PushStatus.unavailable]) 아무것도 두지 않는다.
///
/// 테스트: test/features/push/push_settings_tile_test.dart
class PushSettingsTile extends ConsumerStatefulWidget {
  const PushSettingsTile({super.key});

  @override
  ConsumerState<PushSettingsTile> createState() => _PushSettingsTileState();
}

class _PushSettingsTileState extends ConsumerState<PushSettingsTile> {
  var _busy = false;

  Future<void> _run(Future<void> working) async {
    setState(() => _busy = true);
    await working;
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _enable() async {
    final messenger = ScaffoldMessenger.of(context);
    showPushEnableNotice(
      messenger,
      await ref.read(pushNotificationsProvider.notifier).enable(),
    );
  }

  Future<void> _sendTest() async {
    final messenger = ScaffoldMessenger.of(context);
    if (await ref.read(pushNotificationsProvider.notifier).sendTest()) {
      messenger.showAppSnackBar('시험 알림을 보냈어요.', kind: AppNoticeKind.success);
    } else {
      messenger.showAppSnackBar(
        '시험 알림을 보내지 못했어요. 다시 시도해 주세요.',
        kind: AppNoticeKind.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = ref.watch(pushNotificationsProvider);
    if (status == PushStatus.unavailable) return const SizedBox.shrink();
    return Column(
      children: [
        PushSettingsTileView(
          status: status,
          busy: _busy,
          onEnable: () => _run(_enable()),
          onSendTest: () => _run(_sendTest()),
        ),
        const Divider(height: 1),
      ],
    );
  }
}
