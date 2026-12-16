import type { CompilerOptions } from '@inlang/paraglide-js';

// 번역 코드(src/lib/paraglide, git 밖) 생성 옵션. vite 플러그인과 tools/paraglide-compile.ts가 같이 쓴다
export const paraglideOptions = {
  project: './project.inlang',
  outdir: './src/lib/paraglide',
  strategy: ['cookie', 'preferredLanguage', 'custom-english', 'baseLocale'],
  cookieSameSite: 'lax',
  emitTsDeclarations: true
} satisfies CompilerOptions;
