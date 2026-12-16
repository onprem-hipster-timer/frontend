# Momeet Frontend 기여 가이드

**[English version](CONTRIBUTING.md)**

Momeet Frontend에 관심을 가져주셔서 감사합니다. 이 문서는 기여 절차와 가이드라인을 설명합니다.

## 목차

- [시작하기 전에](#시작하기-전에)
- [개발 환경](#개발-환경)
- [코딩 표준](#코딩-표준)
- [커밋 가이드라인](#커밋-가이드라인)
- [Pull Request 절차](#pull-request-절차)
- [리뷰 프로세스](#리뷰-프로세스)

---

## 시작하기 전에

### 기존 이슈 확인

작업을 시작하기 전에, 동일한 이슈나 PR이 있는지 확인하세요:

1. [기존 이슈](https://github.com/onprem-hipster-timer/frontend/issues) 검색
2. [기존 PR](https://github.com/onprem-hipster-timer/frontend/pulls) 검색

없다면, 먼저 이슈를 생성하여 변경 사항을 논의하세요.

### Issue First 정책

**사소하지 않은 모든 변경은 먼저 이슈가 필요합니다.**

- 버그 수정: 버그 리포트 이슈 생성
- 새 기능: 기능 요청 이슈 생성
- 문서: 작은 수정은 바로 PR 가능

이를 통해 프로젝트 방향과 일치하는 작업을 보장하고 중복 작업을 방지합니다.

---

## 개발 환경

### 필수 사항

- [FVM](https://fvm.app/documentation/getting-started/installation) (Flutter Version Management)
- Git
- Android Studio 또는 VS Code
- Android SDK (Android 빌드용)
- Xcode (macOS 전용, iOS 빌드용)

### 설정

```bash
# Fork 후 clone
git clone https://github.com/YOUR_USERNAME/frontend.git
cd frontend

# FVM으로 Flutter SDK 설치
fvm install stable
fvm use stable

# 의존성 설치
fvm flutter pub get

# 코드 생성
fvm dart run build_runner build --delete-conflicting-outputs

# Git Hooks 설치 (Lefthook)
dart pub global activate lefthook_dart
lefthook install
```

### 앱 실행

```bash
# 환경 확인
fvm flutter doctor -v

# 연결된 디바이스 또는 에뮬레이터에서 실행
fvm flutter run
```

### 테스트 실행

**모든 코드 변경은 테스트를 통과해야 합니다.**

```bash
# 전체 테스트 실행
fvm flutter test

# 특정 테스트 파일
fvm flutter test test/widget_test.dart

# 커버리지 포함
fvm flutter test --coverage
```

#### 레이아웃 점검

모든 위젯 테스트는 끝난 뒤 화면을 점검받는다. 겹친 글자, RenderFlex 넘침, 잘리거나 화면 밖으로 나간 글자, 말줄임 처리된 글자를 보고하되 테스트를 실패시키지는 않는다. 발견이 있으면 콘솔에 테스트당 한 줄이 찍히고 전체 표는 `build/layout_audit/<이름>.md`와 브라우저로 여는 `<이름>.html`에 남는다. GitHub Actions에서는 해당 소스 줄 어노테이션과 잡 요약에 같은 내용이 뜬다.

```bash
# 한 화면의 점검 결과 보기
fvm flutter test test/features/mypage -r expanded

# warning(겹침·넘침·잘라냄·이탈)에서 실패시키기
fvm flutter test --dart-define=LAYOUT_AUDIT_STRICT=true

# 점검 끄기
LAYOUT_AUDIT=off fvm flutter test

# 라이브러리 자체 테스트
cd packages/layout_audit && fvm flutter test
```

위험이 큰 위젯은 `*_layout_test.dart`에서 `pumpAndAuditLayout`으로 화면 16종 × 글자 배율 × 긴 텍스트 조합을 돌린다. 발견 종류, 의도된 겹침을 무시하는 법, 한계는 `packages/layout_audit/README.md`에 있다.

### Git Hooks (Lefthook)

이 프로젝트는 [Lefthook](https://github.com/evilmartians/lefthook)으로 Git Hook을 관리합니다. 커밋/푸시 시 자동으로 품질 검사가 실행됩니다.

| Hook | 명령 | 설명 |
|------|------|------|
| `pre-commit` | `dart format` | staged 파일 포맷 검사 및 자동 수정 |
| `pre-commit` | `dart analyze` | 정적 분석(아키텍처 린트 포함) |
| `pre-push` | `flutter test` | 전체 테스트 |

> FVM이 설치되어 있으면 자동으로 `fvm` 경유, 없으면 시스템 Flutter/Dart를 사용합니다.

**설치:**

```bash
dart pub global activate lefthook_dart
lefthook install
```

**일시 비활성화** (긴급 커밋 시):

```bash
git commit --no-verify -m "hotfix: ..."
```

> `--no-verify`는 긴급 상황에서만 사용하세요. CI에서 동일한 검사가 다시 실행됩니다.

### 아키텍처 린트 실행

아키텍처 린트(`packages/momeet_lints`)는 analyzer 플러그인이라 `dart analyze`와 IDE에서 함께 돈다. `flutter analyze`는 플러그인 결과를 기다리지 않으므로 `dart analyze`를 쓴다.

```bash
fvm dart analyze --fatal-infos

# 규칙 자체의 테스트
cd packages/momeet_lints && fvm dart test
```

검출되는 규칙:

| 규칙 | 설명 |
|------|------|
| `auth_action_no_loading_state` | 액션 메서드에서 `AuthStatus.loading()` 사용 금지 |
| `no_manual_route_path` | `AppRoute.xxx.path`를 문자열로 결합하는 것 금지(`goNamed`/`pushNamed` 사용) |
| `max_widget_class_lines` | `lib/`의 위젯·State 클래스는 200줄 이하 |
| `max_build_lines` | 위젯·State의 `build`는 80줄 이하 |
| `max_file_lines` | `lib/` 파일은 400줄 이하 |
| `no_widget_helper_methods` | Widget을 돌려주는 메서드·getter·최상위 함수 대신 위젯 클래스 사용(`build`, `@override`, 추상 선언, 지역 함수·builder 콜백 제외) |
| `shared_ui_import_boundary` | `lib/shared/ui/`는 `features/`, Riverpod, go_router를 가져오지 않음 |
| `no_raw_flutter_overlays` | `lib/shared/ui/` 밖에서 Flutter의 `show…` 함수·메서드(시트·다이얼로그·알림·날짜·시각 고르기) 직접 호출 금지. `showApp…`을 쓰고, 없으면 `lib/shared/ui/`에 만든다 |
| `one_public_widget_per_file` | `lib/` 파일 하나에 공개 위젯 클래스는 하나 |
| `duplicate_widget_tree` | 한 파일 안에 같은 모양의 위젯 트리(노드 30개 이상)가 두 번 이상 나오면 위젯 클래스 하나로 모은다 |
| `no_hardcoded_colors` | `lib/shared/ui/theme/` 밖에서 Material 이름 색(`Colors.blue` 등) 금지(투명·흰·검정·회색 제외) |
| `unused_consumer_ref` | `ref`를 쓰지 않는 `ConsumerWidget`·`ConsumerState`는 `StatelessWidget`·`State`로 |
| `prefer_media_query_aspect` | `MediaQuery.of(context).size` 대신 `MediaQuery.sizeOf(context)` 같은 개별 접근자 |
| `prefer_when_or_null` | `loading`·`error`가 `null`만 돌려주는 `when`은 `whenOrNull(data: …)` |
| `require_widgetbook_use_case` | `lib/shared/ui/`·`lib/shared/widgets/`·`lib/features/<기능>/presentation/widgets/`의 공개 위젯에는 Widgetbook use case(아래 위젯 카탈로그 절) |
| `require_widgetbook_view` | 같은 폴더의 Consumer 위젯에는 옆 파일 `<위젯 파일 이름>_view.dart`에 `<위젯>View`(아래 위젯 카탈로그 절) |

> 한 줄만 예외로 둘 때는 `// ignore: momeet_lints/<규칙>`을 쓴다. 플러그인 코드를 바꾸면 IDE의 분석 서버를 재시작해야 반영된다.

### 위젯 카탈로그 (Widgetbook)

`widgetbook/`은 앱 위젯을 앱 테마·화면 크기·글자 배율·언어를 바꿔 가며 보는 카탈로그다. main에 push하면 `.github/workflows/widgetbook.yml`이 https://onprem-hipster-timer.github.io/frontend/widgetbook/ 에 배포한다. 같은 워크플로가 `site/`의 Storybook을 https://onprem-hipster-timer.github.io/frontend/storybook/ 에, 두 카탈로그로 안내하는 첫 화면(`.github/pages/index.html`)을 https://onprem-hipster-timer.github.io/frontend/ 에 함께 배포한다.

```bash
# 카탈로그가 앱 코드를 가져오므로 앱의 코드 생성을 먼저 한다
fvm dart run build_runner build --delete-conflicting-outputs

cd widgetbook
fvm flutter pub get
fvm dart run build_runner build   # lib/main.directories.g.dart
fvm flutter run -d chrome
```

`lib/shared/ui/`·`lib/shared/widgets/`·`lib/features/<기능>/presentation/widgets/` 아래(하위 폴더 포함)의 공개·비추상 위젯은 use case가 있어야 한다(InheritedWidget·Consumer 위젯 제외, `require_widgetbook_use_case`가 검사). use case는 `widgetbook/lib/<shared 또는 기능>/<같은 파일 이름>.dart`에 두고, 하위 폴더는 펼친다.

Provider를 읽는 위젯(Consumer 위젯)은 둘로 나눈다. 원래 이름의 위젯은 Provider 읽기와 요청·알림 같은 부수 효과만 맡고, 그리는 부분은 옆 파일 `<위젯 파일 이름>_view.dart`의 `<위젯>View`가 값과 콜백만 받아 그린다. `<위젯>View`는 Provider 파일을 가져오지 않고 `ref`를 쓰지 않으며, use case는 이 `<위젯>View`에 둔다. 불러오는 중·오류를 스스로 그리는 `<위젯>View`는 `AsyncValue`를 받는다. 입력 칸·체크처럼 화면 안에서만 쓰는 상태는 `<위젯>View`가, 요청에서 오는 상태(보내는 중 등)는 원래 위젯이 갖는다. `<위젯>View`가 쓰는 타입이 Provider 파일에 있으면 `domain/`으로 옮기고 Provider 파일에서 다시 내보낸다. `require_widgetbook_view`가 `<위젯>View`가 있는지 검사한다. 그리는 부분이 이미 use case가 있는 위젯들의 조립뿐이면 나누지 않고, 클래스 선언 바로 윗줄에 `// ignore: momeet_lints/require_widgetbook_view`를 둔다.

카탈로그는 기획·디자인이 화면 요소를 보고 판단하는 곳이기도 하다. use case는 사용자가 앱에서 만나는 모습대로 담는다.

use case 추가:

1. `widgetbook/lib/<shared 또는 기능>/<위젯 파일 이름>.dart`에 `@widgetbook.UseCase(name: …, type: <위젯>, path: '[모임]/추천 시간')`을 단 최상위 함수를 둔다. `path`의 `[…]`는 카탈로그의 분류, 그 뒤는 폴더다. `name`은 그 요소를 앱 화면의 말로 부르는 이름이고, knob의 `label`도 앱 화면의 말로 쓴다. use case가 하나인 위젯은 메뉴에 `name (클래스 이름)`으로 보인다.
2. 위젯 하나에 use case 하나를 두고, 판단에 필요한 상태(빈 상태·긴 글·오류·비활성·좁은 폭 등)는 `context.knobs`로 받는다. 앱에서 놓이는 폭과 바탕에 맞춰 담고, 눌러서 바뀌는 위젯은 use case 안에서 상태를 들어 반응하게 한다. 카탈로그는 공개 사이트라 예시 이름·문구는 실제 사람이 아닌 것으로, 날짜·시각은 고정 값으로 쓴다.
3. `widgetbook/`에서 `fvm dart run build_runner build`를 다시 돌린다. 생성 파일은 커밋하지 않는다.

카탈로그는 앱 이미지, 시간대 데이터, 화면 이동을 갖춘다(`widgetbook/lib/main.dart`). 앱 화면으로 가는 누르기는 어느 화면이 열리는지 알리는 안내 화면을 띄우고, 스스로 닫는 시트·확인 창은 다시 그린다. 앱이 `showApp…`으로 여는 시트·확인 창·고르기는 미리보기 안에서 고른 테마로 열리고, use case의 `SampleProviderScope` 값을 그대로 읽는다. use case 안에 라우터가 따로 필요하면 `PreviewRouter`(`widgetbook/lib/preview_router.dart`)를 쓴다. `MaterialApp.router`는 카탈로그 사이트의 주소를 바꾸므로 쓰지 않는다.

카탈로그 전체를 감싸는 `ProviderScope`는 없다. Provider를 읽는 자식이 있는 위젯은 use case에서 `SampleProviderScope(overrides: […])`(`widgetbook/lib/sample_provider_scope.dart`)로 감싸고, 그 트리가 읽는 Provider를 모두 고정 값으로 덮어쓴다. 덮어쓰지 않은 Provider를 읽으면 오류가 난다.

```bash
# 모든 use case를 360x800 화면에서 라이트·다크 모드로 그려 예외(넘침 포함)가 없는지 본다
cd widgetbook && fvm flutter test
```

루트 `pubspec.yaml`의 의존성을 바꾸면 `widgetbook/`에서도 `fvm flutter pub get`을 돌려 `widgetbook/pubspec.lock`을 함께 커밋한다. CI는 `--enforce-lockfile`로 받는다.

---

## 코딩 표준

### Dart 스타일

[Effective Dart](https://dart.dev/effective-dart) 가이드라인을 따르며, 다음 사항을 준수합니다:

- 줄 길이: 최대 80자 (Dart 기본)
- 공개 API에 타입 어노테이션 사용
- 모든 공개 클래스, 메서드, 프로퍼티에 `///` 문서 주석 작성
- `analysis_options.yaml` 린터 규칙 준수

### 아키텍처 원칙

1. **Feature-first**: 각 기능은 `lib/features/` 아래 독립 모듈
2. **Riverpod 상태 관리**: 모든 provider에 `@riverpod` 어노테이션 사용
3. **Freezed 모델**: `@freezed`로 불변 데이터 클래스 정의
4. **FVM 필수**: 모든 Flutter/Dart 명령어에 `fvm` 접두사 사용

### 파일 명명

| 유형               | 패턴 | 예시 |
|------------------|------|------|
| Page             | `lib/features/{feature}/presentation/pages/{name}_page.dart` | `calendar_page.dart` |
| Widget           | `lib/features/{feature}/presentation/widgets/{name}.dart` | `schedule_card.dart` |
| Provider         | `lib/features/{feature}/presentation/providers/{name}_provider.dart` | `calendar_providers.dart` |
| Model(REST)      | `lib/shared/api/rest/models/{name}.dart` | `schedule_read.dart` |
| API Client(REST) | `lib/shared/api/rest/{feature}/{feature}_client.dart` | `schedules_client.dart` |

### 생성 파일

- `*.freezed.dart`, `*.g.dart` 파일은 **절대 직접 수정하지 마세요**
- `build_runner`가 자동 재생성합니다

---

## 커밋 가이드라인

### 커밋 메시지 형식

Conventional Commit 형식을 따릅니다:

```
<type>(<scope>): <subject>

<body>

<footer>
```

### 타입

| 타입 | 설명 |
|------|------|
| `feat` | 새 기능 |
| `fix` | 버그 수정 |
| `docs` | 문서만 변경 |
| `style` | 코드 스타일 (포맷팅, 로직 변경 없음) |
| `refactor` | 버그 수정도 기능 추가도 아닌 코드 변경 |
| `test` | 테스트 추가 또는 수정 |
| `chore` | 빌드 프로세스, 의존성 등 |

### 예시

```
feat(calendar): 드래그 앤 드롭 일정 이동 구현

캘린더 주간 뷰에서 드래그 앤 드롭으로 일정 시간을 변경하는 기능 구현.

- DraggableEvent 위젯 추가
- DroppableTimeSlot 위젯 추가
- schedule_mutations provider 업데이트

Closes #42
```

### 커밋 원칙

1. **원자적 커밋**: 각 커밋은 하나의 논리적 변경
2. **빌드 가능**: 각 커밋에서 모든 테스트 통과
3. **설명적**: 제목은 무엇을, 본문은 왜를 설명
4. **이슈 참조**: Footer에 `Closes #N` 또는 `Fixes #N` 사용

---

## Pull Request 절차

### 제출 전 체크리스트

- [ ] 모든 테스트 통과 (`fvm flutter test`)
- [ ] 코드 분석·아키텍처 린트 통과 (`fvm dart analyze --fatal-infos`)
- [ ] 새 코드에 적절한 테스트 작성
- [ ] 코드 생성 정상 동작 (`fvm dart run build_runner build --delete-conflicting-outputs`)
- [ ] 필요시 문서 업데이트
- [ ] 커밋 메시지 가이드라인 준수
- [ ] 최신 `dev`에 리베이스

### PR 제목 형식

커밋 메시지 제목과 동일:

```
feat(timer): 일시정지/재개 기능 추가
fix(auth): Supabase 토큰 갱신 실패 처리
docs: macOS 설정 가이드 업데이트
```

### PR 설명

PR 템플릿을 사용하세요. 다음을 포함합니다:

1. **요약**: 이 PR이 하는 일
2. **관련 이슈**: 이슈 링크 (`Closes #N`)
3. **변경 사항**: 변경 내용 목록
4. **테스트 계획**: 검증 방법
5. **스크린샷**: UI 변경이 있는 경우

### PR 크기

- PR은 집중적이고 적절한 크기로 유지
- 큰 변경은 논리적으로 리뷰 가능한 단위로 분리
- PR이 너무 커지면 분리를 논의

---

## 리뷰 프로세스

### 리뷰어가 확인하는 것

1. **정확성**: 코드가 의도한 대로 동작하는가?
2. **테스트**: 엣지 케이스가 커버되었는가?
3. **아키텍처**: 프로젝트 패턴을 따르는가? (Riverpod, Freezed, feature-first)
4. **성능**: 불필요한 리빌드나 비용이 큰 연산이 있는가?
5. **UI/UX**: Material Design 가이드라인을 따르는가?

### 리뷰 대응

- 재리뷰 요청 전에 모든 코멘트 처리
- 동의하지 않으면 이유를 설명
- 처리 후 대화를 resolved로 표시

### 리뷰 타임라인

- 메인테이너는 3-5 영업일 내 초기 리뷰 제공 목표
- 복잡한 PR은 더 걸릴 수 있음
- 1주일 후 응답 없으면 PR에서 핑

---

## 도움 받기

- **질문**: [Discussion](https://github.com/onprem-hipster-timer/frontend/discussions) 열기
- **버그**: [Issue](https://github.com/onprem-hipster-timer/frontend/issues) 생성
- **보안**: [SECURITY.md](SECURITY.md) 참조

---

*좋은 코드는 좋은 리뷰에서 나옵니다. 기여해 주셔서 감사합니다.*
