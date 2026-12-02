import { mdsvex } from 'mdsvex';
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
    }),
    // 빌드한 페이지를 훑어 sitemap.xml을 만든다. 계정 화면은 검색에 올리지 않아 뺀다
    svelteSitemap({ domain: 'https://mo.momeet.date', ignore: ['account/**'] })
  ],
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
