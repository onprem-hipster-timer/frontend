import { mdsvex } from 'mdsvex';
import { searchForWorkspaceRoot } from 'vite';
import { defineConfig } from 'vitest/config';
import { playwright } from '@vitest/browser-playwright';
import { enhancedImages } from '@sveltejs/enhanced-img';
import tailwindcss from '@tailwindcss/vite';
import adapter from '@sveltejs/adapter-static';
import { sveltekit } from '@sveltejs/kit/vite';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { storybookTest } from '@storybook/addon-vitest/vitest-plugin';

const dirname =
  typeof __dirname !== 'undefined' ? __dirname : path.dirname(fileURLToPath(import.meta.url));

// 합친 빌드(tool/build_web.sh)에서 앱(Flutter) 빌드가 내보내는 주소. 미리보기 그림(/landing/previews/)은 배포 때 찍는다
const appPaths = ['/meetings', '/manifest.json'];

// More info at: https://storybook.js.org/docs/next/writing-tests/integrations/vitest-addon
export default defineConfig({
  plugins: [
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
            provider: playwright({ launchOptions: { channel: 'chromium' } }),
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
            provider: playwright({ launchOptions: { channel: 'chromium' } }),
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
