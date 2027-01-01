// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:freezed_annotation/freezed_annotation.dart';

part 'push_subscription_keys.freezed.dart';
part 'push_subscription_keys.g.dart';

/// 브라우저의 PushSubscription.toJSON()이 주는 keys
@Freezed()
abstract class PushSubscriptionKeys with _$PushSubscriptionKeys {
  const factory PushSubscriptionKeys({
    required String p256dh,
    required String auth,
  }) = _PushSubscriptionKeys;

  factory PushSubscriptionKeys.fromJson(Map<String, Object?> json) =>
      _$PushSubscriptionKeysFromJson(json);
}
