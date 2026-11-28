// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:freezed_annotation/freezed_annotation.dart';

part 'consent_notice_seen_create.freezed.dart';
part 'consent_notice_seen_create.g.dart';

/// 예고 확인 (PUT /v1/users/me/consent-notice의 본문)
@Freezed()
abstract class ConsentNoticeSeenCreate with _$ConsentNoticeSeenCreate {
  const factory ConsentNoticeSeenCreate({required String version}) =
      _ConsentNoticeSeenCreate;

  factory ConsentNoticeSeenCreate.fromJson(Map<String, Object?> json) =>
      _$ConsentNoticeSeenCreateFromJson(json);
}
