<script lang="ts">
  import IconLoader2 from '@tabler/icons-svelte/icons/loader-2';
  import { onMount } from 'svelte';
  import ConnectedAppsScreen from '#lib/components/ConnectedAppsScreen.svelte';
  import {
    readApprovals,
    readSession,
    sameOriginTarget,
    withdrawApproval,
    type Approval,
    type AuthResponse
  } from '#lib/account/auth.js';
  import { errorNotice, type Notice } from '#lib/account/outcome.js';
  import { connectedApp, type ConnectedApp } from '#lib/account/steps.js';
  import { reauthUrl } from '#lib/account/two-factor.js';
  import { m } from '#lib/paraglide/messages.js';

  // 연결된 앱 화면. 로그인 화면에서 만든 Kratos 세션 쿠키로 승인한 클라이언트를 읽고, 사용자가 고른 클라이언트의 승인을 철회한다.
  // 주소에 받는 값: return_to(돌아갈 주소. 이 사이트와 같은 출처의 주소만 쓴다)
  let approvals = $state<Approval[] | null>(null);

  // 언어를 바꾸면 새 언어로 다시 만든다
  const apps = $derived<ConnectedApp[] | null>(approvals?.map(connectedApp) ?? null);

  let notice = $state<Notice | null>(null);

  // 요청을 보내는 중이거나 로그인하러 가는 중
  let busy = $state(false);

  let returnHref = $state<string | null>(null);

  let leaving = false;

  // 요청 하나를 보낸다. 이미 보내는 중이면 무시한다
  async function run(task: () => Promise<void>) {
    if (busy) return;

    busy = true;

    try {
      await task();
    } finally {
      busy = leaving;
    }
  }

  function forbidden(res: AuthResponse): boolean {
    return res.status === 403 && res.body.error?.id === 'consent_forbidden';
  }

  // 세션이 없거나 2차 인증을 마치지 않았으면 Kratos의 로그인을 거쳐 이 화면으로 돌아온다
  async function signIn() {
    const session = await readSession(fetch);

    const url = reauthUrl(session, location.href);

    if (!url) {
      notice = errorNotice(session);

      return;
    }

    leaving = true;
    location.assign(url);
  }

  async function load() {
    const res = await readApprovals(fetch);

    if (res.status === 200) approvals = res.body.approvals ?? [];
    else if (forbidden(res)) await signIn();
    else notice = errorNotice(res);
  }

  function retry() {
    run(async () => {
      notice = null;
      await load();
    });
  }

  function disconnect(clientId: string) {
    run(async () => {
      const app = apps?.find((item) => item.clientId === clientId);

      const res = await withdrawApproval(fetch, clientId);

      if (forbidden(res)) return signIn();

      if (res.status !== 204) {
        notice = errorNotice(res);

        return;
      }

      approvals = approvals?.filter((item) => item.client_id !== clientId) ?? null;
      notice = {
        text: m.connected_apps_disconnected({ name: app?.name ?? clientId }),
        tone: 'info'
      };

      // 다른 곳에서 바뀐 것까지 반영한다. 다시 읽지 못하면 지금 목록을 둔다
      const again = await readApprovals(fetch);

      if (again.status === 200) approvals = again.body.approvals ?? [];
    });
  }

  onMount(() => {
    const back = new URLSearchParams(location.search).get('return_to');

    returnHref = back && sameOriginTarget(back, location.href);

    run(load);
  });
</script>

<svelte:head>
  <title>{m.page_title_connected_apps()}</title>
</svelte:head>

{#if apps !== null || notice}
  <ConnectedAppsScreen
    {apps}
    {notice}
    disabled={busy}
    {returnHref}
    ondisconnect={disconnect}
    onretry={retry}
  />
{:else}
  <main class="flex min-h-dvh items-center justify-center bg-background text-muted-foreground">
    <p role="status">
      <IconLoader2 size={32} stroke={2} class="animate-spin" aria-hidden="true" />
      <span class="sr-only">{m.loading_wait()}</span>
    </p>
  </main>
{/if}
