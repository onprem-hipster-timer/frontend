// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:freezed_annotation/freezed_annotation.dart';

part 'push_config_read.freezed.dart';
part 'push_config_read.g.dart';

/// 브라우저가 구독할 때 쓰는 설정
@Freezed()
abstract class PushConfigRead with _$PushConfigRead {
  const factory PushConfigRead({
    required bool enabled,
    @JsonKey(name: 'vapid_public_key') required String? vapidPublicKey,
  }) = _PushConfigRead;

  factory PushConfigRead.fromJson(Map<String, Object?> json) =>
      _$PushConfigReadFromJson(json);
}
