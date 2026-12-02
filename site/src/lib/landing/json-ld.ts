// <svelte:head>에 {@html}로 넣는 구조화 데이터(schema.org) 태그
export function jsonLdScript(json: string): string {
  return `<script type="application/ld+json">${json}</script>`;
}
