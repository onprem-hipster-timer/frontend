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
    optInGrant,
    urlClientGrants,
    type Grant,
    type OptInGrant
  } from '#lib/account/steps.js';
  import { approvalSecondFactorUrl, secondFactorMark } from '#lib/account/two-factor.js';
  import { m } from '#lib/paraglide/messages.js';

  // 클라이언트 승인 화면(CONSENT_UI_URL). 클라이언트 승인 서비스가 consent_challenge를 붙여 보낸다.
  // 로그인 화면에서 만든 Kratos 세션 쿠키로 요청하며, 사용자가 버튼을 누르기 전에는 결정을 보내지 않는다
  let challenge = '';

  let client = $state('');

  let scopes = $state<string[]>([]);

  let metadata = $state<ClientIdMetadata | null>(null);

  // 언어를 바꾸면 새 언어로 다시 만든다
  const grants = $derived<Grant[]>(
    metadata ? urlClientGrants(metadata, scopes) : consentGrants(scopes)
  );

  let write = $state(false);

  const optIns = $derived<OptInGrant[]>((metadata?.opt_in_requested ?? []).map(optInGrant));

  let optIn = $state<string[]>([]);

  let notice = $state<Notice | null>(null);

  // 요청을 읽는 중, 결정을 보내는 중, 다른 주소로 가는 중
  let busy = $state(true);

  // 2차 인증을 받고 돌아왔는데도 auth가 2차 인증을 요구했다. 다시 시도는 사용자가 누를 때만 간다
  let secondFactorFailed = $state(false);

  // client_id가 https 주소인 클라이언트는 2차 인증을 거친 계정이어야 한다. 받고 나면 같은 인가 요청으로 돌아온다
  function goSecondFactor() {
    busy = true;
    location.replace(approvalSecondFactorUrl(challenge, location.href));
  }

  async function decide(accept: boolean) {
    if (busy) return;

    busy = true;

    // 일정, 할 일, 약속을 바꾸는 권한과 켠 opt_in_requested는 client_id가 https 주소인 클라이언트를 허용할 때만 보낸다.
    // opt_in은 클라이언트가 opt_in_requested를 요청했을 때만 싣는다
    const res = await decideConsent(
      fetch,
      challenge,
      accept,
      metadata && accept ? write : undefined,
      metadata && accept && optIns.length ? optIn : undefined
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
      scopes = res.body.requested_scope ?? [];
      metadata = res.body.client_id_metadata ?? null;
      client = consentClientName(res.body);
    } else {
      notice = errorNotice(res);
    }

    busy = false;
  });
</script>

<svelte:head>
  <title>{m.page_title_login()}</title>
</svelte:head>

{#if secondFactorFailed}
  <AccountFrame
    title={m.login_title()}
    notice={{ text: m.consent_two_factor_failed(), tone: 'error' }}
  >
    <Button class="h-12 text-base font-bold" disabled={busy} onclick={goSecondFactor}>
      {m.action_retry()}
    </Button>
  </AccountFrame>
{:else}
  <ClientApprovalScreen
    {client}
    {grants}
    {metadata}
    bind:write
    {optIns}
    bind:optIn
    {notice}
    disabled={busy}
    onaccept={() => decide(true)}
    ondeny={() => decide(false)}
  />
{/if}
