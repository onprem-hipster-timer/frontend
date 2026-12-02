// This Source Code Form is subject to the terms of the Mozilla Public
// License, v. 2.0. If a copy of the MPL was not distributed with this
// file, You can obtain one at https://mozilla.org/MPL/2.0/.

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:momeet/core/providers/retry_policy.dart';
import 'package:material_ui/material_ui.dart';
import 'package:momeet/shared/ui/theme/app_fonts.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz;
import 'package:momeet/app.dart';
import 'package:momeet/core/analytics/analytics_consent.dart';
import 'package:momeet/core/analytics/analytics_consent_bridge.dart'
    if (dart.library.js_interop) 'package:momeet/core/analytics/analytics_consent_bridge_web.dart';
import 'package:momeet/core/auth/oauth/browser_location_stub.dart'
    if (dart.library.js_interop) 'package:momeet/core/auth/oauth/browser_location_web.dart';
import 'package:momeet/core/auth/oauth/oauth_session.dart';
import 'package:momeet/core/auth/oauth/oauth_token_store.dart';
import 'package:momeet/core/auth/sign_in_callback.dart';
import 'package:momeet/core/providers/account_scope.dart';
import 'package:momeet/core/providers/shared_preferences_provider.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ============================================================
  // Intl Locale 초기화 (DateFormat 사용을 위해 필요)
  // ============================================================
  await initializeDateFormatting('ko_KR', null);
  await initializeDateFormatting('en_US', null);

  await dotenv.load(fileName: "assets/.env");

  // ============================================================
  // SharedPreferences 프리로드
  // ============================================================
  final prefs = await SharedPreferences.getInstance();

  // ============================================================
  // 로그인 토큰 프리로드 (보안 저장소는 비동기라 먼저 읽어 둔다)
  // ============================================================
  await _dropUnusedSessionKeys(prefs);
  final oauthTokenStore = OAuthTokenStore(const FlutterSecureStorage());
  await oauthTokenStore.load();

  // 로그인 콜백으로 열렸으면 로그인을 마치고 주소를 이어서 열 화면으로 바꾼다. 라우터는 콜백 주소를 보지 않는다
  if (kIsWeb) {
    final callback = ProviderContainer(
      overrides: [oauthTokenStoreProvider.overrideWithValue(oauthTokenStore)],
    );
    final next = await completeSignInCallback(
      Uri.base.fragment,
      callback.read(oauthSessionProvider),
      prefs,
    );
    callback.dispose();
    if (next != null) replaceAppRoute(next);
  }

  // ============================================================
  // IANA Timezone DB 초기화
  // ============================================================
  tz.initializeTimeZones();

  // 웹이 아니면 동의를 메모리에만 두므로, 로그아웃해 컨테이너가 바뀌어도 같은 인스턴스를 쓴다
  final analyticsConsentBridge = createAnalyticsConsentBridge();

  runApp(
    AccountScope(
      // 토큰 저장소도 같은 인스턴스를 넘긴다. 로그아웃이 지운 토큰을 새 컨테이너가 그대로 이어받는다
      createContainer: () => ProviderContainer(
        retry: appRetry,
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          oauthTokenStoreProvider.overrideWithValue(oauthTokenStore),
          analyticsConsentBridgeProvider.overrideWithValue(
            analyticsConsentBridge,
          ),
        ],
      ),
      child: const MoMeetApp(),
    ),
  );
  // 글꼴의 나머지 굵기는 첫 화면을 그린 뒤에 받는다
  WidgetsBinding.instance.addPostFrameCallback((_) => appFontWeights());
}

/// 쓰지 않는 로그인 키를 지운다. 웹 페이지는 `momeet.oauth_tokens`가 있는지로 로그인 여부를 보므로 남겨 두지 않는다
Future<void> _dropUnusedSessionKeys(SharedPreferences prefs) async {
  try {
    await const FlutterSecureStorage().delete(key: 'momeet.session_token');
  } catch (_) {}
  await prefs.remove('momeet.session_token');
  await prefs.remove('momeet.google_sign_in_code');
}
