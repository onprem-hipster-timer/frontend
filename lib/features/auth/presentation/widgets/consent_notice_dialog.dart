import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:momeet/core/providers/browser_provider.dart';
import 'package:momeet/core/providers/my_profile_provider.dart';
import 'package:momeet/features/auth/presentation/widgets/consent_notice_dialog_view.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:momeet/shared/ui/ui.dart';

/// 약관 예고 창을 연다. 밖을 누르거나 뒤로 가서 닫으면 확인했다고 남기지 않는다.
Future<void> showConsentNoticeDialog(
  BuildContext context,
  ConsentNoticeRead notice,
) => showAppDialog<void>(
  context,
  builder: (_) => ConsentNoticeDialog(notice: notice),
);

/// 확인을 누르면 창을 닫고 그 예고를 확인했다고 남긴다. 남기지 못해도 알리지 않고, 다음 실행에 다시 띄운다.
class ConsentNoticeDialog extends ConsumerWidget {
  const ConsentNoticeDialog({super.key, required this.notice});

  final ConsentNoticeRead notice;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ConsentNoticeDialogView(
      notice: notice,
      onConfirm: () {
        ref
            .read(myProfileProvider.notifier)
            .seeConsentNotice(notice.version)
            .ignore();
        Navigator.of(context).pop();
      },
      onOpenTerms: () => ref.read(openLinkProvider)(Uri.parse(notice.url!)),
    );
  }
}
