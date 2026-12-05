import { defineEnvVars } from '@sveltejs/kit/env';

export const variables = defineEnvVars({
  AUTH_PUBLIC_URL: {
    public: true,
    static: true,
    description:
      '계정 화면이 요청하는 auth의 외부 주소(auth의 AUTH_PUBLIC_URL). 끝에 /를 붙이지 않는다. 비우면 운영 주소이고, vercel.json의 Content-Security-Policy에도 같은 주소가 있다',
    schema: (value) => value || 'https://auth.momeet.date'
  },
  API_BASE_URL: {
    public: true,
    static: true,
    description:
      '로그인 화면의 게스트 참여가 요청하는 backend 주소(앱의 API_BASE_URL). 끝에 /를 붙이지 않는다. 비우면 운영 주소이고, vercel.json의 Content-Security-Policy에도 같은 주소가 있다',
    schema: (value) => value || 'https://api.momeet.date'
  },
  TURNSTILE_SITE_KEY: {
    public: true,
    static: true,
    description:
      '게스트 참여와 2차 인증 제출의 Cloudflare Turnstile 사이트 키(앱의 TURNSTILE_SITE_KEY). 빈 값이면 로그인 화면에 게스트 참여를 두지 않고, 2차 인증 제출은 토큰 없이 보낸다. 정하지 않으면 앱의 assets/.env.example처럼 Cloudflare의 테스트 사이트 키(늘 통과)다',
    schema: (value) => value ?? '1x00000000000000000000AA'
  }
});
