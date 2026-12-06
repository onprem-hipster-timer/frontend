<script lang="ts">
  import IconLoader2 from '@tabler/icons-svelte/icons/loader-2';
  import { onMount, tick } from 'svelte';
  import { TURNSTILE_SITE_KEY } from '$app/env/public';
  import GuestLoginScreen from '#lib/components/GuestLoginScreen.svelte';
  import LoginScreen from '#lib/components/LoginScreen.svelte';
  import SecondFactorScreen from '#lib/components/SecondFactorScreen.svelte';
  import TurnstileBox from '#lib/components/TurnstileBox.svelte';
  import {
    accountHref,
    accountLoginChallenge,
    accountLinkEmail,
    hasNode,
    loadFlow,
    submitFlow
  } from '#lib/account/auth.js';
  import { FlowScreen, focusFirstField } from '#lib/account/flow-screen.svelte.js';
  import { guestMeeting } from '#lib/account/guest.js';
  import { GuestStrand } from '#lib/account/guest-strand.svelte.js';
  import { settle, verificationUnavailableNotice } from '#lib/account/outcome.js';
  import { afterLogin, afterLoginStart } from '#lib/account/steps.js';
  import { Turnstile } from '#lib/account/turnstile.svelte.js';
  import { approvalReturn, secondFactorStep, sendVerified } from '#lib/account/two-factor.js';

  // 로그인 화면(KRATOS_LOGIN_UI_URL). Hydra가 login_challenge를 붙여 보낸다.
  // Google 계정 연결을 요청할 때는 Kratos가 주소에 flow만 붙여 보내고, login_challenge는 플로우에 있다
  let urlChallenge = $state<string | null>(null);

  let email = $state('');

  let password = $state('');

  let signedIn = $state(false);

  // 인가 요청이 만료되었거나 없어 이 화면으로는 로그인할 수 없다
  let requestExpired = $state(false);

  const screen = new FlowScreen(['identifier', 'password', 'totp_code', 'lookup_secret'], () =>
    start(null)
  );

  const challenge = $derived(screen.flow?.oauth2_login_challenge ?? urlChallenge ?? null);

  const linkEmail = $derived(screen.flow && accountLinkEmail(screen.flow));

  // 게스트를 받는 모임에서 시작한 로그인이면 그 모임
  const meeting = $derived(screen.flow && guestMeeting(screen.flow, TURNSTILE_SITE_KEY));

  // 2차 인증을 받는 플로우면 받을 방법. 등록하지 않은 계정이면 enrol이고 2차 인증 화면으로 간다
  const secondFactor = $derived(screen.flow && secondFactorStep(screen.flow));

  // 인증 앱 코드를 받는 단계에서 복구 코드를 골랐다
  let useRecoveryCode = $state(false);

  const codeMethod = $derived(
    secondFactor === 'lookup_secret' || (secondFactor === 'totp' && useRecoveryCode)
      ? 'lookup_secret'
      : secondFactor === 'totp'
        ? 'totp'
        : null
  );

  let code = $state('');

  // 2차 인증 제출에 실을 사람 확인. 사이트 키가 없으면 토큰 없이 보낸다
  const codeTurnstile = TURNSTILE_SITE_KEY ? new Turnstile(TURNSTILE_SITE_KEY) : null;

  // 모임 로그인인지는 플로우를 받아야 알 수 있어, 받기 전에는 어느 단계도 그리지 않는다
  const loading = $derived(
    (!screen.flow && !screen.notice && !requestExpired && !signedIn) || secondFactor === 'enrol'
  );

  // 게스트로 참여하는 폼. 처음 열 때 만들고, 회원 로그인으로 돌아갔다 와도 입력은 그대로다
  let guest = $state<{ strand: GuestStrand; turnstile: Turnstile } | null>(null);

  let guestOpen = $state(false);

  // 게스트를 받는 모임에서 시작한 로그인에서 이메일 폼을 열었다
  let emailOpen = $state(false);

  // refresh=true를 붙이면 세션 쿠키가 남은 브라우저에서도 로그인 플로우가 만들어진다
  async function start(id: string | null) {
    const res = await loadFlow(fetch, 'login', id, {
      refresh: 'true',
      login_challenge: challenge
    });

    const outcome = afterLoginStart(res, challenge);

    if (outcome.kind === 'request-expired') requestExpired = true;
    else await screen.apply(outcome);

    // 비밀번호로 로그인하던 플로우면 그 오류가 보이게 이메일 폼부터 연다
    if (screen.flow?.active === 'password') emailOpen = true;

    // 2차 인증을 등록하지 않은 계정은 등록부터 하고, 등록을 마치면 같은 인가 요청이나 승인 화면으로 돌아온다
    if (secondFactor === 'enrol') {
      const back = approvalReturn(screen.flow?.return_to ?? '', location.href);

      await screen.apply({
        kind: 'go',
        url: back
          ? accountHref('two-factor', null, null, { return_to: back })
          : accountHref('two-factor', null, challenge),
        replace: true
      });
    }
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

      const outcome = afterLogin(res, challenge, flow);

      if (outcome.kind === 'signed-in') signedIn = true;
      else await screen.apply(outcome);
    });
  }

  // 2차 인증 코드를 낸다. 제출마다 사람 확인의 새 토큰을 싣는다
  function submitCode() {
    const flow = screen.flow;

    const method = codeMethod;

    if (!flow || !method) return;

    screen.run(async () => {
      const value = code.replace(/\s/g, '');

      const res = await sendVerified(codeTurnstile, (token) =>
        submitFlow(
          fetch,
          flow,
          method === 'totp' ? { method, totp_code: value } : { method, lookup_secret: value },
          token
        )
      );

      if (!res) {
        screen.notice = verificationUnavailableNotice;

        return;
      }

      const outcome = afterLogin(res, challenge, flow);

      if (outcome.kind === 'signed-in') signedIn = true;
      else await screen.apply(outcome);
    });
  }

  async function switchCodeMethod() {
    useRecoveryCode = !useRecoveryCode;
    code = '';
    screen.notice = null;
    screen.fieldErrors = {};
    await tick();
    focusFirstField();
  }

  // Kratos가 422로 Google 주소를 준다. Google에서 돌아오면 Kratos가 이 플로우의 인가 요청을 이어 간다
  function google() {
    const flow = screen.flow;

    if (!flow) return;

    screen.startGoogle(async () => {
      await screen.apply(
        settle(await submitFlow(fetch, flow, { method: 'oidc', provider: 'google' }))
      );
    });
  }

  function openGuest() {
    if (!meeting) return;

    if (guest?.strand.meeting !== meeting) {
      const turnstile = new Turnstile(TURNSTILE_SITE_KEY);

      guest = { strand: new GuestStrand(meeting, turnstile, fetch), turnstile };
    }

    guestOpen = true;
  }

  function enterGuest() {
    const flow = screen.flow;

    const strand = guest?.strand;

    if (!flow || !strand) return;

    screen.run(async () => {
      const outcome = await strand.enter(flow);

      // 거절된 제출의 응답은 새 csrf_token을 가진 같은 플로우다. 안내는 게스트 폼이 맡는다
      if (outcome?.kind === 'flow') screen.flow = outcome.flow;
      else if (outcome) await screen.apply(outcome);
    });
  }

  onMount(() => {
    const params = new URLSearchParams(location.search);

    const id = params.get('flow');

    urlChallenge = accountLoginChallenge(params.get('login_challenge'));

    // 인가 요청 없이 로그인하면 앱이 토큰을 받으려고 비밀번호를 다시 묻는다. 앱의 로그인부터 시작한다
    if (!urlChallenge && !id) return location.replace(accountHref('login', null, null));

    screen.run(() => start(id));
  });
</script>

<svelte:head>
  <title>로그인 | 모모밋</title>
</svelte:head>

{#if loading}
  <main class="flex min-h-dvh items-center justify-center bg-background text-muted-foreground">
    <p role="status">
      <IconLoader2 size={32} stroke={2} class="animate-spin" aria-hidden="true" />
      <span class="sr-only">잠시만 기다려 주세요</span>
    </p>
  </main>
{:else if codeMethod && !signedIn && !requestExpired}
  <SecondFactorScreen
    method={codeMethod}
    bind:code
    fieldErrors={screen.fieldErrors}
    notice={screen.notice}
    disabled={screen.disabled}
    turnstileBox={codeTurnstile ? codeTurnstileBox : undefined}
    onswitch={secondFactor === 'totp' && screen.flow && hasNode(screen.flow, 'lookup_secret')
      ? switchCodeMethod
      : undefined}
    onsubmit={submitCode}
  />
{:else if guest && guestOpen && meeting && !requestExpired}
  {@const { strand, turnstile } = guest}
  <GuestLoginScreen
    bind:name={strand.name}
    bind:password={strand.password}
    kind={strand.kind}
    nameErrors={strand.nameErrors}
    passwordErrors={strand.passwordErrors}
    message={strand.message}
    notice={screen.notice}
    disabled={screen.disabled}
    onnameblur={() => strand.find()}
    onsubmit={enterGuest}
    onlogin={() => (guestOpen = false)}
  >
    {#snippet turnstileBox()}
      <TurnstileBox {turnstile} />
    {/snippet}
  </GuestLoginScreen>
{:else}
  <LoginScreen
    bind:email
    bind:password
    fieldErrors={screen.fieldErrors}
    notice={screen.notice}
    disabled={screen.disabled}
    {signedIn}
    expired={requestExpired}
    {linkEmail}
    registrationHref={accountHref('registration', null, challenge)}
    recoveryHref={accountHref('recovery', null, challenge)}
    google={screen.google}
    ongoogle={google}
    onguest={meeting && !linkEmail ? openGuest : undefined}
    bind:emailOpen
    onsubmit={submit}
  />
{/if}

{#snippet codeTurnstileBox()}
  {#if codeTurnstile}
    <TurnstileBox turnstile={codeTurnstile} />
  {/if}
{/snippet}
