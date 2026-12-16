<script lang="ts">
  import { onMount } from 'svelte';
  import RegistrationScreen from '#lib/components/RegistrationScreen.svelte';
  import {
    accountHref,
    accountLoginChallenge,
    loadFlow,
    logout,
    submitFlow
  } from '#lib/account/auth.js';
  import { FlowScreen } from '#lib/account/flow-screen.svelte.js';
  import { flowMessages, settle, unknownNotice } from '#lib/account/outcome.js';
  import { afterRegistration, loadOAuthLoginFlow } from '#lib/account/steps.js';
  import { m } from '#lib/paraglide/messages.js';

  // 회원가입 화면(KRATOS_REGISTRATION_UI_URL). 가입한 뒤에는 로그인되지 않고 이메일 인증 화면으로 간다
  let urlChallenge = $state<string | null>(null);

  let email = $state('');

  let password = $state('');

  // 브라우저에 세션이 있으면 가입 플로우가 만들어지지 않는다
  let signedIn = $state(false);

  const screen = new FlowScreen(['traits.email', 'password'], () => start(null));

  // Google에서 돌아온 플로우는 주소에 flow만 있고 login_challenge는 플로우에 있다
  const challenge = $derived(screen.flow?.oauth2_login_challenge ?? urlChallenge ?? null);

  async function start(id: string | null) {
    const res = await loadFlow(fetch, 'registration', id);

    signedIn = res.body.error?.id === 'session_already_available';
    await screen.apply(settle(res));
  }

  function submit() {
    const flow = screen.flow;

    if (!flow) return;

    screen.run(async () => {
      const res = await submitFlow(fetch, flow, {
        method: 'password',
        traits: { email: email.trim() },
        password
      });

      await screen.apply(afterRegistration(res, challenge));
    });
  }

  // 가입 플로우는 인가 요청을 잇지 않으므로(login_challenge로 만들면 이메일 인증 뒤 세션이 생긴다),
  // Google은 로그인 화면처럼 login_challenge로 만든 로그인 플로우로 시작한다. 처음 쓰는 Google 계정이면 Kratos가 가입으로 이어 간다.
  // Kratos가 422로 Google 주소를 준다
  function google() {
    screen.startGoogle(async () => {
      const started = settle(await loadOAuthLoginFlow(fetch, null, challenge));

      if (started.kind !== 'flow') {
        await screen.apply(started);

        return;
      }

      const outcome = settle(
        await submitFlow(fetch, started.flow, { method: 'oidc', provider: 'google' })
      );

      // 로그인 플로우의 오류는 알림으로만 보이고, 이 화면은 가입 플로우로 계속한다
      await screen.apply(
        outcome.kind === 'flow'
          ? { kind: 'failed', notice: flowMessages(outcome.flow, []).notice ?? unknownNotice() }
          : outcome
      );
    });
  }

  function signOut() {
    screen.run(async () => {
      await logout(fetch);
      await start(null);
    });
  }

  onMount(() => {
    const params = new URLSearchParams(location.search);

    urlChallenge = accountLoginChallenge(params.get('login_challenge'));
    screen.run(() => start(params.get('flow')));
  });
</script>

<svelte:head>
  <title>{m.page_title_registration()}</title>
</svelte:head>

<RegistrationScreen
  bind:email
  bind:password
  fieldErrors={screen.fieldErrors}
  notice={screen.notice}
  disabled={signedIn ? screen.busy : screen.disabled}
  {signedIn}
  loginHref={accountHref('login', null, challenge)}
  google={screen.google}
  ongoogle={google}
  onsubmit={submit}
  onlogout={signOut}
/>
