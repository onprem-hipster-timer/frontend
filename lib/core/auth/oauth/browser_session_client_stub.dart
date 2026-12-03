import 'package:http/http.dart' as http;

/// 웹이 아니면 인증 서버의 브라우저 세션 쿠키가 없다
http.Client? browserSessionClient() => null;
