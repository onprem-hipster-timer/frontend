/// 이 브라우저의 푸시 알림 상태
enum PushStatus {
  /// 알림을 두지 않는다: 회원이 아니거나, 서버가 푸시를 끄거나, 브라우저가 지원하지 않거나, 아직 확인하지 못했다
  unavailable,

  /// 홈 화면에 추가해야 켤 수 있다(iOS·iPadOS)
  needsInstall,

  /// 켤 수 있다
  off,

  /// 브라우저에서 이 사이트의 알림을 막았다
  denied,

  /// 구독을 서버에 등록했다
  on,
}

/// 알림 켜기(`PushNotifications.enable`)의 결과
enum PushEnableResult {
  enabled,

  /// 브라우저가 묻는 권한을 허용하지 않았다
  declined,

  /// 권한은 받았지만 구독하거나 등록하지 못했다
  failed,
}
