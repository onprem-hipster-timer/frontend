# site

모모밋의 웹 페이지(SvelteKit). 모든 페이지를 빌드 때 정적 HTML로 만든다(`adapter-static`).

## 페이지

| 주소                           | 소스                                      | 하는 일                         |
| ------------------------------ | ----------------------------------------- | ------------------------------- |
| `/`                            | `src/routes/(landing)/+page.svelte`       | 랜딩. 앱(Flutter)을 함께 띄운다 |
| `/demo`                        | `src/routes/(landing)/demo/+page.svelte`  | 체험하기. 앱을 띄운다           |
| `/meet`                        | `src/routes/(landing)/meet/+page.svelte`  | 모임 소개                       |
| `/timer`                       | `src/routes/(landing)/timer/+page.svelte` | 집중 타이머 안내                |
| `/privacy`, `/terms`, `/trust` | `src/routes/[doc]/+page.svelte`           | Gist의 마크다운을 불러와 그린다 |
| `/account/…`                   | `src/routes/account/`                     | 계정 화면(아래 표)              |

- `(landing)`의 페이지는 SvelteKit 클라이언트를 싣지 않는다(`csr = false`). 앱이 같은 페이지에서 주소와 방문 기록을 다루기 때문이다.
- 이 페이지들의 동작은 `static/landing/*.js`가 맡는다. 앱도 이 스크립트가 둔 `window.__momeet`, `window.__momeetAnalytics`를 쓴다.
- `static/`의 파일은 같은 경로로 그대로 내보낸다. prettier·eslint·oxlint는 `static/`을 검사하지 않는다.
- 약관·방침·보호 조치 안내의 Gist 번호는 `src/lib/legal/documents.ts`에 있다.
- 스타일은 `src/lib/landing/style.css`, `src/lib/landing/meet.css`, `src/lib/legal/legal.css`다. `/meet`, `/timer`의 `body`에는 `src/hooks.server.ts`가 `meet-page` 클래스를 붙인다.
- Tailwind(`src/routes/layout.css`)는 Storybook, shadcn 컴포넌트, 계정 화면에만 쓴다. 랜딩·약관 페이지에는 싣지 않는다.
- 랜딩·모임 소개의 미리보기 그림(`/landing/previews/`)은 배포 때 찍는다(`../docs/deployment.md`).

## 계정 화면

auth(Kratos, Hydra)가 로그인 중에 브라우저를 보내는 화면이다. 요구 사항은 auth 저장소의 `docs/integrate/screens/`에 있다. 화면은 쿠키로 auth와만 주고받고 토큰을 다루지 않는다.

| 주소                    | auth 설정                    | 화면            |
| ----------------------- | ---------------------------- | --------------- |
| `/account/login`        | `KRATOS_LOGIN_UI_URL`        | 로그인          |
| `/account/registration` | `KRATOS_REGISTRATION_UI_URL` | 회원가입        |
| `/account/verification` | `KRATOS_VERIFICATION_UI_URL` | 이메일 인증     |
| `/account/recovery`     | `KRATOS_RECOVERY_UI_URL`     | 비밀번호 재설정 |
| `/account/settings`     | `KRATOS_SETTINGS_UI_URL`     | 비밀번호 변경   |
| `/account/consent`      | `CONSENT_UI_URL`             | 클라이언트 승인 |
| `/account/error`        | `KRATOS_ERROR_UI_URL`        | 인증 오류       |

- 화면은 `src/lib/components/*Screen.svelte`, auth 요청과 응답 처리는 `src/lib/account/`에 있다.
- auth의 `CORS_ALLOWED_ORIGINS`에 이 사이트의 출처를 넣는다.
- 계정 화면의 `Content-Security-Policy`는 배포한 사이트가 응답 헤더로 붙인다(`../vercel.json`의 `/account/(.*)` 규칙). 요청은 `AUTH_PUBLIC_URL`로만 보내고, 스크립트·스타일·글꼴·그림은 이 사이트에서만 받으며, 다른 사이트의 프레임 안에 표시되지 않는다. 인라인 스크립트는 허용하지 않고, 인라인 `style` 속성은 해시로 지정한 것만 허용한다. 다른 페이지에는 붙이지 않는다.
- 그래서 `pnpm build`는 계정 화면에서 SvelteKit이 넣는 시작 스크립트를 `build/account/<화면>.start.js`로 옮긴다(`tools/account-start.ts`). 개발 서버(`pnpm dev`)와 로컬에서는 이 헤더가 없고 시작 스크립트도 페이지 안에 있다.
- 계정 화면에는 `<meta name="robots" content="noindex" />`가 들어간다(`src/routes/account/+layout.svelte`).
- `pnpm build`는 빌드 뒤 `tools/build-output.test.ts`로 위 내용과 `vercel.json`의 헤더 규칙을 확인한다. 헤더의 `connect-src`는 빌드할 때의 `AUTH_PUBLIC_URL`과 같아야 하고, 인라인 `style` 속성의 해시는 계정 화면에 있는 것과 맞아야 한다. SvelteKit을 올린 뒤 이 확인이 실패하면 시작 스크립트나 `style` 속성이 바뀐 것이다.

### 설정

| 환경 변수         | 내용                                                                  | 기본값                     |
| ----------------- | --------------------------------------------------------------------- | -------------------------- |
| `AUTH_PUBLIC_URL` | auth의 외부 주소(auth의 `AUTH_PUBLIC_URL`과 같은 값). 끝에 `/`가 없다 | `https://auth.momeet.date` |

빌드할 때 읽어 페이지에 넣는다(`src/env.ts`). 기본값은 운영 주소이고 `../vercel.json`의 헤더에도 같은 주소가 있다. 다른 주소로 배포하면 배포 워크플로가 저장소 변수 `AUTH_PUBLIC_URL`로 둘 다 바꾼다(`../docs/deployment.md`).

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
   AUTH_PUBLIC_URL=http://localhost:8080 pnpm dev --host localhost --port 5173 --strictPort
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
pnpm storybook      # Storybook
pnpm ui:add button  # shadcn 컴포넌트 추가 + 스토리 생성
pnpm api:gen        # ../lib/openapi/openapi.json → src/lib/api/schema.ts (백엔드 API 타입)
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

## 컴포넌트와 스토리

`src/lib/components` 아래의 컴포넌트는 스토리와 짝을 이룬다. `pnpm lint`가 짝 없는 컴포넌트를 잡는다.
