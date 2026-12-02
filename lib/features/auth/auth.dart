// Auth Feature - Barrel Export
//
// 인증 기능의 공개 API를 정의합니다.

// Domain
export 'domain/auth_error_type.dart';

// Pages
export 'presentation/pages/login_page.dart';
export 'presentation/pages/signup_page.dart';
export 'presentation/pages/forgot_password_page.dart';
export 'presentation/pages/verification_page.dart';
export 'presentation/pages/auth_error_page.dart';
export 'presentation/pages/consent_page.dart';
export 'presentation/pages/account_deletion_pending_page.dart';
export 'presentation/pages/guest_session_page.dart';
export 'presentation/pages/consent_notice_host.dart';

// Widgets
export 'presentation/widgets/auth_button.dart';
export 'presentation/widgets/auth_text_field.dart';

// 체험하기 흐름이 앱의 화면 그대로 쓰는 위젯·함수
export 'presentation/widgets/auth_switch_prompt.dart' show AuthSwitchPrompt;
