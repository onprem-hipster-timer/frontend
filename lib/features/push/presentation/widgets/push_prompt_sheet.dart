import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momeet/core/providers/shared_preferences_provider.dart';
import 'package:momeet/core/push/push_browser.dart';
import 'package:momeet/core/push/push_notifications_provider.dart';
import 'package:momeet/features/push/presentation/utils/push_notices.dart';
import 'package:momeet/features/push/presentation/widgets/push_prompt_sheet_view.dart';
import 'package:momeet/shared/ui/ui.dart';

/// 푸시 알림을 켜라는 시트를 이 브라우저에서 띄운 적이 있는지 적어 두는 키
const pushPromptShownKey = 'momeet.push_prompt_shown';

/// 타이머를 시작한 뒤, 알림을 켤 수 있으면 종료 알림을 받을지 묻는 시트를 띄운다.
///
/// 권한을 아직 묻지 않았거나 홈 화면에 추가해야 할 때만 띄우고, 이 브라우저에서 한 번만 띄운다(어떻게 닫든 다시
/// 띄우지 않는다). 그 뒤에는 마이페이지 설정에서 켠다.
///
/// 테스트: test/features/push/push_prompt_sheet_test.dart
Future<void> offerPushAfterTimerStart(
  BuildContext context,
  WidgetRef ref,
) async {
  final status = ref.read(pushNotificationsProvider);
  final askable =
      status == PushStatus.off &&
      ref.read(pushBrowserProvider).permission == PushPermission.undecided;
  if (!askable && status != PushStatus.needsInstall) return;
  final prefs = ref.read(sharedPreferencesProvider);
  if (prefs.containsKey(pushPromptShownKey)) return;
  await prefs.setBool(pushPromptShownKey, true);
  if (!context.mounted) return;
  await showAppSheet<void>(
    context,
    builder: (_) =>
        PushPromptSheet(needsInstall: status == PushStatus.needsInstall),
  );
}

/// 종료 알림을 받을지 묻는 시트. 모양은 [PushPromptSheetView]
class PushPromptSheet extends ConsumerStatefulWidget {
  const PushPromptSheet({super.key, required this.needsInstall});

  final bool needsInstall;

  @override
  ConsumerState<PushPromptSheet> createState() => _PushPromptSheetState();
}

class _PushPromptSheetState extends ConsumerState<PushPromptSheet> {
  var _busy = false;

  Future<void> _enable() async {
    // 브라우저가 묻는 사이 시트를 밀어 닫아도 결과는 알린다
    final messenger = ScaffoldMessenger.of(context);
    final enabling = ref.read(pushNotificationsProvider.notifier).enable();
    setState(() => _busy = true);
    final result = await enabling;
    if (mounted) Navigator.of(context).pop();
    showPushEnableNotice(messenger, result);
  }

  @override
  Widget build(BuildContext context) => PushPromptSheetView(
    needsInstall: widget.needsInstall,
    busy: _busy,
    onEnable: _enable,
  );
}
