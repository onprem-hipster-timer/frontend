# site

모모밋의 웹 페이지 (SvelteKit). 정적 파일로 빌드한다(`adapter-static`).

```bash
pnpm install
pnpm dev            # 개발 서버
pnpm build          # build/ 에 정적 파일 생성
pnpm format         # prettier 적용
pnpm lint           # prettier 검사 + eslint + oxlint(anti-slop) + 스토리 검사
pnpm check          # 타입 검사
pnpm test           # vitest (브라우저 프로젝트는 로컬 Chromium 필요)
pnpm storybook      # Storybook
pnpm ui:add button  # shadcn 컴포넌트 추가 + 스토리 생성
pnpm api:gen        # ../lib/openapi/openapi.json → src/lib/api/schema.ts (백엔드 API 타입)
```

`src/lib/components` 아래의 컴포넌트는 스토리와 짝을 이룬다. `pnpm lint`가 짝 없는 컴포넌트를 잡는다.
