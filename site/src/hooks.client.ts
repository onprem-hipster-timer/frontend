import { defineCustomClientStrategy } from '#lib/paraglide/runtime.js';

// 브라우저의 언어 목록에 한국어·영어가 없으면 영어로 보인다(vite.config.ts의 strategy). 고른 언어는 어디에도 저장하지 않는다
defineCustomClientStrategy('custom-english', { getLocale: () => 'en', setLocale: () => {} });
