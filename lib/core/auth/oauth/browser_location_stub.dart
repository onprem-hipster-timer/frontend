/// 웹이 아니면 로그인 화면으로 보낼 탭이 없다
Future<void> leaveTo(Uri url) => Future.error(UnsupportedError('브라우저 탭이 없습니다'));

/// 웹이 아니면 바꿀 주소가 없다
void replaceAppRoute(String route) {}
