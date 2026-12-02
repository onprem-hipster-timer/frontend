// coverage:ignore-file
// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, unused_import, invalid_annotation_target, unnecessary_import

import 'package:dio/dio.dart';
import 'package:retrofit/retrofit.dart';

import '../models/consent_create.dart';
import '../models/consent_notice_seen_create.dart';
import '../models/my_profile_read.dart';

part 'users_client.g.dart';

@RestApi()
abstract class UsersClient {
  factory UsersClient(Dio dio, {String? baseUrl}) = _UsersClient;

  /// Get My Profile.
  ///
  /// 본인 표시 프로필 조회 (없으면 토큰 클레임으로 생성).
  ///
  /// `friend_code`를 공유하면 상대가 그 코드로 친구 요청을 보낼 수 있다.
  @GET('/v1/users/me')
  Future<MyProfileRead> getMyProfileV1UsersMeGet({
    @DioOptions() RequestOptions? options,
  });

  /// Put My Consent.
  ///
  /// 만 14세 이상 확인, 이용약관, 개인정보처리방침 동의 기록. 사용성 분석 동의(`analytics`)는 선택이다.
  ///
  /// `version`은 응답 전에 받은 현재 약관 시행일이어야 한다(다르면 409).
  /// 같은 버전에 다시 보내면 `analytics`만 바꾼다(빠졌거나 null이거나 저장된 값과 같으면 그대로).
  @PUT('/v1/users/me/consent')
  Future<MyProfileRead> putMyConsentV1UsersMeConsentPut({
    @Body() required ConsentCreate body,
    @DioOptions() RequestOptions? options,
  });

  /// Put My Consent Notice.
  ///
  /// 다음 약관 예고(`consent_notice`)를 확인한 기록. 지금의 예고 내용을 처음 확인한 시각을 남기고(프로필의.
  /// `consent_notice.seen_at`), 다시 보내도 바꾸지 않는다. 같은 버전의 예고 내용이 바뀌면 다시 확인할 수 있다.
  ///
  /// `version`은 프로필 응답의 `consent_notice.version`이어야 한다(다르거나 예고가 없으면 409).
  @PUT('/v1/users/me/consent-notice')
  Future<void> putMyConsentNoticeV1UsersMeConsentNoticePut({
    @Body() required ConsentNoticeSeenCreate body,
    @DioOptions() RequestOptions? options,
  });

  /// Request My Deletion.
  ///
  /// 회원 탈퇴 신청. 계정이 휴면이 되고 `deletion_scheduled_at` 뒤 파기된다.
  ///
  /// 다시 보내도 처음 신청 시각을 유지한다. 새로 신청하면 커밋 뒤 모든 기기의 로그인 세션을 끊는다.
  @POST('/v1/users/me/deletion')
  Future<MyProfileRead> requestMyDeletionV1UsersMeDeletionPost({
    @DioOptions() RequestOptions? options,
  });

  /// Cancel My Deletion.
  ///
  /// 회원 탈퇴 신청 취소. 신청하지 않았으면 아무것도 바꾸지 않는다.
  @DELETE('/v1/users/me/deletion')
  Future<MyProfileRead> cancelMyDeletionV1UsersMeDeletionDelete({
    @DioOptions() RequestOptions? options,
  });
}
