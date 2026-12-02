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

- `(landing)`의 페이지는 SvelteKit 클라이언트를 싣지 않는다(`csr = false`). 앱이 같은 페이지에서 주소와 방문 기록을 다루기 때문이다.
- 이 페이지들의 동작은 `static/landing/*.js`가 맡는다. 앱도 이 스크립트가 둔 `window.__momeet`, `window.__momeetAnalytics`를 쓴다.
- `static/`의 파일은 같은 경로로 그대로 내보낸다. prettier·eslint·oxlint는 `static/`을 검사하지 않는다.
- 약관·방침·보호 조치 안내의 Gist 번호는 `src/lib/legal/documents.ts`에 있다.
- 스타일은 `src/lib/landing/style.css`, `src/lib/landing/meet.css`, `src/lib/legal/legal.css`다. `/meet`, `/timer`의 `body`에는 `src/hooks.server.ts`가 `meet-page` 클래스를 붙인다.
- Tailwind(`src/routes/layout.css`)는 Storybook과 shadcn 컴포넌트에만 쓰고 페이지에는 싣지 않는다.
- 랜딩·모임 소개의 미리보기 그림(`/landing/previews/`)은 배포 때 찍는다(`../docs/deployment.md`).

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

## 명령

```bash
pnpm install
pnpm dev            # 개발 서버
pnpm build          # build/ 에 정적 파일 생성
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
