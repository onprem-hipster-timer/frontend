<script lang="ts">
  import { onMount, tick } from 'svelte';
  import CodeScreen from '#lib/components/CodeScreen.svelte';
  import {
    accountHref,
    accountLoginChallenge,
    loadFlow,
    nodeValue,
    type SubmitValues
  } from '#lib/account/auth.js';
  import { FlowScreen, focusFirstField } from '#lib/account/flow-screen.svelte.js';
  import { settle } from '#lib/account/outcome.js';
  import { submitVerification } from '#lib/account/steps.js';

  // 이메일 인증 화면(KRATOS_VERIFICATION_UI_URL). 가입 직후와 인증 전 계정의 로그인 뒤에는 Kratos가 코드를 보낸
  // 플로우(?flow=)로 오고, 주소를 직접 열면 이메일부터 받는다
  let challenge = $state<string | null>(null);

  let email = $state('');

  let code = $state('');

  const screen = new FlowScreen(['email', 'code'], () => start(null));

  const step = $derived(
    screen.flow?.state === 'sent_email' || screen.flow?.state === 'passed_challenge'
      ? screen.flow.state
      : 'choose_method'
  );

  async function start(id: string | null) {
    await screen.apply(settle(await loadFlow(fetch, 'verification', id)));
  }

  function send(values: SubmitValues) {
    const flow = screen.flow;

    if (!flow) return;

    screen.run(async () => {
      const before = step;

      await screen.apply(settle(await submitVerification(fetch, flow, values)));

      // 입력 칸이 바뀌면 새 칸으로 옮긴다
      if (step !== before) {
        await tick();
        focusFirstField();
      }
    });
  }

  onMount(() => {
    const params = new URLSearchParams(location.search);

    challenge = accountLoginChallenge(params.get('login_challenge'));
    screen.run(() => start(params.get('flow')));
  });
</script>

<svelte:head>
  <title>이메일 인증 | momeet</title>
</svelte:head>

<CodeScreen
  kind="verification"
  {step}
  bind:email
  bind:code
  sentTo={screen.flow ? nodeValue(screen.flow, 'email') : ''}
  fieldErrors={screen.fieldErrors}
  notice={screen.notice}
  disabled={screen.disabled}
  loginHref={accountHref('login', null, challenge)}
  onsendemail={() => send({ method: 'code', email: email.trim() })}
  onsubmitcode={() => send({ method: 'code', code: code.trim() })}
  onresend={() =>
    send({ method: 'code', email: screen.flow ? nodeValue(screen.flow, 'email') : '' })}
/>
