import 'dart:js_interop';

@JS('location.replace')
external void _locationReplace(String url);

@JS('history.replaceState')
external void _replaceState(JSAny? data, String unused, String url);

/// 현재 탭을 [url]로 보낸다. 지금 주소는 방문 기록에 남기지 않는다(뒤로 가면 그 앞 화면으로 간다)
Future<void> leaveTo(Uri url) async => _locationReplace(url.toString());

/// 앱이 뜨기 전에 주소를 앱 경로 [route]의 해시 주소로 바꾼다. 방문 기록에 새 항목을 만들지 않는다
void replaceAppRoute(String route) => _replaceState(null, '', '/#$route');
