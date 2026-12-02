<script lang="ts">
  import { onMount } from 'svelte';
  import LoginScreen from '#lib/components/LoginScreen.svelte';
  import {
    accountHref,
    accountLinkEmail,
    loadFlow,
    offersGoogle,
    submitFlow
  } from '#lib/account/auth.js';
  import { FlowScreen } from '#lib/account/flow-screen.svelte.js';
  import { settle } from '#lib/account/outcome.js';
  import { afterLogin } from '#lib/account/steps.js';

  // 로그인 화면(KRATOS_LOGIN_UI_URL). Hydra가 login_challenge를 붙여 보낸다.
  // Google 계정 연결을 요청할 때는 Kratos가 주소에 flow만 붙여 보내고, login_challenge는 플로우에 있다
  let urlChallenge = $state<string | null>(null);

  let email = $state('');

  let password = $state('');

  let signedIn = $state(false);

  const screen = new FlowScreen(['identifier', 'password'], () => start(null));

  const challenge = $derived(urlChallenge ?? screen.flow?.oauth2_login_challenge ?? null);

  const linkEmail = $derived(screen.flow && accountLinkEmail(screen.flow));

  // refresh=true를 붙이면 세션 쿠키가 남은 브라우저에서도 로그인 플로우가 만들어진다
  async function start(id: string | null) {
    const res = await loadFlow(fetch, 'login', id, {
      refresh: 'true',
      login_challenge: challenge
    });

    await screen.apply(settle(res));
  }

  function submit() {
    const flow = screen.flow;

    if (!flow) return;

    screen.run(async () => {
      const res = await submitFlow(fetch, flow, {
        method: 'password',
        identifier: linkEmail ?? email.trim(),
        password
      });

      const outcome = afterLogin(res, challenge);

      if (outcome.kind === 'signed-in') signedIn = true;
      else await screen.apply(outcome);
    });
  }

  // Kratos가 422로 Google 주소를 준다. Google에서 돌아오면 Kratos가 이 플로우의 인가 요청을 이어 간다
  function google() {
    const flow = screen.flow;

    if (!flow) return;

    screen.run(async () => {
      await screen.apply(
        settle(await submitFlow(fetch, flow, { method: 'oidc', provider: 'google' }))
      );
    });
  }

  onMount(() => {
    const params = new URLSearchParams(location.search);

    urlChallenge = params.get('login_challenge');
    screen.run(() => start(params.get('flow')));
  });
</script>

<svelte:head>
  <title>로그인 | momeet</title>
</svelte:head>

<LoginScreen
  bind:email
  bind:password
  fieldErrors={screen.fieldErrors}
  notice={screen.notice}
  disabled={screen.disabled}
  {signedIn}
  {linkEmail}
  registrationHref={accountHref('registration', null, challenge)}
  recoveryHref={accountHref('recovery', null, challenge)}
  ongoogle={screen.flow && offersGoogle(screen.flow) ? google : undefined}
  onsubmit={submit}
/>
