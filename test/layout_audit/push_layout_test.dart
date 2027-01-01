@Tags(['layout_audit'])
library;

import 'package:flutter_test/flutter_test.dart' show Tags;
import 'package:layout_audit/layout_audit.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momeet/core/push/push_status.dart';
import 'package:momeet/features/push/presentation/widgets/push_prompt_sheet_view.dart';
import 'package:momeet/features/push/presentation/widgets/push_settings_tile_view.dart';
import 'package:momeet/shared/ui/ui.dart';

import '../helpers/layout_audit_app.dart';

/// 종료 알림 시트와 설정의 알림 줄을 화면 크기 × 글자 배율로 점검한다. 사용자가 넣는 글자는 없다
void main() {
  for (final needsInstall in [false, true]) {
    testLayoutAudit(
      needsInstall ? 'push_install_sheet' : 'push_prompt_sheet',
      subject: '안내',
      texts: const [StressTexts.koreanLong],
      build: (text) => wrapWithApp()(
        OpenOnStart(
          open: (context) => showAppSheet<void>(
            context,
            builder: (_) => PushPromptSheetView(
              needsInstall: needsInstall,
              busy: false,
              onEnable: () {},
            ),
          ),
        ),
      ),
    );
  }

  for (final status in [
    PushStatus.off,
    PushStatus.on,
    PushStatus.denied,
    PushStatus.needsInstall,
  ]) {
    testLayoutAudit(
      'push_settings_tile_${status.name}',
      subject: '안내',
      texts: const [StressTexts.koreanLong],
      build: (text) => wrapWithApp()(
        ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Card(
              child: PushSettingsTileView(
                status: status,
                busy: false,
                onEnable: () {},
                onSendTest: () {},
              ),
            ),
          ],
        ),
      ),
    );
  }
}
