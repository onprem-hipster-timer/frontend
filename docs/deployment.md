# 프로덕션 배포 가이드

프론트엔드 웹 애플리케이션의 프로덕션 배포 파이프라인에 대한 가이드입니다.

---

## 📋 목차

- [개요](#개요)
- [배포 구조를 선택한 이유](#배포-구조를-선택한-이유)
- [배포 흐름](#배포-흐름)
- [랜딩 미리보기 그림](#랜딩-미리보기-그림)
- [환경변수 관리](#환경변수-관리)
- [Vercel 설정](#vercel-설정)
- [GitHub 설정](#github-설정)
- [관련 파일](#관련-파일)

---

## 개요

GitHub Actions에서 Flutter 웹 빌드를 수행한 뒤, Vercel CLI로 정적 파일만 배포하는 구조입니다.
Vercel의 원격 빌드 시스템을 사용하지 않습니다.

| 항목 | 설명 |
|------|------|
| 빌드 환경 | GitHub Actions (ubuntu-latest) |
| 빌드 도구 | Flutter SDK (stable) |
| 호스팅 | Vercel (정적 배포) |
| 배포 트리거 | `main` 브랜치 push, 수동 실행 (`workflow_dispatch`) |

---

## 배포 구조를 선택한 이유

Vercel Hobby 플랜에서 GitHub Organization 레포를 사용할 때 다음 제한이 있습니다:

| 제한 | 설명 |
|------|------|
| Git 연동 차단 | Org 레포를 Vercel 대시보드에서 연결 불가 |
| 커밋 작성자 체크 | 계정 소유자 외의 커밋 작성자가 push하면 배포 차단 |
| 빌드 환경 | Vercel 빌드 서버에 Flutter SDK 미설치 |

이를 우회하기 위해 **GitHub Actions + Vercel CLI(`--prebuilt`)** 조합을 사용합니다:

- **CLI 배포**는 Git 연동 제한에 걸리지 않음
- **토큰 인증**이라 커밋 작성자 체크 무관
- **GitHub Actions**에서 Flutter SDK를 직접 설치하여 빌드

---

## 배포 흐름

```
checkout
  → flutter pub get
  → .env 생성 (GitHub vars)
  → build_runner (코드 생성)
  → 계정 화면 설정 적용 (AUTH_PUBLIC_URL·API_BASE_URL → vercel.json, 사이트 빌드. TURNSTILE_SITE_KEY → 사이트 빌드)
  → tool/build_web.sh --no-pub --wasm --release (앱 빌드 + 웹 페이지 빌드를 build/web에 합침)
  → 랜딩 미리보기 그림 찍기 (build/web/landing/previews/)
  → vercel pull (프로젝트 설정)
  → vercel build --prod (build/web → .vercel/output/static/)
  → vercel deploy --prebuilt --prod (결과물만 업로드)
```

!!! note "vercel build의 역할"
    `vercel.json`에서 `buildCommand: null`로 설정되어 있으므로, `vercel build`는 빌드를 실행하지 않습니다.
    `outputDirectory`에 지정된 `build/web`을 `.vercel/output/static/`으로 복사하는 역할만 합니다.

---

## 웹 페이지와 앱 빌드

랜딩(`/`)·체험하기(`/demo`)·모임 소개(`/meet`)·타이머 안내(`/timer`)·AI 비서 연결 안내(`/mcp`)·약관과 방침(`/privacy`·`/terms`·`/trust`)·계정 화면(`/account/…`)은 `site/`의 SvelteKit 프로젝트가 정적 HTML로 만듭니다. `web/`에는 앱(Flutter)이 쓰는 파일만 있습니다.

`tool/build_web.sh`가 `flutter build web`으로 `build/web`을 만든 뒤 `site/`를 빌드해 그 결과(`site/build/`)를 `build/web`에 덮어씁니다. 인자는 `flutter build web`에 그대로 넘기고, `fvm`이 있으면 `fvm flutter`로 빌드합니다.

```bash
tool/build_web.sh --release
```

- `index.html`은 `site/`의 랜딩이 `web/index.html`을 덮어씁니다. 랜딩과 체험하기 페이지는 `flutter_bootstrap.js`로 앱을 `#flutter-host`에 띄웁니다.
- `web/index.html`은 `flutter run`과 `flutter build web`이 쓰는 앱만의 페이지입니다. `flutter run`에서는 랜딩(`/#/landing`)이 빈 화면입니다.
- 앱과 같은 페이지에서 도는 스크립트(`site/static/landing/*.js`)는 빌드를 거치지 않고 같은 경로로 나갑니다.
- 계정 화면은 빌드할 때 환경 변수 `AUTH_PUBLIC_URL`(auth의 외부 주소), `API_BASE_URL`(로그인 화면의 게스트 참여가 부르는 backend), `TURNSTILE_SITE_KEY`를 읽습니다. 주소가 없으면 기본 주소(`https://auth.momeet.date`, `https://api.momeet.date`)가 들어갑니다(`site/README.md`의 계정 화면).
- 계정 화면의 시작 스크립트는 페이지 안이 아니라 `account/<화면>.start.js` 파일에 있습니다. 계정 화면의 `Content-Security-Policy`가 인라인 스크립트를 허용하지 않기 때문입니다.

---

## 랜딩 미리보기 그림

랜딩 기능 소개 카드와 모임 소개의 그림(`/landing/previews/*.webp`)은 저장소에 두지 않습니다. 배포할 때 방금 빌드한 앱의 미리보기 화면을 찍어 `build/web/landing/previews/`에 씁니다.

- 무엇을 어떤 크기로 찍을지는 합친 빌드 폴더 맨 위 `*.html`(지금은 `index.html`·`meet.html`, 소스는 `site/src/routes/(landing)/+page.svelte`·`meet/+page.svelte`)의 `data-preview` 요소(`<img>`, `<picture>`의 `<source>`)가 정합니다. 값은 미리보기 종류(`calendar`·`todo`·`timer`·`meeting`), `width`·`height`는 찍는 화면 크기(3배 해상도로 찍음), `src`(`<source>`는 `srcset`)는 쓸 파일 경로입니다. 칸을 더하거나 크기를 바꿀 때는 이 요소만 고칩니다. 여러 페이지에 같은 경로의 그림이 있으면 한 번만 찍으므로, 종류와 크기가 페이지마다 같아야 합니다(다르면 두 페이지를 밝힌 오류로 실패합니다).
- `tool/landing_previews/capture.mjs`가 빌드 폴더를 `127.0.0.1`에서 내보내고, 칸마다 헤드리스 Chrome으로 앱의 미리보기 화면 `/#/demo/preview?kind=<종류>`를 엽니다. 화면이 `window.__momeet.previewReady`로 준비를 알리면 WebP로 찍습니다.
- 한 칸이라도 찍지 못하면 그 칸을 밝힌 오류와 함께 실패로 끝나고, 워크플로우는 배포 전에 멈춥니다.
- Node 22와 Chrome이 필요합니다. 배포에서는 `actions/setup-node`로 Node 22를 두고 러너의 `/usr/bin/google-chrome`을 `CHROME_PATH`로 넘깁니다. Chrome 경로는 `CHROME_PATH` 또는 `PUPPETEER_EXECUTABLE_PATH`로 주고, 주지 않으면 `PATH`에서 `google-chrome`·`chromium-browser`·`chromium`을 찾습니다. 의존성은 `puppeteer-core` 하나이고 `tool/landing_previews/package-lock.json`으로 고정합니다.

### 로컬에서 찍기

`flutter run`이나 찍지 않은 빌드에서는 그림 파일이 없으므로 카드에 그림 없이 글만 보입니다. 빌드한 랜딩을 그림과 함께 보려면 `tool/build_web.sh` 뒤에 먼저 의존성을 받습니다.

```bash
(cd tool/landing_previews && npm ci)
```

Node 22와 Chrome이 있는 곳에서는 바로 찍습니다.

```bash
node tool/landing_previews/capture.mjs build/web
```

Chrome이 없으면 Chromium과 Node가 든 이미지로 찍을 수 있습니다.

```bash
docker run --rm -u $(id -u):$(id -g) -e CHROME_PATH=/usr/bin/chromium-browser \
  -v "$PWD/tool/landing_previews":/tool:ro -v "$PWD/build/web":/build \
  --entrypoint node zenika/alpine-chrome:with-puppeteer /tool/capture.mjs /build
```

---

## 환경변수 관리

### 현재 구조

`assets/.env`는 CI 빌드 시 GitHub vars로부터 생성됩니다.

| 변수 | 용도 | 공개 여부 |
|------|------|-----------|
| `API_BASE_URL` | 백엔드 API 서버 URL | 클라이언트 공개 값 |
| `AUTH_URL` | 인증 서버 주소(끝에 `/` 없이). 인증 서버의 `AUTH_PUBLIC_URL`과 같다 | 클라이언트 공개 값 |
| `OAUTH_CLIENT_ID` | 인증 서버에 등록한 이 앱의 `client_id` | 클라이언트 공개 값 |
| `OAUTH_AUDIENCE` | 인가 요청의 `audience`. backend의 `OIDC_AUDIENCE`와 같은 값 | 클라이언트 공개 값 |
| `REALTIME_BACKEND` | 타이머 실시간 소켓 모드. backend의 `REALTIME_BACKEND`와 같은 값을 넣는다. `inprocess`(기본): `/v1/ws/timers`, `cloudflare`: `/realtime/ws` | 클라이언트 공개 값 |
| `TURNSTILE_SITE_KEY` | 게스트가 약관에 다시 동의하거나 게스트 계정을 지울 때 띄우는 Cloudflare Turnstile 위젯의 사이트 키. 비우면 두 기능을 두지 않는다 | 클라이언트 공개 값 |

로컬에서는 `assets/.env.example`을 `assets/.env`로 복사해 쓴다. 예시의 `TURNSTILE_SITE_KEY`는 Cloudflare의 테스트 사이트 키(늘 통과)이고, backend의 테스트 비밀 키(`TURNSTILE_SECRET_KEY=1x0000000000000000000000000000000AA`)와 함께 쓴다.

Turnstile 위젯에는 쿠키를 쓰는 설정(사전 승인, pre-clearance)을 켜지 않는다. 앱은 쿠키 없이 토큰만 보낸다.

### 로그인 연결

앱은 인증 서버의 인가 코드 Flow(PKCE)로 로그인한다. 로그인·회원 가입·비밀번호 찾기·게스트 참여 화면은 인증 서버가 보내는 웹 페이지에 있고, 앱에는 없다. 연결 방법은 auth 저장소의 `docs/integrate/client.md`에 있다.

인증 서버에 이 앱을 클라이언트로 등록할 때 다음 값을 쓴다.

| 항목 | 값 |
| --- | --- |
| `redirect_uri` | `<앱 주소>/oauth/callback` (예: `https://mo.momeet.date/oauth/callback`) |
| `post_logout_redirect_uri` | `redirect_uri`와 같은 주소 |
| 인증 방식 | 공개 클라이언트(`token_endpoint_auth_method`가 `none`) |
| `scope` | `openid offline_access` |
| `audience` | `OAUTH_AUDIENCE`와 같은 값 |

앱이 보내는 인가 요청에는 언제나 `prompt=login`이 붙는다. 인증 서버가 기억한 로그인 대신 로그인 화면에서 계정을 정한다.

앱은 로그인 화면의 세션(Kratos)에 요청하지 않는다. 로그아웃은 리프레시 토큰 폐기와 인증 서버의 로그아웃 엔드포인트(`/oauth2/sessions/logout`) 이동이고, 로그인 화면의 세션은 인증 서버가 함께 끝낸다. 이 브라우저에 세션이 남은 채 인가 요청이 오면 로그인 화면이 그 세션을 끝내고 새로 로그인하게 한다(`site/README.md`).

인증 서버의 `CORS_ALLOWED_ORIGINS`에 앱 주소(예: `https://mo.momeet.date`)를 넣는다. 앱이 토큰 요청을 브라우저에서 보내기 때문이다.

토큰은 브라우저의 보안 저장소(`localStorage`의 `FlutterSecureStorage.momeet.oauth_tokens`, 암호화)에 두고, 로그인·로그아웃 요청(state·code_verifier)은 탭의 `sessionStorage`에 둔다. 웹 페이지는 토큰 키가 있는지로 첫 화면을 정한다(`site/static/landing/state.js`).

웹이 아닌 빌드(Android, iOS)에서는 아직 로그인할 수 없다. 로그인 화면은 웹에서 로그인하라고 안내한다.

### 레포에 커밋하지 않는 이유

현재 `.env`에는 공개 값만 있지만, 레포에 커밋하지 않습니다.
향후 네이티브(Android/iOS) 빌드 파이프라인이 추가될 때 시크릿 주입이 필요할 수 있으며,
동일한 패턴(CI에서 주입)을 유지하기 위함입니다.

| 구분 | 값 유형 | GitHub 저장 위치 |
|------|---------|------------------|
| 웹 빌드 | 공개 값 | `vars` (Variables) |
| 네이티브 빌드 (향후) | 비밀 값 | `secrets` (Secrets) |

---

## Vercel 설정

### vercel.json

```json
{
  "buildCommand": null,
  "outputDirectory": "build/web",
  "framework": null,
  "installCommand": null
}
```

| 필드 | 값 | 설명 |
|------|----|------|
| `buildCommand` | `null` | Vercel 원격 빌드 비활성화 |
| `outputDirectory` | `build/web` | Flutter 웹 빌드 출력 경로 |
| `framework` | `null` | 프레임워크 자동 감지 비활성화 |
| `installCommand` | `null` | 패키지 설치 비활성화 |

### 라우팅

`/privacy`·`/terms`·`/trust`(개인정보 보호 조치 안내)·`/meet`(모임 소개)·`/timer`(집중 타이머 안내)·`/mcp`(AI 비서 연결 안내)·`/demo`(체험하기)는 `site/`가 만든 정적 페이지 `privacy.html`·`terms.html`·`trust.html`·`meet.html`·`timer.html`·`mcp.html`·`demo.html`로 보냅니다.
`demo.html`은 랜딩 없이 체험하기의 제목·설명과 앱을 담은 페이지이고, `site/static/landing/kratos-paths.js`가 주소를 `/#/demo`로 바꿔
체험하기 화면을 바로 엽니다. 랜딩과 체험하기 페이지는 `<base href="/">`를 적습니다.
계정 화면 `/account/login`·`/account/registration`·`/account/verification`·`/account/recovery`·`/account/settings`·`/account/consent`·`/account/error`·`/account/two-factor`·`/account/connected-apps`는 `account/<화면>.html`로 보냅니다. 이 페이지들은 `noindex`를 적어 검색 결과에 넣지 않습니다.
그 밖의 경로는 SPA(Single Page Application) 라우팅을 위해 파일이 없으면 `index.html`로 폴백합니다.
`index.html`의 canonical은 `https://mo.momeet.date/`이므로, `index.html`로 응답하는 앱 경로(`/login`, `/meetings/<모임 번호>`, 없는 경로 등)는 검색 엔진에 랜딩과 같은 주소로 잡힙니다.
로그인 콜백 `/oauth/callback?code=…&state=…`도 `index.html`로 응답하고, `site/static/landing/kratos-paths.js`가 주소를 `/#/oauth/callback?…`로 바꿔 앱을 띄웁니다. 앱은 첫 화면을 그리기 전에 로그인을 마치고 주소를 돌아갈 화면으로 바꿉니다.
인증 서버에서 로그아웃을 마친 브라우저도 `/oauth/callback?state=…`로 돌아옵니다. 앱은 로그아웃한 채로 로그아웃하기 전 화면을 엽니다(로그인해야 보이는 화면이었으면 첫 화면).
검색 엔진용 `sitemap.xml`은 사이트 빌드가 빌드한 페이지를 훑어 만듭니다(`svelte-sitemap`, `site/vite.config.ts`). 공개 페이지를 더하면 따로 적지 않아도 들어가고, 계정 화면(`account/`)은 빠집니다. `robots.txt`는 `site/static/`에 있는 파일 그대로 내보냅니다.
`index.html`·`meet.html`·`demo.html`·`timer.html`·`mcp.html`의 `<head>`에 있는 구조화 데이터(`application/ld+json`, 소스는 각 `+page.svelte`의 `jsonLd`)는 그 페이지의 제목·설명과 같은 글을 쓰므로, 제목이나 설명을 고치면 함께 고칩니다. 자주 묻는 질문(`FAQPage`)도 화면에 보이는 질문·답과 같은 글입니다.
앱의 해시 라우트로 쓴 모임 소개(`/#/meet`, 끝의 `/`·쿼리 포함)는 `site/static/landing/kratos-paths.js`가 앱이 뜨기 전이나 주소의
해시가 바뀔 때 `/meet`(쿼리 그대로)로 바꿉니다.
`flutter_service_worker.js`와 푸시 알림을 띄우는 서비스 워커 `push-sw.js`(소스는 `web/push-sw.js`)는 캐시 무효화를 위해 `Cache-Control: no-cache`로 설정합니다.

### 보안 헤더

`routes`의 첫 항목(`"src": "/(.*)"`, `"continue": true`)이 모든 응답에 다음 헤더를 붙입니다.

| 헤더 | 값 |
|------|----|
| `X-Content-Type-Options` | `nosniff` |
| `Referrer-Policy` | `strict-origin-when-cross-origin`. 다른 출처로는 origin만 보내므로 경로·쿼리(일회용 코드 등)가 나가지 않는다 |
| `X-Frame-Options` | `DENY` |

둘째 항목(`"src": "/account/(?!two-factor/?$)(.*)"`)과 셋째 항목(`"src": "/account/two-factor/?"`)은 계정 화면과 그 시작 스크립트에만 `Content-Security-Policy`를 붙입니다. 두 정책은 `img-src`만 다릅니다. 2차 인증 화면(`/account/two-factor`)은 auth가 `data:` 주소로 주는 인증 앱 QR 코드를 보여야 해서 `data:` 그림을 더 받습니다.

| 지시문 | 값 |
|--------|----|
| `default-src` | `'none'` |
| `script-src` | `'self'`, `https://challenges.cloudflare.com`(Turnstile 위젯) |
| `style-src` | `'self'`와 계정 화면의 인라인 `style` 속성 두 개의 해시(`'unsafe-hashes'`) |
| `font-src` | `'self'` |
| `img-src` | `'self'`. 2차 인증 화면만 `'self' data:` |
| `connect-src` | auth 주소와 backend 주소. 기본값 `https://auth.momeet.date`, `https://api.momeet.date`이고 저장소 변수 `AUTH_PUBLIC_URL`, `API_BASE_URL`로 바꾼다 |
| `frame-src` | `https://challenges.cloudflare.com`(Turnstile 위젯) |
| `base-uri`, `form-action`, `frame-ancestors` | `'none'` |

`site/`의 `pnpm build`가 이 규칙이 계정 화면 주소에만 맞고, `connect-src`가 빌드한 계정 화면의 auth·backend 주소와 같은지 확인합니다.

Flutter 로더는 `web/flutter_bootstrap.js` 템플릿에 있습니다.

---

## GitHub 설정

### 필요한 Secrets

| Secret | 용도 |
|--------|------|
| `VERCEL_TOKEN` | Vercel CLI 인증 토큰 |
| `VERCEL_ORG_ID` | Vercel Organization ID |
| `VERCEL_PROJECT_ID` | Vercel Project ID |

### 필요한 Variables

| Variable | 용도 |
|----------|------|
| `API_BASE_URL` | 백엔드 API 서버 URL. 계정 화면의 게스트 참여도 이 주소를 부른다. 기본 주소 `https://api.momeet.date`와 다르면 빌드 전에 `vercel.json`의 `Content-Security-Policy` 주소도 바꾼다 |
| `AUTH_URL` | 앱이 OAuth 요청을 보내는 인증 서버 주소. 계정 화면의 `AUTH_PUBLIC_URL`과 같은 주소를 넣는다(끝에 `/` 없이) |
| `OAUTH_CLIENT_ID` | 인증 서버에 등록한 앱의 `client_id` |
| `OAUTH_AUDIENCE` | 인가 요청의 `audience` (backend의 `OIDC_AUDIENCE`) |
| `REALTIME_BACKEND` | 타이머 실시간 소켓 모드 (`inprocess` 또는 `cloudflare`, 비우면 `inprocess`) |
| `TURNSTILE_SITE_KEY` | Cloudflare Turnstile 사이트 키. 계정 화면의 게스트 참여와 2차 인증 제출, 앱의 게스트 다시 동의·계정 삭제에 쓴다. 빈 값이면 게스트 기능을 두지 않고, 2차 인증 제출은 토큰 없이 보낸다 |
| `SITE_URL` | 사이트 주소 (끝에 `/` 없이, 예: `https://example.com`). 소스에 적힌 기본 주소는 `https://mo.momeet.date`이고, 다른 값이면 빌드한 `index.html`·`meet.html`·`demo.html`·`timer.html`·`mcp.html`·`sitemap.xml`·`robots.txt`의 주소와 `twitter:domain`을 이 값으로 바꾼다. 비우면 기본 주소 그대로다 |
| `AUTH_PUBLIC_URL` | 계정 화면이 요청하는 auth 주소 (끝에 `/` 없이, 예: `https://auth.example.com`). 소스에 적힌 기본 주소는 `https://auth.momeet.date`이고, 다른 값이면 빌드 전에 `vercel.json`의 `Content-Security-Policy` 주소를 이 값으로 바꾸고 사이트를 이 값으로 빌드한다. 비우면 기본 주소 그대로다 |
| `NAVER_SITE_VERIFICATION` | 네이버 서치어드바이저 HTML 파일 확인의 파일 이름 (확장자 없이, 예: `naver0123abcd`). 값이 있으면 사이트 루트에 `<값>.html`을 만든다. 비우면 만들지 않는다 |

!!! tip "환경변수 변경 시 재배포"
    GitHub vars를 변경해도 자동으로 재배포되지 않습니다.
    vars 변경 후 Actions 탭에서 **Deploy Production** 워크플로우를 수동 실행(`workflow_dispatch`)하세요.

---

## 관련 파일

| 파일 | 설명 |
|------|------|
| `.github/workflows/deploy-production.yml` | 프로덕션 배포 워크플로우 |
| `vercel.json` | Vercel 프로젝트 설정 |
| `.github/workflows/test.yml` | CI (린트, 테스트) 워크플로우 |
| `tool/build_web.sh` | 앱 빌드와 웹 페이지 빌드를 `build/web`에 합치는 스크립트 |
| `site/` | 웹 페이지(SvelteKit). 사용법은 `site/README.md` |
| `tool/landing_previews/capture.mjs` | 랜딩 미리보기 그림을 찍는 스크립트 |
| `tool/landing_previews/package.json`, `package-lock.json` | 스크립트 의존성(`puppeteer-core`) |
| `site/src/routes/(landing)/+page.svelte`, `meet/+page.svelte` | 미리보기 칸(`data-preview`)과 그 크기·파일 경로 |
