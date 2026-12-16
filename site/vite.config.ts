import { paraglideVitePlugin } from '@inlang/paraglide-js';
import { mdsvex } from 'mdsvex';
import { searchForWorkspaceRoot, type Plugin } from 'vite';
import { readFile } from 'node:fs/promises';
import { defineConfig } from 'vitest/config';
import { playwright } from '@vitest/browser-playwright';
import { enhancedImages } from '@sveltejs/enhanced-img';
import tailwindcss from '@tailwindcss/vite';
import adapter from '@sveltejs/adapter-static';
import { sveltekit } from '@sveltejs/kit/vite';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { storybookTest } from '@storybook/addon-vitest/vitest-plugin';
import { svelteSitemap } from 'svelte-sitemap/vite';

const dirname =
  typeof __dirname !== 'undefined' ? __dirname : path.dirname(fileURLToPath(import.meta.url));

// 합친 빌드(tool/build_web.sh)에서 앱(Flutter) 빌드가 내보내는 주소. 미리보기 그림(/landing/previews/)은 배포 때 찍는다
const appPaths = ['/meetings', '/manifest.json'];

// 배포 때 찍은 그림을 개발 서버에서도 같은 주소로 제공한다. 빌드 결과에는 복사하지 않는다.
function localPreviews(): Plugin {
  return {
    name: 'local-landing-previews',
    configureServer(server) {
      server.middlewares.use(async (req, res, next) => {
        if (req.method !== 'GET' && req.method !== 'HEAD') return next();

        const pathname = new URL(req.url ?? '/', 'http://localhost').pathname;
        const file = /^\/landing\/previews\/([a-z0-9-]+\.webp)$/.exec(pathname)?.[1];

        if (!file) return next();

        try {
          const body = await readFile(path.resolve(dirname, '../build/web/landing/previews', file));

          res.setHeader('Content-Type', 'image/webp');
          res.setHeader('Content-Length', body.length);
          res.setHeader('Cache-Control', 'no-cache');
          res.end(req.method === 'HEAD' ? undefined : body);
        } catch (error) {
          if (error instanceof Error && 'code' in error && error.code === 'ENOENT') return next();

          next(error);
        }
      });
    }
  };
}

// More info at: https://storybook.js.org/docs/next/writing-tests/integrations/vitest-addon
export default defineConfig({
  plugins: [
    localPreviews(),
    enhancedImages(),
    tailwindcss(),
    mdsvex({ extensions: ['.svx', '.md'] }),
    sveltekit({
      compilerOptions: {
        // Force runes mode for the project, except for libraries. Can be removed in svelte 6.
        runes: ({ filename }) =>
          filename.split(/[/\\]/).includes('node_modules') ? undefined : true
      },
      adapter: adapter(),
      // /privacy/처럼 끝에 /가 붙은 주소로 열어도 같은 _app 파일을 찾게 절대 경로로 쓴다
      paths: { relative: false },
      prerender: {
        // 이 사이트 밖에서 채우는 주소는 링크 검사에서 뺀다
        handleHttpError: ({ path, message }) => {
          if (appPaths.includes(path) || path.startsWith('/landing/previews/')) return;

          throw new Error(message);
        },
        // /#/login처럼 /로 시작하는 해시는 문서 안 위치가 아니라 앱의 주소다
        handleMissingId: ({ id, message }) => {
          if (!id.startsWith('/')) throw new Error(message);
        }
      },
      extensions: ['.svelte', '.svx', '.md']
    }),
    // 빌드한 페이지를 훑어 sitemap.xml을 만든다. 계정 화면은 검색에 올리지 않아 뺀다
    svelteSitemap({ domain: 'https://mo.momeet.date', ignore: ['account/**'] }),
    // 계정 화면의 글(messages/)을 브라우저의 언어로 고른다. 빌드한 HTML은 기본 언어(ko)이고, 브라우저에서 다시 그린다.
    // 목록에 한국어·영어가 없으면 영어(custom-english, src/hooks.client.ts)다. 언어 선택에서 고른 언어는 쿠키에 두어 먼저 쓴다
    paraglideVitePlugin({
      project: './project.inlang',
      outdir: './src/lib/paraglide',
      strategy: ['cookie', 'preferredLanguage', 'custom-english', 'baseLocale'],
      cookieSameSite: 'lax',
      emitTsDeclarations: true
    })
  ],
  // Google 로그인 버튼의 글꼴은 작아도 파일로 낸다. 계정 화면의 Content-Security-Policy가 data: 글꼴을 받지 않는다
  build: {
    assetsInlineLimit: (file) => (file.endsWith('GoogleSans-Medium.ttf') ? false : undefined)
  },
  // layout.css가 앱의 글꼴 파일(../assets/fonts)을, Google 로그인 버튼이 앱의 로고를 쓴다
  server: {
    fs: {
      allow: [
        searchForWorkspaceRoot(process.cwd()),
        '../assets/fonts',
        '../assets/google_g_logo.webp'
      ]
    }
  },
  test: {
    expect: {
      requireAssertions: true
    },
    projects: [
      {
        extends: './vite.config.ts',
        test: {
          name: 'client',
          browser: {
            enabled: true,
            // 계정 화면의 글을 기본 언어(ko)로 그린다
            provider: playwright({
              launchOptions: { channel: 'chromium' },
              contextOptions: { locale: 'ko-KR' }
            }),
            instances: [
              {
                browser: 'chromium',
                headless: true
              }
            ]
          },
          include: ['src/**/*.svelte.{test,spec}.{js,ts}'],
          exclude: ['src/lib/server/**']
        }
      },
      {
        extends: './vite.config.ts',
        test: {
          name: 'server',
          environment: 'node',
          include: ['src/**/*.{test,spec}.{js,ts}'],
          exclude: ['src/**/*.svelte.{test,spec}.{js,ts}']
        }
      },
      {
        extends: true,
        plugins: [
          // The plugin will run tests for the stories defined in your Storybook config
          // See options at: https://storybook.js.org/docs/next/writing-tests/integrations/vitest-addon#storybooktest
          storybookTest({
            configDir: path.join(dirname, '.storybook')
          })
        ],
        test: {
          name: 'storybook',
          browser: {
            enabled: true,
            headless: true,
            provider: playwright({
              launchOptions: { channel: 'chromium' },
              contextOptions: { locale: 'ko-KR' }
            }),
            instances: [
              {
                browser: 'chromium'
              }
            ]
          }
        }
      }
    ]
  }
});
