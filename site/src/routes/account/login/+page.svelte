<script lang="ts">
  import { onMount } from 'svelte';
  import LoginScreen from '#lib/components/LoginScreen.svelte';
  import { accountHref, loadFlow, submitFlow } from '#lib/account/auth.js';
  import { FlowScreen } from '#lib/account/flow-screen.svelte.js';
  import { settle } from '#lib/account/outcome.js';
  import { afterLogin } from '#lib/account/steps.js';

  // 로그인 화면(KRATOS_LOGIN_UI_URL). Hydra가 login_challenge를 붙여 보낸다
  let challenge = $state<string | null>(null);

  let email = $state('');

  let password = $state('');

  let signedIn = $state(false);

  const screen = new FlowScreen(['identifier', 'password'], () => start(null));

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
        identifier: email.trim(),
        password
      });

      const outcome = afterLogin(res, challenge);

      if (outcome.kind === 'signed-in') signedIn = true;
      else await screen.apply(outcome);
    });
  }

  onMount(() => {
    const params = new URLSearchParams(location.search);

    challenge = params.get('login_challenge');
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
  registrationHref={accountHref('registration', null, challenge)}
  recoveryHref={accountHref('recovery', null, challenge)}
  onsubmit={submit}
/>
