// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:freezed_annotation/freezed_annotation.dart';

part 'consent_notice_read.freezed.dart';
part 'consent_notice_read.g.dart';

/// 예고한 다음 약관 (CONSENT_NEXT_*). 예고가 없으면 응답의 consent_notice는 null이다
@Freezed()
abstract class ConsentNoticeRead with _$ConsentNoticeRead {
  const factory ConsentNoticeRead({
    required String version,
    @JsonKey(name: 'effective_at') required DateTime effectiveAt,
    required String? url,
    @JsonKey(name: 'requires_reconsent') required bool requiresReconsent,
    required String? message,
    @JsonKey(name: 'in_effect') required bool inEffect,
    @JsonKey(name: 'seen_at') DateTime? seenAt,
  }) = _ConsentNoticeRead;

  factory ConsentNoticeRead.fromJson(Map<String, Object?> json) =>
      _$ConsentNoticeReadFromJson(json);
}
