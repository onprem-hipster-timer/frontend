<script lang="ts">
  import { onMount } from 'svelte';
  import RegistrationScreen from '#lib/components/RegistrationScreen.svelte';
  import { accountHref, loadFlow, logout, submitFlow } from '#lib/account/auth.js';
  import { FlowScreen } from '#lib/account/flow-screen.svelte.js';
  import { settle } from '#lib/account/outcome.js';
  import { afterRegistration } from '#lib/account/steps.js';

  // 회원가입 화면(KRATOS_REGISTRATION_UI_URL). 가입한 뒤에는 로그인되지 않고 이메일 인증 화면으로 간다
  let challenge = $state<string | null>(null);

  let email = $state('');

  let password = $state('');

  // 브라우저에 세션이 있으면 가입 플로우가 만들어지지 않는다
  let signedIn = $state(false);

  const screen = new FlowScreen(['traits.email', 'password'], () => start(null));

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

  function signOut() {
    screen.run(async () => {
      await logout(fetch);
      await start(null);
    });
  }

  onMount(() => {
    const params = new URLSearchParams(location.search);

    challenge = params.get('login_challenge');
    screen.run(() => start(params.get('flow')));
  });
</script>

<svelte:head>
  <title>회원가입 | momeet</title>
</svelte:head>

<RegistrationScreen
  bind:email
  bind:password
  fieldErrors={screen.fieldErrors}
  notice={screen.notice}
  disabled={signedIn ? screen.busy : screen.disabled}
  {signedIn}
  loginHref={accountHref('login', null, challenge)}
  onsubmit={submit}
  onlogout={signOut}
/>
