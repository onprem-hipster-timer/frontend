import { defineEnvVars } from '@sveltejs/kit/env';

export const variables = defineEnvVars({
  AUTH_PUBLIC_URL: {
    public: true,
    static: true,
    description:
      '계정 화면이 요청하는 auth의 외부 주소(auth의 AUTH_PUBLIC_URL). 끝에 /를 붙이지 않는다. 비우면 로컬 시험 구성의 주소다',
    schema: (value) => value || 'http://localhost:8080'
  }
});
