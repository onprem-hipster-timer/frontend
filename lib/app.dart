// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

// 앱 메인 위젯
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:momeet/core/analytics/analytics_account_sync.dart';
import 'package:momeet/core/config/app_config.dart';
import 'package:momeet/core/push/push_notifications_provider.dart';
import 'package:momeet/shared/ui/ui.dart';
import 'package:momeet/core/theme/theme_provider.dart';
import 'package:momeet/router.dart';
import 'package:cupertino_ui/cupertino_ui.dart'
    show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart'
    show GlobalWidgetsLocalizations;

/// 앱의 [ScaffoldMessenger]. 로그아웃해 [AccountScope] 아래 트리가 다시 만들어져도 같은 상태를
/// 이어 써서, 로그아웃 직전에 잡아 둔 messenger로 띄운 스낵바가 사라지지 않는다.
final appScaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

class MoMeetApp extends ConsumerWidget {
  const MoMeetApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // GoRouter 인스턴스 가져오기
    // (routerProvider 내부에서 authProvider를 listen하여 redirect를 자동 재평가)
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeProvider);
    // 회원이면 계정의 사용성 분석 동의를 이 브라우저에 맞춘다
    ref.watch(analyticsAccountSyncProvider);
    // 회원이면 이 브라우저의 푸시 구독을 맞춘다
    ref.listen(pushNotificationsProvider, (_, _) {});

    return MaterialApp.router(
      title: AppConfig.appName,
      scaffoldMessengerKey: appScaffoldMessengerKey,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate, // Material 위젯 내부 텍스트 번역
        GlobalWidgetsLocalizations.delegate, // 기본 위젯의 텍스트 방향 등 설정
        GlobalCupertinoLocalizations.delegate, // iOS 스타일 위젯 번역
      ],
      supportedLocales: const [Locale('ko', 'KR'), Locale('en', 'US')],
      locale: const Locale('ko', 'KR'),
      themeMode: themeMode,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      routerConfig: router,
      debugShowCheckedModeBanner: false,
    );
  }
}
