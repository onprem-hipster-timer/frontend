// 계정 화면(/account/…)의 Content-Security-Policy는 vercel.json이 응답 헤더로 붙이고, 인라인 스크립트를 허용하지 않는다.
// 그래서 빌드한 계정 화면에서는 SvelteKit이 넣는 시작 스크립트를 파일로 옮긴다(tools/account-start.ts).
// 시작 스크립트는 document.currentScript의 부모 요소에 화면을 그리므로, 같은 자리에 classic 스크립트(type 없음)로 둔다
export function moveStartScript(html: string, src: string) {
  const scripts = [...html.matchAll(/<script>([\s\S]*?)<\/script>/g)];

  if (scripts.length !== 1) {
    throw new Error(`인라인 스크립트가 하나여야 하는데 ${scripts.length}개다`);
  }

  const [whole, script] = scripts[0];

  return { html: html.replace(whole, `<script src="${src}"></script>`), script };
}
