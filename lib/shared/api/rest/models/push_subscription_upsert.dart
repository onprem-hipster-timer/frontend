// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:freezed_annotation/freezed_annotation.dart';

import 'push_subscription_keys.dart';

part 'push_subscription_upsert.freezed.dart';
part 'push_subscription_upsert.g.dart';

/// 구독 등록 (PUT /v1/push/subscriptions의 본문)
@Freezed()
abstract class PushSubscriptionUpsert with _$PushSubscriptionUpsert {
  const factory PushSubscriptionUpsert({
    required String endpoint,
    required PushSubscriptionKeys keys,
    required String locale,
    required String timezone,
  }) = _PushSubscriptionUpsert;

  factory PushSubscriptionUpsert.fromJson(Map<String, Object?> json) =>
      _$PushSubscriptionUpsertFromJson(json);
}
