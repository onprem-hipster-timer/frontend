import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:momeet/app_route.dart';
import 'package:momeet/core/analytics/analytics_consent.dart';
import 'package:momeet/core/providers/my_profile_provider.dart';
import 'package:momeet/shared/ui/ui.dart';
import 'package:momeet/core/config/legal_links.dart';
import 'package:momeet/core/providers/browser_provider.dart';
import 'package:momeet/core/theme/theme_provider.dart';
import 'package:momeet/features/auth/domain/consent_notice.dart';
import 'package:momeet/features/auth/presentation/widgets/consent_notice_dialog.dart';
import 'package:momeet/core/providers/timezone_provider.dart';
import 'package:momeet/features/mypage/presentation/widgets/account_deletion_dialog.dart';
import 'package:momeet/features/push/presentation/widgets/push_settings_tile.dart';
import 'package:momeet/features/settings/settings.dart';

/// 마이페이지 설정 섹션
class SettingsSection extends StatelessWidget {
  final VoidCallback onSignOut;

  const SettingsSection({super.key, required this.onSignOut});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '설정',
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Column(
            children: [
              const _DarkModeTile(),
              const Divider(height: 1),
              const _TimezoneTile(),
              const Divider(height: 1),
              const PushSettingsTile(),
              const _AccountPageTiles(),
              const _AnalyticsTile(),
              const Divider(height: 1),
              const _LegalTiles(),
              const Divider(height: 1),
              ListTile(
                leading: Icon(Icons.logout, color: theme.colorScheme.error),
                title: Text(
                  '로그아웃',
                  style: TextStyle(color: theme.colorScheme.error),
                ),
                onTap: onSignOut,
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        // 실수로 누르지 않도록 설정 목록 밖 맨 아래에 작게 둔다
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () => showAccountDeletionDialog(context),
            style: TextButton.styleFrom(
              foregroundColor: theme.colorScheme.onSurfaceVariant,
            ),
            child: const Text('회원 탈퇴'),
          ),
        ),
      ],
    );
  }
}

/// 같은 사이트의 계정 화면으로 가는 줄들. 비밀번호 변경은 이메일로 본인을 확인하는 화면부터 열고, 2차 인증과 연결된 앱은
/// 마치면 마이페이지로 돌아오는 링크를 둔다(돌아온 뒤 갈 곳은 라우터가 정한다)
class _AccountPageTiles extends ConsumerWidget {
  const _AccountPageTiles();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(isWebProvider)) return const SizedBox.shrink();
    return const Column(
      children: [
        _AccountPageTile(
          icon: Icons.lock_outline,
          title: '비밀번호 변경',
          path: '/account/recovery',
        ),
        Divider(height: 1),
        _AccountPageTile(
          icon: Icons.phonelink_lock_outlined,
          title: '2차 인증',
          path: '/account/two-factor',
          returnHere: true,
        ),
        Divider(height: 1),
        _AccountPageTile(
          icon: Icons.apps,
          title: '연결된 앱',
          path: '/account/connected-apps',
          returnHere: true,
        ),
        Divider(height: 1),
      ],
    );
  }
}

/// 누르면 현재 탭을 같은 사이트의 계정 화면 [path]로 보낸다. [returnHere]이면 마이페이지 주소를 `return_to`로 붙인다
class _AccountPageTile extends ConsumerWidget {
  const _AccountPageTile({
    required this.icon,
    required this.title,
    required this.path,
    this.returnHere = false,
  });

  final IconData icon;
  final String title;
  final String path;
  final bool returnHere;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      trailing: const Icon(Icons.chevron_right),
      onTap: () async {
        final origin = Uri.parse(ref.read(appOriginProvider));
        var url = origin.resolve(path);
        if (returnHere) {
          url = url.replace(
            queryParameters: {
              'return_to': origin
                  .resolve('/')
                  .replace(fragment: AppRoute.mypage.path)
                  .toString(),
            },
          );
        }
        try {
          await ref.read(browserRedirectProvider)(url);
        } on Object {
          if (context.mounted) {
            showAppSnackBar(
              context,
              '$title 화면을 열지 못했습니다',
              kind: AppNoticeKind.error,
            );
          }
        }
      },
    );
  }
}

/// 다크 모드 켜기. 시스템 설정을 따르는 중이면 그 사실을 알린다
class _DarkModeTile extends ConsumerWidget {
  const _DarkModeTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final currentThemeMode = ref.watch(themeProvider);
    final isDarkMode = currentThemeMode == ThemeMode.system
        ? MediaQuery.platformBrightnessOf(context) == Brightness.dark
        : currentThemeMode == ThemeMode.dark;
    return SwitchListTile(
      secondary: Icon(Icons.dark_mode, color: theme.colorScheme.onSurface),
      title: const Text('다크 모드'),
      value: isDarkMode,
      onChanged: (value) {
        ref.read(themeProvider.notifier).toggleTheme(value);
      },
      subtitle: currentThemeMode == ThemeMode.system
          ? const Text('현재 시스템 설정을 따릅니다')
          : null,
    );
  }
}

/// 지금 타임존을 보이고, 누르면 타임존 고르기를 연다
class _TimezoneTile extends ConsumerWidget {
  const _TimezoneTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final currentTimezone =
        ref.watch(timezoneProvider).value ?? defaultTimezone;
    return ListTile(
      leading: Icon(Icons.language, color: theme.colorScheme.onSurface),
      title: const Text('타임존 설정'),
      subtitle: Text(
        getTimezoneDisplayName(currentTimezone),
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      trailing: Icon(
        Icons.chevron_right,
        color: theme.colorScheme.onSurfaceVariant,
      ),
      onTap: () {
        showTimezoneSelectionSheet(context);
      },
    );
  }
}

/// 사용성 분석(Microsoft Clarity) 허용. 언제든 켜고 끌 수 있다. 계정의 동의로 저장하고(지금 약관 버전의 동의를
/// 그 값과 함께 다시 보낸다), 저장되면 이 브라우저에도 그 값을 둔다. 저장하지 못하면 알리고 그대로 둔다
class _AnalyticsTile extends ConsumerWidget {
  const _AnalyticsTile();

  Future<void> _set(BuildContext context, WidgetRef ref, bool value) async {
    try {
      await ref.read(myProfileProvider.notifier).setAnalytics(value);
      ref
          .read(analyticsConsentProvider.notifier)
          .set(AnalyticsConsent.of(value));
    } on Object {
      if (context.mounted) {
        showAppSnackBar(
          context,
          '사용성 분석 설정을 저장하지 못했습니다',
          kind: AppNoticeKind.error,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final consent = ref.watch(analyticsConsentProvider);
    return SwitchListTile(
      secondary: Icon(
        Icons.analytics_outlined,
        color: theme.colorScheme.onSurface,
      ),
      title: const Text('사용성 분석 허용'),
      subtitle: const Text('화면 개선을 위해 화면 이용 기록을 Microsoft Clarity(미국)로 보냅니다'),
      value: consent == AnalyticsConsent.granted,
      onChanged: (value) => _set(context, ref, value),
    );
  }
}

/// 약관 문서 링크들과, 예고한 다음 약관이 있으면 그 줄
class _LegalTiles extends StatelessWidget {
  const _LegalTiles();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        _LegalLinkTile(
          icon: Icons.description_outlined,
          title: '이용약관',
          url: LegalLinks.terms,
        ),
        const Divider(height: 1),
        _LegalLinkTile(
          icon: Icons.privacy_tip_outlined,
          title: '개인정보처리방침',
          url: LegalLinks.privacy,
        ),
        const Divider(height: 1),
        _LegalLinkTile(
          icon: Icons.shield_outlined,
          title: '개인정보 보호 조치 안내',
          url: LegalLinks.trust,
        ),
        const _ConsentNoticeTile(),
      ],
    );
  }
}

/// 예고한 다음 약관이 있으면 언제부터 바뀌는지 보이고, 누르면 예고 창을 연다. 예고가 없으면 줄도 없다
class _ConsentNoticeTile extends ConsumerWidget {
  const _ConsentNoticeTile();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notice = ref.watch(
      myProfileProvider.select((profile) => profile.value?.consentNotice),
    );
    if (notice == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Column(
      children: [
        const Divider(height: 1),
        ListTile(
          leading: Icon(Icons.update, color: theme.colorScheme.onSurface),
          title: Text(notice.rowLabel),
          trailing: Icon(
            Icons.chevron_right,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          onTap: () => showConsentNoticeDialog(context, notice),
        ),
      ],
    );
  }
}

/// 누르면 [url]의 약관 문서를 새 탭으로 연다
class _LegalLinkTile extends ConsumerWidget {
  const _LegalLinkTile({
    required this.icon,
    required this.title,
    required this.url,
  });

  final IconData icon;
  final String title;
  final Uri url;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return ListTile(
      leading: Icon(icon, color: theme.colorScheme.onSurface),
      title: Text(title),
      trailing: Icon(
        Icons.open_in_new,
        color: theme.colorScheme.onSurfaceVariant,
      ),
      onTap: () => ref.read(openLinkProvider)(url),
    );
  }
}
