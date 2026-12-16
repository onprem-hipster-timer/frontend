// <svelte:head>에 {@html}로 넣는 구조화 데이터(schema.org) 태그
export function jsonLdScript(json: string): string {
  return `<script type="application/ld+json">${json}</script>`;
}

// 자주 묻는 질문 하나. 페이지의 FaqSection과 구조화 데이터(FAQPage)가 같은 목록을 쓴다
export type FaqItem = {
  question: string;
  answer: string;
  // 답 끝에 붙는 링크. 구조화 데이터에는 글자만 이어 붙인다
  link?: { text: string; href: string };
};

type FaqPage = {
  '@type': 'FAQPage';
  url: string;
  mainEntity: {
    '@type': 'Question';
    name: string;
    acceptedAnswer: { '@type': 'Answer'; text: string };
  }[];
};

export function faqPage(url: string, items: FaqItem[]): FaqPage {
  return {
    '@type': 'FAQPage',
    url,
    mainEntity: items.map((item) => ({
      '@type': 'Question',
      name: item.question,
      acceptedAnswer: {
        '@type': 'Answer',
        text: item.link ? `${item.answer} ${item.link.text}` : item.answer
      }
    }))
  };
}
