<script lang="ts">
  import { onMount } from 'svelte';
  import ClientApprovalScreen from '#lib/components/ClientApprovalScreen.svelte';
  import { decideConsent, readConsentRequest, safeTarget } from '#lib/account/auth.js';
  import { errorNotice, type Notice } from '#lib/account/outcome.js';
  import { consentGrants } from '#lib/account/steps.js';

  // 클라이언트 승인 화면(CONSENT_UI_URL). 클라이언트 승인 서비스가 consent_challenge를 붙여 보낸다.
  // 로그인 화면에서 만든 Kratos 세션 쿠키로 요청하며, 사용자가 버튼을 누르기 전에는 결정을 보내지 않는다
  let challenge = '';

  let client = $state('');

  let grants = $state<string[]>([]);

  let notice = $state<Notice | null>(null);

  // 요청을 읽는 중, 결정을 보내는 중, 다른 주소로 가는 중
  let busy = $state(true);

  async function decide(accept: boolean) {
    if (busy) return;

    busy = true;

    const res = await decideConsent(fetch, challenge, accept);
    const target = res.status === 200 && safeTarget(res.body.redirect_to ?? '', location.href);

    // 결정을 보낸 화면은 다시 쓸 수 없으므로 방문 기록에 남기지 않는다
    if (target) return location.replace(target);

    notice = errorNotice(res);
    busy = false;
  }

  onMount(async () => {
    challenge = new URLSearchParams(location.search).get('consent_challenge') ?? '';

    const res = await readConsentRequest(fetch, challenge);

    if (res.status === 200) {
      client = res.body.client_name || res.body.client_id || '';
      grants = consentGrants(res.body.requested_scope ?? []);
    } else {
      notice = errorNotice(res);
    }

    busy = false;
  });
</script>

<svelte:head>
  <title>로그인 | momeet</title>
</svelte:head>

<ClientApprovalScreen
  {client}
  {grants}
  {notice}
  disabled={busy}
  onaccept={() => decide(true)}
  ondeny={() => decide(false)}
/>
