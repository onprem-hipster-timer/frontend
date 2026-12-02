<script lang="ts">
  import { onMount } from 'svelte';
  import NewPasswordScreen from '#lib/components/NewPasswordScreen.svelte';
  import {
    accountHref,
    accountLoginChallenge,
    loadFlow,
    submitFlow,
    type AuthResponse
  } from '#lib/account/auth.js';
  import { FlowScreen } from '#lib/account/flow-screen.svelte.js';
  import { afterSettings } from '#lib/account/steps.js';

  // 설정 변경 화면(KRATOS_SETTINGS_UI_URL). 계정 복구 화면이 보낸 설정 플로우(?flow=)로 비밀번호를 바꾼다
  let challenge = $state<string | null>(null);

  let password = $state('');

  // 계정 복구로 만든 세션이 없어 비밀번호를 바꿀 수 없다
  let needsRecovery = $state(false);

  // 앱이 저장한 로그인 토큰이 있는지. 토큰은 암호화되어 있어 키만 본다(lib/core/auth/oauth/oauth_token_store.dart의 oauthTokensKey)
  let appSignedIn = $state(false);

  const screen = new FlowScreen(['password'], () => start(null));

  async function handle(res: AuthResponse) {
    const outcome = afterSettings(res);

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

    try {
      appSignedIn = localStorage.getItem('FlutterSecureStorage.momeet.oauth_tokens') !== null;
    } catch {
      // 저장소를 쓸 수 없으면 로그인 버튼을 보인다
    }

    screen.run(() => start(params.get('flow')));
  });
</script>

<svelte:head>
  <title>비밀번호 변경 | momeet</title>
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
