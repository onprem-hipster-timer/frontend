<script lang="ts">
  import { onMount } from 'svelte';
  import NewPasswordScreen from '#lib/components/NewPasswordScreen.svelte';
  import {
    accountHref,
    accountLoginChallenge,
    appSignedIn as isAppSignedIn,
    loadFlow,
    submitFlow,
    type AuthResponse
  } from '#lib/account/auth.js';
  import { FlowScreen } from '#lib/account/flow-screen.svelte.js';
  import { afterSettings } from '#lib/account/steps.js';
  import { m } from '#lib/paraglide/messages.js';

  // 설정 변경 화면(KRATOS_SETTINGS_UI_URL). 계정 복구 화면이 보낸 설정 플로우(?flow=)로 비밀번호를 바꾼다
  let challenge = $state<string | null>(null);

  let password = $state('');

  // 계정 복구로 만든 세션이 없어 비밀번호를 바꿀 수 없다
  let needsRecovery = $state(false);

  // 이 브라우저의 앱이 로그인되어 있는지. 아니면 로그인 버튼을 보인다
  let appSignedIn = $state(false);

  const screen = new FlowScreen(['password'], () => start(null));

  async function handle(res: AuthResponse) {
    const outcome = afterSettings(res, location.href);

    if (outcome.kind === 'recover') {
      needsRecovery = true;
      screen.notice = outcome.notice;
    } else {
      await screen.apply(outcome);
    }
  }

  async function start(id: string | null) {
    await handle(await loadFlow(fetch, 'settings', id));
  }

  function submit() {
    const flow = screen.flow;

    if (!flow) return;

    screen.run(async () => {
      await handle(await submitFlow(fetch, flow, { method: 'password', password }));
    });
  }

  onMount(() => {
    const params = new URLSearchParams(location.search);

    challenge = accountLoginChallenge(params.get('login_challenge'));

    appSignedIn = isAppSignedIn();

    screen.run(() => start(params.get('flow')));
  });
</script>

<svelte:head>
  <title>{m.page_title_settings()}</title>
</svelte:head>

<NewPasswordScreen
  account={screen.flow?.identity?.traits?.email ?? ''}
  bind:password
  fieldErrors={screen.fieldErrors}
  notice={screen.notice}
  disabled={screen.disabled}
  done={screen.flow?.state === 'success'}
  {appSignedIn}
  {needsRecovery}
  loginHref={accountHref('login', null, challenge)}
  recoveryHref={accountHref('recovery', null, challenge)}
  onsubmit={submit}
/>
