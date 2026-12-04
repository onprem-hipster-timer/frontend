// 빌드한 계정 화면(build/account/<화면>.html)의 시작 스크립트를 build/account/<화면>.start.js로 옮긴다.
// pnpm build가 vite build 뒤, 빌드 결과 확인 전에 실행한다.
//
//   node tools/account-start.ts
import { readdirSync, readFileSync, writeFileSync } from 'node:fs';
import path from 'node:path';
import { moveStartScript } from '../src/lib/account/csp.ts';

const dir = path.resolve(import.meta.dirname, '../build/account');

for (const file of readdirSync(dir).filter((name) => name.endsWith('.html'))) {
  const name = path.basename(file, '.html');

  const { html, script } = moveStartScript(
    readFileSync(path.join(dir, file), 'utf8'),
    `/account/${name}.start.js`
  );

  writeFileSync(path.join(dir, `${name}.start.js`), script);
  writeFileSync(path.join(dir, file), html);
}
