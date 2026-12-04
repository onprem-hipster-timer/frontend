import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:momeet/core/analytics/usage_analytics.dart';

/// 로그인·Guest 고르기(사용성 분석에 고른 것을 보낸다)가 있는 use case의 provider. 미리보기에서는 보내지 않는다
final meetingLoginOverrides = <Override>[
  usageAnalyticsProvider.overrideWithValue(const _NoUsageAnalytics()),
];

class _NoUsageAnalytics implements UsageAnalytics {
  const _NoUsageAnalytics();

  @override
  void event(UsageEvent event) {}

  @override
  void tag(UsageTag tag) {}
}
