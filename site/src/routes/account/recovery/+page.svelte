<script lang="ts">
  import { onMount, tick } from 'svelte';
  import CodeScreen from '#lib/components/CodeScreen.svelte';
  import {
    accountHref,
    accountLoginChallenge,
    appSignedIn,
    loadFlow,
    nodeValue,
    sessionEmail,
    submitFlow,
    type AuthResponse,
    type SubmitValues
  } from '#lib/account/auth.js';
  import { FlowScreen, focusFirstField } from '#lib/account/flow-screen.svelte.js';
  import { settle } from '#lib/account/outcome.js';
  import { afterRecovery, recoverSignedIn } from '#lib/account/steps.js';
  import { m } from '#lib/paraglide/messages.js';

  // 계정 복구 화면(KRATOS_RECOVERY_UI_URL). 메일로 받은 코드를 확인하면 비밀번호를 바꿀 설정 변경 화면으로 간다
  let challenge = $state<string | null>(null);

  let email = $state('');

  let code = $state('');

  // 브라우저에 세션이 있으면 복구 플로우가 만들어지지 않는다. 코드를 요청할 때 세션을 끝내고 플로우를 만든다
  let signedIn = $state(false);

  // 그 세션 계정의 이메일. 이 브라우저의 앱이 로그인되어 있을 때만 읽고, 모르면 빈 문자열
  let account = $state('');

  const screen = new FlowScreen(['email', 'code'], () => start(null));

  const step = $derived(screen.flow?.state === 'sent_email' ? 'sent_email' : 'choose_method');

  async function start(id: string | null) {
    const res = await loadFlow(fetch, 'recovery', id);

    if (res.body.error?.id === 'session_already_available') {
      signedIn = true;
      account = appSignedIn() ? ((await sessionEmail(fetch)) ?? '') : '';

      return;
    }

    await screen.apply(settle(res));
  }

  function send(request: () => Promise<AuthResponse>) {
    screen.run(async () => {
      const before = step;

      await screen.apply(afterRecovery(await request(), challenge));

      // 플로우를 받았으면 세션은 끝났다
      if (screen.flow) {
        signedIn = false;
        account = '';
      }

      if (step !== before) {
        await tick();
        focusFirstField();
      }
    });
  }

  function submit(values: SubmitValues) {
    const flow = screen.flow;

    if (flow) send(() => submitFlow(fetch, flow, values));
  }

  function sendEmail(address: string) {
    if (signedIn) {
      send(() => recoverSignedIn(fetch, address));
    } else {
      submit({ method: 'code', email: address });
    }
  }

  onMount(() => {
    const params = new URLSearchParams(location.search);

    challenge = accountLoginChallenge(params.get('login_challenge'));
    screen.run(() => start(params.get('flow')));
  });
</script>

<svelte:head>
  <title>{m.page_title_recovery()}</title>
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
  {account}
  loginHref={accountHref('login', null, challenge)}
  onsendemail={() => sendEmail(account || email.trim())}
  onsubmitcode={() => submit({ method: 'code', code: code.trim() })}
  onresend={() =>
    submit({ method: 'code', email: screen.flow ? nodeValue(screen.flow, 'email') : '' })}
/>
