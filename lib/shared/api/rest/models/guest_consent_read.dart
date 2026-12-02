// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:freezed_annotation/freezed_annotation.dart';

import 'consent_notice_read.dart';

part 'guest_consent_read.freezed.dart';
part 'guest_consent_read.g.dart';

/// 게스트의 약관 동의 상태 (GET /v1/guests/me/consent). 필드는 회원 프로필(MyProfileRead)과 같은 뜻이다
@Freezed()
abstract class GuestConsentRead with _$GuestConsentRead {
  const factory GuestConsentRead({
    @JsonKey(name: 'consent_version') required String consentVersion,
    @JsonKey(name: 'consent_required') required bool consentRequired,
    @JsonKey(name: 'consent_notice') ConsentNoticeRead? consentNotice,
  }) = _GuestConsentRead;

  factory GuestConsentRead.fromJson(Map<String, Object?> json) =>
      _$GuestConsentReadFromJson(json);
}
