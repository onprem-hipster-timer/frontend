<script lang="ts">
  import { onMount, tick } from 'svelte';
  import CodeScreen from '#lib/components/CodeScreen.svelte';
  import {
    accountHref,
    accountLoginChallenge,
    loadFlow,
    logout,
    nodeValue,
    submitFlow,
    type SubmitValues
  } from '#lib/account/auth.js';
  import { FlowScreen, focusFirstField } from '#lib/account/flow-screen.svelte.js';
  import { settle } from '#lib/account/outcome.js';
  import { afterRecovery } from '#lib/account/steps.js';

  // 계정 복구 화면(KRATOS_RECOVERY_UI_URL). 메일로 받은 코드를 확인하면 비밀번호를 바꿀 설정 변경 화면으로 간다
  let challenge = $state<string | null>(null);

  let email = $state('');

  let code = $state('');

  // 브라우저에 세션이 있으면 복구 플로우가 만들어지지 않는다
  let signedIn = $state(false);

  const screen = new FlowScreen(['email', 'code'], () => start(null));

  const step = $derived(screen.flow?.state === 'sent_email' ? 'sent_email' : 'choose_method');

  async function start(id: string | null) {
    const res = await loadFlow(fetch, 'recovery', id);

    signedIn = res.body.error?.id === 'session_already_available';
    await screen.apply(settle(res));
  }

  function send(values: SubmitValues) {
    const flow = screen.flow;

    if (!flow) return;

    screen.run(async () => {
      const before = step;

      await screen.apply(afterRecovery(await submitFlow(fetch, flow, values), challenge));

      if (step !== before) {
        await tick();
        focusFirstField();
      }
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

    challenge = accountLoginChallenge(params.get('login_challenge'));
    screen.run(() => start(params.get('flow')));
  });
</script>

<svelte:head>
  <title>비밀번호 재설정 | momeet</title>
</svelte:head>

<CodeScreen
  kind="recovery"
  {step}
  bind:email
  bind:code
  sentTo={screen.flow ? nodeValue(screen.flow, 'email') : ''}
  fieldErrors={screen.fieldErrors}
  notice={screen.notice}
  disabled={signedIn ? screen.busy : screen.disabled}
  {signedIn}
  loginHref={accountHref('login', null, challenge)}
  onsendemail={() => send({ method: 'code', email: email.trim() })}
  onsubmitcode={() => send({ method: 'code', code: code.trim() })}
  onresend={() =>
    send({ method: 'code', email: screen.flow ? nodeValue(screen.flow, 'email') : '' })}
  onlogout={signOut}
/>
