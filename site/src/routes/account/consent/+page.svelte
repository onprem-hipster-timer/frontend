<script lang="ts">
  import { onMount } from 'svelte';
  import AccountFrame from '#lib/components/AccountFrame.svelte';
  import ClientApprovalScreen from '#lib/components/ClientApprovalScreen.svelte';
  import { Button } from '#lib/components/ui/button/index.js';
  import {
    decideConsent,
    readConsentRequest,
    safeTarget,
    type ClientIdMetadata
  } from '#lib/account/auth.js';
  import { errorNotice, type Notice } from '#lib/account/outcome.js';
  import {
    consentClientName,
    consentGrants,
    urlClientGrants,
    type Grant
  } from '#lib/account/steps.js';
  import { approvalSecondFactorUrl, secondFactorMark } from '#lib/account/two-factor.js';

  // 클라이언트 승인 화면(CONSENT_UI_URL). 클라이언트 승인 서비스가 consent_challenge를 붙여 보낸다.
  // 로그인 화면에서 만든 Kratos 세션 쿠키로 요청하며, 사용자가 버튼을 누르기 전에는 결정을 보내지 않는다
  let challenge = '';

  let client = $state('');

  let grants = $state<Grant[]>([]);

  let metadata = $state<ClientIdMetadata | null>(null);

  let write = $state(false);

  let notice = $state<Notice | null>(null);

  // 요청을 읽는 중, 결정을 보내는 중, 다른 주소로 가는 중
  let busy = $state(true);

  // 2차 인증을 받고 돌아왔는데도 auth가 2차 인증을 요구했다. 다시 시도는 사용자가 누를 때만 간다
  let secondFactorFailed = $state(false);

  // client_id가 https 주소인 클라이언트는 10분 안에 마친 2차 인증이 있어야 한다. 받고 나면 같은 인가 요청으로 돌아온다
  function goSecondFactor() {
    busy = true;
    location.replace(approvalSecondFactorUrl(challenge, location.href));
  }

  async function decide(accept: boolean) {
    if (busy) return;

    busy = true;

    // 일정과 할 일을 바꾸는 권한은 client_id가 https 주소인 클라이언트를 허용할 때만 보낸다
    const res = await decideConsent(
      fetch,
      challenge,
      accept,
      metadata && accept ? write : undefined
    );

    if (accept && res.body.error?.id === 'second_factor_required') return goSecondFactor();

    const target = res.status === 200 && safeTarget(res.body.redirect_to ?? '', location.href);

    // 결정을 보낸 화면은 다시 쓸 수 없으므로 방문 기록에 남기지 않는다
    if (target) return location.replace(target);

    notice = errorNotice(res);
    busy = false;
  }

  onMount(async () => {
    const params = new URLSearchParams(location.search);

    challenge = params.get('consent_challenge') ?? '';

    const res = await readConsentRequest(fetch, challenge);

    if (res.body.error?.id === 'second_factor_required') {
      // 2차 인증을 받고 돌아온 주소면 다시 보내지 않고 알린다
      if (!params.has(secondFactorMark)) return goSecondFactor();

      secondFactorFailed = true;
    } else if (res.status === 200) {
      const scopes = res.body.requested_scope ?? [];

      metadata = res.body.client_id_metadata ?? null;
      client = consentClientName(res.body);
      grants = metadata ? urlClientGrants(metadata, scopes) : consentGrants(scopes);
    } else {
      notice = errorNotice(res);
    }

    busy = false;
  });
</script>

<svelte:head>
  <title>로그인 | 모모밋</title>
</svelte:head>

{#if secondFactorFailed}
  <AccountFrame
    title="로그인"
    notice={{ text: '2차 인증을 확인하지 못했어요. 다시 시도해 주세요.', tone: 'error' }}
  >
    <Button class="h-12 text-base font-bold" disabled={busy} onclick={goSecondFactor}>
      다시 시도
    </Button>
  </AccountFrame>
{:else}
  <ClientApprovalScreen
    {client}
    {grants}
    {metadata}
    bind:write
    {notice}
    disabled={busy}
    onaccept={() => decide(true)}
    ondeny={() => decide(false)}
  />
{/if}
