import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/push/presentation/utils/push_texts.dart';
import 'package:momeet/shared/ui/ui.dart';

/// 종료 알림을 받을지 묻는 시트의 모양. [needsInstall]이면 묻는 대신 홈 화면에 추가하는 방법을 알린다
class PushPromptSheetView extends StatelessWidget {
  const PushPromptSheetView({
    super.key,
    required this.needsInstall,
    required this.busy,
    required this.onEnable,
  });

  final bool needsInstall;

  /// 알림을 켜는 중
  final bool busy;
  final VoidCallback onEnable;

  @override
  Widget build(BuildContext context) {
    return AppFormSheet(
      title: needsInstall ? pushInstallTitle : pushPromptTitle,
      actions: needsInstall
          ? FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('확인'),
            )
          : AppFormActionBar(
              cancelLabel: '나중에',
              submitLabel: '알림 받기',
              busy: busy,
              onSubmit: onEnable,
            ),
      children: [Text(needsInstall ? pushInstallBody : pushPromptBody)],
    );
  }
}
