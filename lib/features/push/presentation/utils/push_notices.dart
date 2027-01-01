import 'package:material_ui/material_ui.dart';
import 'package:momeet/core/push/push_status.dart';
import 'package:momeet/shared/ui/ui.dart';

/// 알림 켜기의 결과를 알린다. 권한을 허용하지 않은 것은 사용자가 고른 것이라 알리지 않는다
void showPushEnableNotice(
  ScaffoldMessengerState messenger,
  PushEnableResult result,
) {
  switch (result) {
    case PushEnableResult.enabled:
      messenger.showAppSnackBar('알림을 켰어요.', kind: AppNoticeKind.success);
    case PushEnableResult.failed:
      messenger.showAppSnackBar(
        '알림을 켜지 못했어요. 다시 시도해 주세요.',
        kind: AppNoticeKind.error,
      );
    case PushEnableResult.declined:
  }
}
