<script lang="ts">
  import IconLoader2 from '@tabler/icons-svelte/icons/loader-2';
  import { onMount } from 'svelte';
  import { TURNSTILE_SITE_KEY } from '$app/env/public';
  import AccountFrame from '#lib/components/AccountFrame.svelte';
  import TurnstileBox from '#lib/components/TurnstileBox.svelte';
  import TwoFactorScreen from '#lib/components/TwoFactorScreen.svelte';
  import { Button } from '#lib/components/ui/button/index.js';
  import {
    accountHref,
    hasNode,
    loadFlow,
    safeTarget,
    submitFlow,
    type SubmitValues
  } from '#lib/account/auth.js';
  import { FlowScreen } from '#lib/account/flow-screen.svelte.js';
  import { settle, verificationUnavailableNotice } from '#lib/account/outcome.js';
  import { Turnstile } from '#lib/account/turnstile.svelte.js';
  import {
    approvalReturn,
    hasRecoveryCodes,
    reauthUrl,
    recoveryCodes,
    secondFactorLoginUrl,
    sendVerified,
    totpSetup,
    twoFactorView
  } from '#lib/account/two-factor.js';

  // 2차 인증 화면. 설정 플로우로 인증 앱을 등록하고 복구 코드를 받으며, 등록한 계정은 새 기기 등록·새 복구 코드·끄기를 한다.
  // 주소에 받는 값: flow(설정 플로우), login_challenge(로그인 중 클라이언트가 요구해 온 경우. 마치면 그 인가 요청의 2차 인증으로 간다),
  // return_to(돌아갈 주소. 설정 플로우를 만들 때 Kratos에 넘겨 Kratos가 허용한 주소만 쓴다. 승인 화면이면 마친 뒤 그 화면으로 간다)
  let challenge = $state<string | null>(null);

  let returnTo = $state<string | null>(null);

  let code = $state('');

  // 로그인 중 클라이언트가 요구해 왔거나(login), 새 기기로 바꾸는 중(replace)이다
  let reason = $state<'login' | 'replace' | null>(null);

  // 인증 앱을 등록하고 복구 코드를 만드는 중이면 등록 화면을 그대로 둔다
  let enrolling = $state(false);

  // 보이는 복구 코드가 처음 등록에서 만든 것인지, 등록한 계정이 새로 받은 것인지
  let codesFor = $state<'enrol' | 'regenerate'>('enrol');

  // 등록을 마칠 때까지 보이는 QR 코드와 키
  let setup = $state<{ qr: string; secret: string } | null>(null);

  // Kratos가 허용한 돌아갈 주소. 복구 코드를 만든 응답부터는 플로우에 없어 처음 받은 값을 둔다
  let backTo = $state<string | null>(null);

  // 이 화면의 제출에 실을 사람 확인. 사이트 키가 없으면 토큰 없이 보낸다
  const turnstile = TURNSTILE_SITE_KEY ? new Turnstile(TURNSTILE_SITE_KEY) : null;

  const screen = new FlowScreen(['totp_code'], () => start(null));

  const view = $derived(screen.flow && (enrolling ? 'enrol' : twoFactorView(screen.flow)));

  const returnHref = $derived(!challenge && backTo ? safeTarget(backTo, location.href) : null);

  // 2차 인증을 요구한 승인 화면. 등록을 마치면 그 화면으로 돌아간다
  const approvalBack = $derived(
    !challenge && backTo ? approvalReturn(backTo, location.href) : null
  );

  // 다시 로그인한 뒤 돌아올 이 화면의 주소. 플로우가 있으면 그 플로우로 돌아온다
  function here(): string {
    const flow = screen.flow?.id;

    return flow
      ? new URL(accountHref('two-factor', flow, challenge), location.href).href
      : location.href;
  }

  // 받은 플로우의 QR 코드와 돌아갈 주소를 둔다
  function keep() {
    if (!screen.flow) return;

    setup = totpSetup(screen.flow) ?? setup;
    backTo = screen.flow.return_to ?? backTo;
  }

  async function start(id: string | null) {
    const res = await loadFlow(fetch, 'settings', id, { return_to: returnTo });

    const reauth = reauthUrl(res, here());

    await screen.apply(reauth ? { kind: 'go', url: reauth } : settle(res));

    keep();

    // 이미 인증 앱을 등록한 계정이면 로그인 중에 더 할 일이 없다
    if ((challenge || approvalBack) && screen.flow && twoFactorView(screen.flow) === 'manage') {
      await continueLogin();
    }
  }

  // 설정 플로우에 낸다. 제출마다 사람 확인의 새 토큰을 싣는다. Kratos가 받아들였으면 true
  async function send(values: SubmitValues): Promise<boolean> {
    const flow = screen.flow;

    if (!flow) return false;

    const res = await sendVerified(turnstile, (token) => submitFlow(fetch, flow, values, token));

    if (!res) {
      screen.notice = verificationUnavailableNotice;

      return false;
    }

    const reauth = reauthUrl(res, here());

    await screen.apply(reauth ? { kind: 'go', url: reauth } : settle(res));

    keep();

    return !reauth && res.status === 200;
  }

  async function continueLogin() {
    if (challenge) {
      await screen.apply({ kind: 'go', url: secondFactorLoginUrl(challenge), replace: true });
    } else if (approvalBack) {
      await screen.apply({ kind: 'go', url: approvalBack, replace: true });
    }
  }

  // 로그인 중이면 그 인가 요청의 2차 인증으로, 승인 화면에서 왔으면 그 화면으로 가고, 아니면 관리 화면에 마쳤다고 알린다
  async function finish(text: string) {
    if (challenge || approvalBack) return continueLogin();

    reason = null;
    screen.notice = { text, tone: 'info' };
  }

  function enrol() {
    screen.run(async () => {
      enrolling = true;

      try {
        if (!(await send({ method: 'totp', totp_code: code.replace(/\s/g, '') }))) return;

        code = '';

        const flow = screen.flow;

        // 복구 코드가 없으면 바로 만들어 보인다. 이미 있으면(새 기기로 바꾼 경우) 그대로 쓴다
        if (flow && !hasRecoveryCodes(flow)) {
          codesFor = 'enrol';
          await send({ method: 'lookup_secret', lookup_secret_regenerate: true });
        } else {
          await finish(reason === 'replace' ? '새 기기를 등록했습니다' : '2차 인증을 켰습니다');
        }
      } finally {
        enrolling = false;
      }
    });
  }

  function confirmCodes() {
    screen.run(async () => {
      if (await send({ method: 'lookup_secret', lookup_secret_confirm: true })) {
        await finish(codesFor === 'enrol' ? '2차 인증을 켰습니다' : '새 복구 코드를 저장했습니다');
      }
    });
  }

  function replace() {
    screen.run(async () => {
      if (await send({ method: 'totp', totp_unlink: true })) reason = 'replace';
    });
  }

  function regenerate() {
    screen.run(async () => {
      codesFor = 'regenerate';
      await send({ method: 'lookup_secret', lookup_secret_regenerate: true });
    });
  }

  // 인증 앱과 복구 코드를 차례로 지운다
  function turnOff() {
    screen.run(async () => {
      if (screen.flow && hasNode(screen.flow, 'totp_unlink')) {
        if (!(await send({ method: 'totp', totp_unlink: true }))) return;
      }

      if (screen.flow && hasRecoveryCodes(screen.flow)) {
        if (!(await send({ method: 'lookup_secret', lookup_secret_disable: true }))) return;
      }

      screen.notice = { text: '2차 인증을 껐습니다', tone: 'info' };
    });
  }

  onMount(() => {
    const params = new URLSearchParams(location.search);

    challenge = params.get('login_challenge');
    returnTo = params.get('return_to');
    reason = challenge ? 'login' : null;

    screen.run(() => start(params.get('flow')));
  });
</script>

<svelte:head>
  <title>2차 인증 | 모모밋</title>
</svelte:head>

{#if view}
  <TwoFactorScreen
    {view}
    {reason}
    {setup}
    bind:code
    codes={screen.flow ? recoveryCodes(screen.flow) : []}
    fieldErrors={screen.fieldErrors}
    notice={screen.notice}
    disabled={screen.disabled}
    {returnHref}
    turnstileBox={turnstile ? turnstileBox : undefined}
    onenrol={enrol}
    onconfirmcodes={confirmCodes}
    onreplace={replace}
    onregenerate={regenerate}
    onturnoff={turnOff}
  />
{:else if screen.notice}
  <!-- 설정 플로우를 받지 못했다 -->
  <AccountFrame title="2차 인증" notice={screen.notice}>
    <Button
      class="h-12 text-base font-bold"
      disabled={screen.busy}
      onclick={() => screen.run(() => start(null))}
    >
      다시 시도
    </Button>
  </AccountFrame>
{:else}
  <main class="flex min-h-dvh items-center justify-center bg-background text-muted-foreground">
    <p role="status">
      <IconLoader2 size={32} stroke={2} class="animate-spin" aria-hidden="true" />
      <span class="sr-only">잠시만 기다려 주세요</span>
    </p>
  </main>
{/if}

{#snippet turnstileBox()}
  {#if turnstile}
    <TurnstileBox {turnstile} />
  {/if}
{/snippet}
