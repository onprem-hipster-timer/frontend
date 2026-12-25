# site

모모밋의 웹 페이지(SvelteKit). 모든 페이지를 빌드 때 정적 HTML로 만든다(`adapter-static`).

## 페이지

| 주소                           | 소스                                      | 하는 일                         |
| ------------------------------ | ----------------------------------------- | ------------------------------- |
| `/`                            | `src/routes/(landing)/+page.svelte`       | 랜딩. 앱(Flutter)을 함께 띄운다 |
| `/demo`                        | `src/routes/(landing)/demo/+page.svelte`  | 체험하기. 앱을 띄운다           |
| `/meet`                        | `src/routes/(landing)/meet/+page.svelte`  | 모임 소개                       |
| `/timer`                       | `src/routes/(landing)/timer/+page.svelte` | 집중 타이머 안내                |
| `/mcp`                         | `src/routes/(landing)/mcp/+page.svelte`   | AI 비서 연결 안내               |
| `/privacy`, `/terms`, `/trust` | `src/routes/[doc]/+page.svelte`           | Gist의 마크다운을 불러와 그린다 |
| `/account/…`                   | `src/routes/account/`                     | 계정 화면(아래 표)              |

- `(landing)`의 페이지는 SvelteKit 클라이언트를 싣지 않는다(`csr = false`). 앱이 같은 페이지에서 주소와 방문 기록을 다루기 때문이다.
- 이 페이지들의 동작은 `static/landing/*.js`가 맡는다. 앱도 이 스크립트가 둔 `window.__momeet`, `window.__momeetAnalytics`를 쓴다.
- `static/`의 파일은 같은 경로로 그대로 내보낸다. prettier·eslint·oxlint는 `static/`을 검사하지 않는다.
- 약관·방침·보호 조치 안내의 Gist 번호는 `src/lib/legal/documents.ts`에 있다.
- 스타일은 `src/lib/landing/style.css`, `src/lib/landing/meet.css`, `src/lib/legal/legal.css`다. `/meet`, `/timer`, `/mcp`의 `body`에는 `src/hooks.server.ts`가 `meet-page` 클래스를 붙인다.
- Tailwind(`src/routes/layout.css`)는 Storybook, shadcn 컴포넌트, 계정 화면에만 쓴다. 랜딩·약관 페이지에는 싣지 않는다.
- 랜딩·모임 소개의 미리보기 그림(`/landing/previews/`)은 배포 때 찍는다(`../docs/deployment.md`).
- 랜딩과 체험하기가 링크하는 `/manifest.json`은 앱의 `../web/manifest.json`을 그대로 내보낸다(`src/routes/manifest.json/+server.ts`).

## 페이지 섹션

랜딩·모임 소개·타이머 안내는 `src/lib/components`의 섹션 컴포넌트에 글과 링크만 넘겨 만든다. 같은 종류의 새 페이지도 이 섹션을 차례로 놓아 만든다.

| 컴포넌트      | 섹션                                     | 넘기는 것                                                         |
| ------------- | ---------------------------------------- | ----------------------------------------------------------------- |
| `PageHero`    | 첫 화면(`h1`)                            | 배지, 제목(`title`), 설명, 버튼(`actions`), 오른쪽 그림(`figure`) |
| `HowItWorks`  | 쓰는 순서(번호 붙은 단계)                | 제목, 단계(`steps`)                                               |
| `CardSection` | 이름표와 제목이 있는 카드 묶음(`.bento`) | 이름표, 제목(`title`), 카드를 담은 칸                             |
| `FeatureCard` | 카드 하나                                | 제목, 글, 아이콘이나 그림(`media`), 미리보기·링크, 넓은 카드      |
| `FaqSection`  | 자주 묻는 질문                           | 질문과 답(`items`)                                                |
| `CtaBand`     | 페이지 끝의 시작하기 띠                  | 제목, 글(`text`), 버튼(`action`), 마스코트                        |

- 섹션 제목은 `h2`, 카드와 단계의 제목은 `h3`다. 페이지마다 `h1`은 `PageHero` 하나다.
- 카드를 담는 칸은 둘씩 놓는 `.bento-grid`(넓은 카드는 `wide`)와 한 줄에 셋씩 놓는 `.bento-row`다.
- 첫 화면의 첫 버튼은 `.btn-primary`, 다음은 `.btn-ghost`다.
- 섹션의 스타일은 `src/lib/landing/style.css`에 있어 어느 페이지에서나 같다.
- 카드와 단계는 랜딩(`#landing`)에서만 스크롤하면 하나씩 나타난다(`static/landing/script.js`). 다른 페이지에서는 처음부터 보인다.
- 페이지의 h1·구조화 데이터·주 동작·섹션 순서는 `src/routes/(landing)/pages.test.ts`가 확인한다.

## 계정 화면

auth(Kratos, Hydra)가 로그인 중에 브라우저를 보내는 화면이다. 요구 사항은 auth 저장소의 `docs/integrate/screens/`에 있다. 화면은 쿠키로 auth와만 주고받고 토큰을 다루지 않는다.

| 주소                      | auth 설정                    | 화면                           |
| ------------------------- | ---------------------------- | ------------------------------ |
| `/account/login`          | `KRATOS_LOGIN_UI_URL`        | 로그인                         |
| `/account/registration`   | `KRATOS_REGISTRATION_UI_URL` | 회원가입                       |
| `/account/verification`   | `KRATOS_VERIFICATION_UI_URL` | 이메일 인증                    |
| `/account/recovery`       | `KRATOS_RECOVERY_UI_URL`     | 비밀번호 재설정                |
| `/account/settings`       | `KRATOS_SETTINGS_UI_URL`     | 비밀번호 변경                  |
| `/account/consent`        | `CONSENT_UI_URL`             | 클라이언트 승인, 로그아웃 승인 |
| `/account/error`          | `KRATOS_ERROR_UI_URL`        | 인증 오류                      |
| `/account/two-factor`     | 없음                         | 2차 인증                       |
| `/account/connected-apps` | 없음                         | 연결된 앱                      |

- 화면은 `src/lib/components/*Screen.svelte`, auth 요청과 응답 처리는 `src/lib/account/`에 있다.
- `/account/login`을 `login_challenge`와 `flow` 없이 열면 앱의 `/#/login`으로 주소를 바꾼다. 로그인은 앱이 시작한다.
- 로그인·게스트 로그인 제출과 클라이언트 승인을 마치고 auth가 준 주소로 갈 때는 `location.replace`를 쓴다. 쓴 화면은 방문 기록에 남지 않는다. Google로 가거나 계정 화면 사이를 오갈 때는 `location.assign`을 쓴다.
- auth의 `CORS_ALLOWED_ORIGINS`에 이 사이트의 출처를 넣는다.
- 계정 화면의 `Content-Security-Policy`는 배포한 사이트가 응답 헤더로 붙인다(`../vercel.json`의 `/account/(.*)` 규칙). 요청은 `AUTH_PUBLIC_URL`과 `API_BASE_URL`로만 보내고, 스크립트·스타일·글꼴·그림은 이 사이트에서만 받으며(Turnstile 위젯의 스크립트와 프레임만 `https://challenges.cloudflare.com`, 2차 인증 화면의 인증 앱 QR 코드만 `data:` 그림), 다른 사이트의 프레임 안에 표시되지 않는다. 인라인 스크립트는 허용하지 않고, 인라인 `style` 속성은 해시로 지정한 것만 허용한다. 다른 페이지에는 붙이지 않는다.
- 그래서 `pnpm build`는 계정 화면에서 SvelteKit이 넣는 시작 스크립트를 `build/account/<화면>.start.js`로 옮긴다(`tools/account-start.ts`). 개발 서버(`pnpm dev`)와 로컬에서는 이 헤더가 없고 시작 스크립트도 페이지 안에 있다.
- 계정 화면에는 `<meta name="robots" content="noindex" />`가 들어간다(`src/routes/account/+layout.svelte`).
- `pnpm build`는 빌드 뒤 `tools/build-output.test.ts`로 위 내용과 `vercel.json`의 헤더 규칙을 확인한다. 헤더의 `connect-src`는 빌드할 때의 `AUTH_PUBLIC_URL`, `API_BASE_URL`과 같아야 하고, 인라인 `style` 속성의 해시는 계정 화면에 있는 것과 맞아야 한다. SvelteKit을 올린 뒤 이 확인이 실패하면 시작 스크립트나 `style` 속성이 바뀐 것이다.

인가 요청(`login_challenge`)을 잇는 로그인 플로우를 만들 때 이 브라우저에 Kratos 세션이 남아 있으면 Kratos는 그 계정을 다시 확인하는 플로우(`refresh: true`)를 준다. 로그인·회원가입 화면은 이 플로우를 그리지 않고 세션을 끝낸 뒤 같은 `login_challenge`로 새 플로우를 만든다(`src/lib/account/steps.ts`의 `loadOAuthLoginFlow`). 세션을 끝내지 못하면 받은 플로우로 계속한다. 비밀번호 재설정·변경 화면은 지금 세션을 그대로 쓴다.

메일의 인증·복구 링크에는 `flow`만 실릴 수 있다. 같은 탭에서 앱의 OAuth 요청이 진행 중이면 저장한 `login_challenge`를 10분 안에서 복원한다. 이어 갈 요청이 없으면 로그인 링크는 `/#/login`에서 앱의 PKCE 로그인을 새로 시작한다. 인가 요청 없이 auth 로그인만 끝난 화면에는 “모두모두 모여라!”와 “모모밋 이용하러 가기 →” 버튼을 두어 앱 로그인을 이어 갈 수 있게 한다. 앱으로 가는 링크는 `data-sveltekit-reload`로 문서를 다시 불러와 Flutter의 시작 스크립트를 실행한다.

### Google 로그인

auth의 Kratos가 Google을 켜면 로그인 플로우에 Google 버튼(`oidc` 묶음의 `provider`가 `google`)이 생기고, 로그인·회원가입 화면이 'Google 계정으로 계속하기'를 보인다. 플로우를 받는 동안은 같은 자리에 막힌 버튼을 둔다. 버튼은 기존 앱의 모양과 문구를 유지하며, 저장소의 로고(`../assets/google_g_logo.webp`)와 글꼴(`../assets/fonts/GoogleSans-Medium.ttf`)을 쓴다.

- 누르면 `login_challenge`로 만든 로그인 플로우에 `{"method":"oidc","provider":"google"}`를 내고, Kratos가 422로 준 Google 주소로 간다. 회원가입 화면도 로그인 플로우로 시작한다(처음 쓰는 Google 계정이면 Kratos가 가입으로 잇는다). 가입 플로우는 `login_challenge` 없이 만든다.
- Google에서 돌아오면 Kratos가 인가 요청을 이어 간다. Google의 이메일로 이미 가입한 계정이 있으면 Kratos가 로그인 화면에 `flow`만 붙여 보내고(메시지 1010016), 화면은 그 계정의 비밀번호를 받아 로그인하면서 Google을 연결한다.

### 게스트 참여

앱이 게스트를 받는 모임에서 로그인을 시작하면 인가 요청 주소에 `guest_meeting=<모임 id>`를 붙인다. 로그인 화면은 로그인 플로우의 `oauth2_login_request.request_url`에서 이 값을 읽고, 값이 하나뿐인 UUID이고 `TURNSTILE_SITE_KEY`가 있을 때만 '게스트로 참여'를 둔다. 화면 주소의 값은 쓰지 않는다.

- 순서는 앱과 같다. 닉네임 칸을 벗어나면 `POST {API_BASE_URL}/v1/guests/lookup`으로 찾고, 들어갈 때 처음 쓰는 닉네임이면 `POST {API_BASE_URL}/v1/guests`로 만든 뒤 받은 handle과 비밀번호로 회원과 같은 로그인 플로우에 낸다.
- 세 요청에는 Cloudflare Turnstile 위젯의 새 토큰을 하나씩 `X-Turnstile-Token` 헤더로 싣는다(`src/lib/account/turnstile.svelte.ts`의 `send`). 회원 로그인 제출에는 싣지 않는다. 위젯 설정은 앱(`../lib/core/turnstile/turnstile_web.dart`)과 같다.
- 약관 동의는 받지 않는다. 앱이 로그인한 뒤 `GET /v1/guests/me/consent`로 받는다.
- backend의 `CORS_ALLOWED_ORIGINS`에도 이 사이트의 출처를 넣는다.

### 2차 인증

2차 인증은 인증 앱의 6자리 코드(Kratos `totp`)와 복구 코드(Kratos `lookup_secret`)다. 묻는 시점은 Kratos가 정한다. 등록한 계정은 로그인할 때마다 묻고, 등록하지 않은 계정에는 묻지 않는다.

- 비밀번호를 마치면 Kratos가 2차 인증 플로우(`requested_aal`이 `aal2`)를 만들어 로그인 화면으로 보낸다. 로그인 화면은 비밀번호 칸 대신 인증 앱 코드 칸을 두고, '복구 코드로 로그인'으로 복구 코드 칸으로 바꾼다. 인증 앱 없이 복구 코드만 남은 계정은 복구 코드 칸만 보인다.
- 복구 코드는 한 번씩만 쓸 수 있다. 복구 코드로 로그인한 세션도 2차 인증을 마친 세션이다. 휴대폰을 잃어버렸으면 복구 코드로 로그인한 뒤 2차 인증 화면의 '새 기기에 등록'으로 인증 앱을 다시 등록한다.
- 2차 인증을 요구하는 로그인 플로우에 인증 앱 코드 칸과 복구 코드 칸이 모두 없으면(등록하지 않은 계정) 로그인 화면은 `/account/two-factor`로 보낸다.
- 2차 인증 제출(로그인의 코드, 인증 앱 등록·지우기, 복구 코드 만들기·확인·지우기)에는 Turnstile 위젯의 새 토큰을 하나씩 `X-Turnstile-Token` 헤더로 싣는다. `TURNSTILE_SITE_KEY`가 빈 값이면 토큰 없이 보낸다. auth가 확인에 실패하면 `verification_failed`, 확인할 수 없으면 `verification_unavailable`로 답한다.

`/account/two-factor`는 설정 플로우로 인증 앱을 등록(QR 코드, 직접 입력할 키, 코드 확인)하고 복구 코드를 한 번 보인다. 등록한 계정에는 새 기기 등록, 새 복구 코드 받기, 2차 인증 끄기를 둔다.

| 주소에 붙는 값 | 내용                                                                                                                                                                           |
| -------------- | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| `return_to`    | 돌아갈 주소. 설정 플로우를 만들 때 Kratos에 넘기고, Kratos가 허용한 주소(`allowed_return_urls`)면 '돌아가기'를 둔다. 이 사이트의 승인 화면이면 등록을 마친 뒤 그 화면으로 간다 |
| `flow`         | 설정 플로우. 다시 로그인한 뒤 돌아올 때 붙는다                                                                                                                                 |

- 세션이 없거나(`session_inactive`), 오래되었거나(`session_refresh_required`), 2차 인증을 마치지 않았으면(`session_aal2_required`) Kratos가 준 로그인으로 가고, 돌아올 곳(`return_to`)은 이 화면으로 바꾼다. Kratos는 설정 플로우를 설정 변경 화면(`/account/settings`)으로 돌려보내기 때문이다. 로그인 화면은 `return_to`가 있는 플로우의 로그인을 마치면 Kratos가 준 그 주소로 간다.
- auth의 Kratos `selfservice.allowed_return_urls`에 이 사이트의 출처를 넣는다.

### 클라이언트 승인

`/account/consent`는 `GET /consent/request`로 인가 요청을 읽고, 클라이언트 이름과 계속하면 할 수 있는 일을 보인 뒤 '계속하기'나 '취소'를 `POST /consent`로 보낸다. 화면을 여는 것만으로는 결정을 보내지 않는다.

`client_id`가 `https://` 주소인 클라이언트이면 응답에 `client_id_metadata`가 있고(auth 저장소의 `docs/features/client-id-metadata.md`), 화면은 위에서부터 다음을 보인다.

| 요소             | 내용                                                                                                                                                                               |
| ---------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 제목             | `trusted`가 `true`이고 결과를 이 기기의 앱이 받지 않으면 `client_name`, 아니면 `client_id_host`에 로그인                                                                           |
| 확인할 점        | 해당하는 것을 상자 하나에 모은다. 확인되지 않은 앱(`declared_name`이 있으면 앱이 밝힌 이름), 최근 등록된 도메인(`new_domain`이 `yes`), 이 기기의 앱(`loopback_redirect`)           |
| 할 수 있는 일    | `read_requested`이면 일정과 할 일 보기, `offline_access`를 요청했으면 로그인 상태 유지. 이메일 주소와 이름 보기는 넣지 않는다(토큰에 들어가지 않는다)                              |
| 바꾸기 스위치    | `write_requested`일 때만. 꺼진 채 시작한다                                                                                                                                         |
| 켜는 권한 스위치 | `opt_in_requested`의 scope마다 하나. 꺼진 채 시작하고, 설명을 정하지 않은 scope는 이름을 보인다                                                                                    |
| 이동할 주소      | `redirect_host`                                                                                                                                                                    |
| 계속하기, 취소   | 계속하기는 `{"consent_challenge","accept":true,"write"}`에 스위치 상태를 싣고, `opt_in_requested`가 있으면 켠 scope를 `opt_in`에 싣는다. 취소에는 `write`와 `opt_in`을 싣지 않는다 |

- `read_requested`가 `false`이면 스위치를 하나 이상 켜야 계속하기를 누를 수 있다. 줄 권한 없이 계속하면 auth가 거부한다.
- 다른 클라이언트에는 확인할 점, 스위치, 이동할 주소가 없고 결정에 `write`와 `opt_in`을 싣지 않는다.
- 요청을 읽거나 계속하기를 보낼 때 auth가 `403 second_factor_required`(2차 인증을 거치지 않은 계정)로 답하면 `login/browser?refresh=true&aal=aal2`로 간다. `return_to`는 같은 `consent_challenge`에 `second_factor=1`을 붙인 이 화면 주소다. 2차 인증을 등록하지 않은 계정이면 로그인 화면이 `/account/two-factor?return_to=…`로 보내고, 등록과 복구 코드 확인을 마치면 이 화면으로 돌아온다. 두 화면이 저절로 돌아가는 `return_to`는 이 사이트의 `/account/consent`뿐이다.
- `second_factor=1`을 붙여 연 화면이 요청을 읽을 때 다시 `second_factor_required`를 받으면 2차 인증으로 가지 않고 알린 뒤 '다시 시도'를 둔다. 이 값은 저절로 다시 가는 것만 막는다. 취소는 2차 인증 없이 보낸다.

### 로그아웃 승인

`client_id`가 `https://` 주소인 클라이언트가 모모밋 로그아웃을 요청하면 auth가 `/account/consent`를 `consent_challenge` 대신 `logout_challenge`를 붙여 연다. 화면은 `GET /consent/logout/request`로 요청을 읽어 클라이언트를 보이고, 누른 버튼을 `POST /consent/logout`에 `{"logout_challenge","accept"}`로 보낸다. 화면을 여는 것만으로는 결정을 보내지 않는다.

- 이름은 클라이언트 승인 화면과 같은 규칙을 따른다(`consentClientName`). `trusted`가 `false`이면 `client_id_host`로 부르고, 앱이 밝힌 이름(`declared_name`)은 누가 만든 앱인지 알 수 없다는 안내 안에만 보인다.
- '로그아웃'을 누르면 응답의 `redirect_to`로, '로그인 유지'를 누르면(`204`) 첫 화면(`/`)으로 간다.
- 요청을 읽지 못하면 까닭을 알리고 앱으로 가는 '모모밋으로 돌아가기'만 둔다. 결정을 보내지 못하면 알리고 두 버튼을 다시 누를 수 있게 둔다.
- 2차 인증은 요구하지 않는다.

### 연결된 앱

`/account/connected-apps`는 `GET /consent/approvals`로 내 계정으로 로그인한 앱(승인한 클라이언트)을 읽어 최근에 연결한 앱부터 보인다. 앱마다 이름, 할 수 있는 일, 연결한 날(`handled_at`, 이 기기의 날짜)을 보이고, '연결 끊기'를 한 번 더 확인하면 `DELETE /consent/approvals`에 `{"client_id"}`를 보낸다.

- 이름은 클라이언트 승인 화면과 같은 규칙을 따른다(`consentClientName`). `client_id_metadata`의 `trusted`가 `false`이면 `client_id_host`로 부르고, 앱이 밝힌 이름(`declared_name`)은 누가 만든 앱인지 알 수 없다는 안내 안에만 보인다.
- 할 수 있는 일은 주소로 된 클라이언트면 `read_granted`, `write_granted`, `opt_in_granted`, `offline_access`로, 다른 클라이언트면 클라이언트 승인 화면과 같은 scope 설명으로 정한다.
- 끊으면 목록에서 빼고 다시 읽는다. 이미 받은 액세스 토큰은 만료될 때까지 쓰일 수 있어 몇 분 동안은 동작할 수 있다고 알린다.
- `403 consent_forbidden`이면 Kratos 세션을 읽어 2차 인증 화면과 같이(`reauthUrl`) Kratos의 로그인으로 가고, 돌아올 곳은 이 화면이다.
- `return_to`가 이 사이트와 같은 출처의 주소면 '돌아가기'를 둔다. 앱의 설정이 마이페이지 주소를 붙여 연다.

### 설정

| 환경 변수            | 내용                                                                                                   | 기본값                                                    |
| -------------------- | ------------------------------------------------------------------------------------------------------ | --------------------------------------------------------- |
| `AUTH_PUBLIC_URL`    | auth의 외부 주소(auth의 `AUTH_PUBLIC_URL`과 같은 값). 끝에 `/`가 없다                                  | `https://auth.momeet.date`                                |
| `API_BASE_URL`       | backend 주소(앱의 `API_BASE_URL`과 같은 값). 끝에 `/`가 없다                                           | `https://api.momeet.date`                                 |
| `TURNSTILE_SITE_KEY` | Turnstile 사이트 키(앱과 같은 값). 빈 값이면 게스트 참여를 두지 않고, 2차 인증 제출은 토큰 없이 보낸다 | `1x00000000000000000000AA`(Cloudflare 테스트 키, 늘 통과) |

빌드할 때 읽어 페이지에 넣는다(`src/env.ts`). 두 주소의 기본값은 운영 주소이고 `../vercel.json`의 헤더에도 같은 주소가 있다. 다른 주소로 배포하면 배포 워크플로가 같은 이름의 저장소 변수로 둘 다 바꾼다(`../docs/deployment.md`).

### 로컬 auth와 함께 실행

auth 저장소의 시험 구성(`examples/screens/try`)을 이 사이트의 개발 서버(`http://localhost:5173`)에 연결한다.

1. auth 저장소의 `examples/screens/try/try.env`에서 화면 주소와 출처를 바꾼다.

   ```
   KRATOS_LOGIN_UI_URL=http://localhost:5173/account/login
   KRATOS_REGISTRATION_UI_URL=http://localhost:5173/account/registration
   KRATOS_VERIFICATION_UI_URL=http://localhost:5173/account/verification
   KRATOS_RECOVERY_UI_URL=http://localhost:5173/account/recovery
   KRATOS_SETTINGS_UI_URL=http://localhost:5173/account/settings
   KRATOS_ERROR_UI_URL=http://localhost:5173/account/error
   CONSENT_UI_URL=http://localhost:5173/account/consent
   CORS_ALLOWED_ORIGINS=http://localhost:5173
   ```

2. auth 저장소에서 시험 구성을 띄운다.

   ```bash
   docker compose -f examples/screens/try/compose.yaml up -d --wait
   ```

3. 이 디렉터리에서 시험 구성의 auth 주소로 개발 서버를 띄운다. 주소는 `localhost`로 연다(auth와 같은 사이트여야 쿠키가 오간다).

   ```bash
   AUTH_PUBLIC_URL=http://localhost:8080 API_BASE_URL=http://localhost:2614 pnpm dev --host localhost --port 5173 --strictPort
   ```

4. 받은 메일(인증 코드, 복구 코드)은 `http://localhost:8025`에서 본다. 클라이언트를 등록하고 인가 요청을 시작하는 순서는 auth 저장소의 `docs/start/screens.md`에 있다.

## 명령

```bash
pnpm install
pnpm dev            # 개발 서버
pnpm build          # build/ 에 정적 파일 생성 + 계정 화면 시작 스크립트 분리 + 빌드 결과 확인
pnpm format         # prettier 적용
pnpm lint           # prettier 검사 + eslint + oxlint(anti-slop) + 스토리 검사
pnpm check          # 타입 검사
pnpm test           # vitest (스토리와 *.svelte.test.ts는 브라우저에서 돈다)
pnpm storybook      # Storybook (main에 push하면 https://onprem-hipster-timer.github.io/frontend/storybook/ 에 배포)
pnpm ui:add button  # shadcn 컴포넌트 추가 + 스토리 생성
```

브라우저 테스트에는 Chromium이 필요하다.

```bash
pnpm exec playwright install chromium
```

## 앱과 합친 빌드

`pnpm dev`와 `pnpm build`에는 앱이 없어서 랜딩과 체험하기에서 앱이 뜨지 않는다. 앱까지 띄우려면 저장소 맨 위에서 합쳐 빌드한다. 결과는 `../build/web`이다.

```bash
tool/build_web.sh --release
```

`pnpm dev`는 `../build/web/landing/previews/`에 생성된 미리보기 그림을 `/landing/previews/`로 제공한다. 그림은 개발 서버가 요청마다 읽으므로 다시 찍은 뒤 페이지를 새로고침하면 반영된다. 아직 그림을 만들지 않았다면 위의 합친 빌드 뒤 저장소 맨 위에서 `node tool/landing_previews/capture.mjs build/web`을 실행한다(필요한 도구와 의존성은 `../docs/deployment.md`). 그림이 없으면 그 그림 영역은 숨겨진다.

앱이 받는 주소(`/meetings` 등)로 가는 링크에는 `rel="external"`을 둔다. `pnpm build`의 프리렌더는 이 속성이 없는 링크를 따라가고, 사이트에 없는 주소를 만나면 빌드가 실패한다.

## 컴포넌트와 스토리

`src/lib/components` 아래의 컴포넌트는 스토리와 짝을 이룬다. `pnpm lint`가 짝 없는 컴포넌트를 잡는다.

## 알려진 경고

아래 경고는 빌드와 테스트를 실패시키지 않는다. 사라지는 조건은 항목마다 적는다.

### runed의 @sveltejs/kit peer

`pnpm install`과 `pnpm peers check`가 아래를 알린다.

```
✕ unmet peer @sveltejs/kit
  Installed: 3.4.1
  Wanted:
    ^2.21.0:
      runed@0.35.1
```

shadcn 컴포넌트(`label`, `separator`, `switch`)가 쓰는 `bits-ui`와, `bits-ui`가 쓰는 `svelte-toolbelt`가 `runed` 0.35를 쓴다. 이 판은 SvelteKit 2만 peer로 받고, SvelteKit 3을 받는 `runed`는 0.38부터다.

`svelte-toolbelt`가 `runed` 0.38로 올린 판을 내고([huntabyte/svelte-toolbelt#84](https://github.com/huntabyte/svelte-toolbelt/pull/84)) `bits-ui`가 둘을 올리면([huntabyte/bits-ui#2243](https://github.com/huntabyte/bits-ui/issues/2243)) 사라진다. 그때 `pnpm update bits-ui`로 올린다.

### 빌드의 미리보기 그림 404

`pnpm build`가 아래를 알린다.

```
404 GET /landing/previews/calendar-narrow.webp
404 GET /landing/previews/calendar.webp
404 GET /landing/previews/todo-narrow.webp
404 GET /landing/previews/todo.webp
404 GET /landing/previews/timer-narrow.webp
404 GET /landing/previews/timer.webp
404 GET /landing/previews/meeting-narrow.webp
404 GET /landing/previews/meeting.webp
```

랜딩과 모임 소개의 미리보기 그림은 이 빌드가 끝난 뒤 배포에서 찍는다(`../docs/deployment.md`의 랜딩 미리보기 그림). SvelteKit의 프리렌더는 페이지의 `<img>`와 `<source>`가 가리키는 주소도 받아 보고, 400 이상으로 답한 주소를 `handleHttpError`를 부르기 전에 모두 출력한다. 이 주소는 `vite.config.ts`의 `handleHttpError`가 넘기므로 빌드는 계속된다.

SvelteKit이 `handleHttpError`가 넘긴 응답을 출력하지 않거나, 사이트 빌드 결과에 미리보기 그림이 들어 있으면 사라진다.

### Storybook 테스트의 React 사전 번들

Storybook 캐시(`node_modules/.cache/storybook`)가 비어 있으면(CI 등) `pnpm test`가 아래를 알린다.

```
Failed to resolve dependency: react-dom/client, present in client 'optimizeDeps.include'
Failed to resolve dependency: react/jsx-runtime, present in client 'optimizeDeps.include'
Failed to resolve dependency: react, present in client 'optimizeDeps.include'
```

`@storybook/addon-docs`가 React를 Vite의 사전 번들 목록에 넣는다. 테스트에서는 `@storybook/addon-vitest`가 문서 기능을 끄면서 React를 찾게 하는 별칭도 함께 빼고, pnpm은 React를 이 디렉터리에 두지 않아 Vite가 찾지 못한다.

Storybook이 문서 기능을 끈 테스트에서 이 항목을 빼면 사라진다. 같은 처리가 Preact에만 들어가 있다([storybookjs/storybook#38303](https://github.com/storybookjs/storybook/pull/38303)).

### Storybook 빌드의 큰 청크

`pnpm build-storybook`이 아래를 알린다.

```
(!) Some chunks are larger than 500 kB after minification.
```

500 kB를 넘는 청크는 Storybook의 미리보기 런타임(`iframe-*.js`), `@storybook/addon-docs`의 문서 화면(`DocsRenderer-*.js`), `@storybook/addon-a11y`의 axe-core(`axe-*.js`)다. 스토리는 파일마다 따로 나뉜다.

Storybook의 Vite 빌더가 자기 런타임을 나누거나 경고 기준을 정하면 사라진다([storybookjs/storybook#24865](https://github.com/storybookjs/storybook/issues/24865), [storybookjs/storybook#37495](https://github.com/storybookjs/storybook/issues/37495)).
