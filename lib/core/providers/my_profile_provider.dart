// 본인 프로필(GET /v1/users/me)과 약관 동의·회원 탈퇴

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:momeet/core/providers/auth_provider.dart';
import 'package:momeet/shared/api/rest/export.dart';
import 'package:momeet/shared/providers/api_providers.dart';

part 'my_profile_provider.g.dart';

/// 로그인한 사용자의 프로필. 로그인하지 않았으면 null
@Riverpod(keepAlive: true)
class MyProfileNotifier extends _$MyProfileNotifier {
  @override
  Future<MyProfileRead?> build() async {
    // JWT를 새로 받을 때마다 다시 부르지 않도록 사용자가 바뀔 때만 다시 받는다
    final userId = ref.watch(currentUserProvider.select((user) => user?.id));
    if (userId == null) return null;
    return ref.read(usersApiProvider).getMyProfileV1UsersMeGet();
  }

  Future<void>? _reloading;

  /// 프로필을 다시 받는다. 받는 동안 지금 값을 그대로 두고, 동시에 여러 번 불려도 한 번만 받는다.
  Future<void> reload() => _reloading ??= AsyncValue.guard(
    () => ref.read(usersApiProvider).getMyProfileV1UsersMeGet(),
  ).then((profile) => state = profile).whenComplete(() => _reloading = null);

  /// 만 14세 이상·이용약관·개인정보 수집·이용에 동의한다. 사용성 분석 동의 [analytics]는 선택이고 같은 요청에
  /// 담는다(null이면 고르지 않은 것).
  ///
  /// [version]은 프로필이 알려 준 현재 약관 버전이다. 그 사이 약관이 바뀌었으면
  /// 서버가 409로 거절하고, 그 오류를 그대로 던진다.
  Future<void> agree(String version, {bool? analytics}) async {
    final profile = await ref
        .read(usersApiProvider)
        .putMyConsentV1UsersMeConsentPut(
          body: ConsentCreate(
            version: version,
            ageOver14: true,
            terms: true,
            privacy: true,
            analytics: analytics,
          ),
        );
    state = AsyncData(profile);
  }

  /// 계정의 사용성 분석 동의를 [value]로 바꾼다. 이미 동의한 지금 약관 버전의 동의를 [value]와 함께 다시 보내면
  /// 서버가 그 값만 바꾼다. 프로필이 없거나 지금 약관에 아직 동의하지 않았으면 [StateError], 요청이 실패하면 그
  /// 오류를 던진다
  Future<void> setAnalytics(bool value) async {
    final current = await future;
    if (current == null || current.consentRequired) {
      throw StateError('지금 약관에 동의한 회원 프로필이 없습니다');
    }
    await agree(current.consentVersion, analytics: value);
  }

  /// 예고한 다음 약관 [version]을 확인했다고 남기고, 지금 프로필의 그 예고를 확인한 것으로 바꾼다. 남기지
  /// 못하면 오류를 그대로 던진다
  Future<void> seeConsentNotice(String version) async {
    await ref
        .read(usersApiProvider)
        .putMyConsentNoticeV1UsersMeConsentNoticePut(
          body: ConsentNoticeSeenCreate(version: version),
        );
    final profile = state.value;
    final notice = profile?.consentNotice;
    if (profile == null || notice == null || notice.version != version) return;
    state = AsyncData(
      profile.copyWith(
        consentNotice: notice.copyWith(seenAt: notice.seenAt ?? DateTime.now()),
      ),
    );
  }

  /// 회원 탈퇴를 신청하고 이 기기에서 로그아웃한다. 신청이 실패하면 오류를 그대로 던진다.
  ///
  /// 서버도 모든 기기의 세션을 끊지만, 이 기기는 바로 로그인 화면으로 가도록 직접 로그아웃한다.
  /// 로그아웃하지 못하면 탈퇴 대기 화면으로 가도록 받은 프로필로 바꾸고 그 오류를 던진다.
  Future<void> requestDeletion() async {
    final profile = await ref
        .read(usersApiProvider)
        .requestMyDeletionV1UsersMeDeletionPost();
    try {
      await ref.read(authProvider.notifier).signOut();
    } on Exception {
      state = AsyncData(profile);
      rethrow;
    }
  }

  /// 회원 탈퇴 신청을 취소한다. 실패하면 오류를 그대로 던진다.
  Future<void> cancelDeletion() async {
    final profile = await ref
        .read(usersApiProvider)
        .cancelMyDeletionV1UsersMeDeletionDelete();
    state = AsyncData(profile);
  }
}

/// 로그인한 사용자가 약관에 동의해야 하는지. 프로필을 불러오는 중이거나 실패했으면 null
@riverpod
bool? consentRequired(Ref ref) {
  final profile = ref.watch(myProfileProvider);
  if (profile.isLoading || profile.hasError) return null;
  return profile.value?.consentRequired;
}

/// 로그인한 사용자가 탈퇴를 신청해 파기를 기다리는지. 프로필을 불러오는 중이거나 실패했으면 null
@riverpod
bool? deletionPending(Ref ref) {
  final profile = ref.watch(myProfileProvider);
  if (profile.isLoading || profile.hasError) return null;
  final value = profile.value;
  return value == null ? null : value.deletionRequestedAt != null;
}
