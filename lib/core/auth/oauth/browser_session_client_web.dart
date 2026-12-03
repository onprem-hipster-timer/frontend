import 'package:http/browser_client.dart';
import 'package:http/http.dart' as http;

/// 인증 서버에 이 브라우저의 쿠키를 함께 보내는 클라이언트
http.Client? browserSessionClient() => BrowserClient()..withCredentials = true;
