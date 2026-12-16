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
  import { m } from '#lib/paraglide/messages.js';

  // 이메일 인증 화면(KRATOS_VERIFICATION_UI_URL). 가입 직후와 인증 전 계정의 로그인 뒤에는 Kratos가 코드를 보낸
  // 플로우(?flow=)로 오고, 주소를 직접 열면 이메일부터 받는다
  let challenge = $state<string | null>(null);

  let email = $state('');

  let code = $state('');

  // 코드 칸을 메일 링크(?flow=&code=)의 코드로 채웠는지. 코드를 다시 받거나 플로우를 새로 만들면 끝난다
  let codeFromLink = $state(false);

  const screen = new FlowScreen(['email', 'code'], () => start(null));

  const step = $derived(
    screen.flow?.state === 'sent_email' || screen.flow?.state === 'passed_challenge'
      ? screen.flow.state
      : 'choose_method'
  );

  // 링크의 코드는 그 플로우가 코드를 받는 단계일 때만 칸에 채운다. 제출은 사람이 인증하기를 눌러야 한다
  async function start(id: string | null, linkCode: string | null = null) {
    dropLinkCode();
    await screen.apply(settle(await loadFlow(fetch, 'verification', id)));

    if (linkCode && step === 'sent_email') {
      code = linkCode;
      codeFromLink = true;
    }
  }

  function dropLinkCode() {
    if (codeFromLink) code = '';

    codeFromLink = false;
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

    const flow = params.get('flow');
    const linkCode = params.get('code');

    // 코드는 주소창과 방문 기록에 남기지 않는다
    if (linkCode !== null) {
      const kept = new URLSearchParams([...params].filter(([key]) => key !== 'code'));

      history.replaceState(
        history.state,
        '',
        `${location.pathname}${kept.size ? `?${kept}` : ''}${location.hash}`
      );
    }

    challenge = accountLoginChallenge(params.get('login_challenge'));
    screen.run(() => start(flow, flow ? linkCode : null));
  });
</script>

<svelte:head>
  <title>{m.page_title_verification()}</title>
</svelte:head>

<CodeScreen
  kind="verification"
  {step}
  bind:email
  bind:code
  {codeFromLink}
  sentTo={screen.flow ? nodeValue(screen.flow, 'email') : ''}
  fieldErrors={screen.fieldErrors}
  notice={screen.notice}
  disabled={screen.disabled}
  loginHref={accountHref('login', null, challenge)}
  onsendemail={() => send({ method: 'code', email: email.trim() })}
  onsubmitcode={() => send({ method: 'code', code: code.trim() })}
  onresend={() => {
    dropLinkCode();
    send({ method: 'code', email: screen.flow ? nodeValue(screen.flow, 'email') : '' });
  }}
/>
