// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:freezed_annotation/freezed_annotation.dart';

part 'push_subscription_delete.freezed.dart';
part 'push_subscription_delete.g.dart';

/// 구독 삭제 (DELETE /v1/push/subscriptions의 본문)
@Freezed()
abstract class PushSubscriptionDelete with _$PushSubscriptionDelete {
  const factory PushSubscriptionDelete({required String endpoint}) =
      _PushSubscriptionDelete;

  factory PushSubscriptionDelete.fromJson(Map<String, Object?> json) =>
      _$PushSubscriptionDeleteFromJson(json);
}
