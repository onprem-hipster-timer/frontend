// /privacy, /terms, /trust. 본문은 각 Gist의 마크다운이고, Gist 개정 이력이 문서의 변경 이력이다.
export const gistOwner = 'jjh4450';

export const legalDocuments = {
  privacy: {
    title: '개인정보처리방침 | 모모밋',
    description: '모모밋 개인정보처리방침',
    gist: 'f0ab59c0fe0545d77b0b4dd9f845fb9c'
  },
  terms: {
    title: '이용약관 | 모모밋',
    description: '모모밋 이용약관',
    gist: 'cfadd62837893ad858a7c5415311c24b'
  },
  trust: {
    title: '개인정보 보호 조치 안내 | 모모밋',
    description: '모모밋 개인정보 보호 조치 안내',
    gist: 'e9459897f924d2dd05e86d72481d4a2e'
  }
} as const;

export type LegalSlug = keyof typeof legalDocuments;

export function isLegalSlug(value: string): value is LegalSlug {
  return Object.hasOwn(legalDocuments, value);
}

export function gistPageUrl(gist: string): string {
  return `https://gist.github.com/${gistOwner}/${gist}`;
}
