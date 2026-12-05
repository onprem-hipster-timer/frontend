<script lang="ts">
  import IconAlertTriangle from '@tabler/icons-svelte/icons/alert-triangle';
  import AccountFrame from '#lib/components/AccountFrame.svelte';
  import { Button } from '#lib/components/ui/button/index.js';
  import type { Notice } from '#lib/account/outcome.js';
  import type { ConnectedApp } from '#lib/account/steps.js';

  // 연결된 앱(/account/connected-apps). 내 계정으로 로그인한 앱마다 이름, 할 수 있는 일, 연결한 날을 보이고 연결을 끊는다
  type Props = {
    // auth가 준 차례의 앱(connectedApp). 목록을 읽지 못했으면 null
    apps: ConnectedApp[] | null;
    notice?: Notice | null;
    disabled?: boolean;
    // 돌아갈 주소. 없으면 돌아가기 링크를 두지 않는다
    returnHref?: string | null;
    ondisconnect: (clientId: string) => void;
    onretry: () => void;
  };

  let {
    apps,
    notice = null,
    disabled = false,
    returnHref = null,
    ondisconnect,
    onretry
  }: Props = $props();

  // 연결 끊기를 한 번 더 확인하는 앱의 client_id
  let confirming = $state<string | null>(null);

  const lead = $derived(
    apps === null
      ? undefined
      : apps.length
        ? '모모밋 계정으로 로그인한 앱입니다.'
        : '연결된 앱이 없습니다.\n다른 앱에서 모모밋 계정으로 로그인하면 여기에 나옵니다.'
  );
</script>

<AccountFrame title="연결된 앱" {lead} {notice} footer={returnHref ? back : undefined}>
  {#if apps === null}
    <Button class="h-12 text-base font-bold" {disabled} onclick={onretry}>다시 시도</Button>
  {:else if apps.length}
    <ul class="flex flex-col gap-3" aria-label="연결된 앱">
      {#each apps as app (app.clientId)}
        <li class="flex flex-col gap-3 rounded-lg border p-4">
          <h2 class="text-base font-bold wrap-anywhere">{app.name}</h2>
          <!-- 앱이 밝힌 이름은 누구인지 확인한 이름이 아니므로 이름 자리에 쓰지 않는다 -->
          {#if app.unverified}
            <p class="flex gap-2 text-sm wrap-anywhere break-keep">
              <IconAlertTriangle class="mt-0.5 size-4 shrink-0 text-primary" aria-hidden="true" />
              <span>
                <strong class="font-bold">확인되지 않은 앱입니다.</strong>
                {app.declaredName ? `앱이 밝힌 이름은 ‘${app.declaredName}’입니다.` : ''}
              </span>
            </p>
          {/if}
          {#if app.grants.length}
            <ul class="flex flex-col gap-1 text-sm" aria-label="할 수 있는 일">
              {#each app.grants as grant (grant)}
                <li class="flex gap-2 wrap-anywhere break-keep">
                  <span aria-hidden="true" class="text-primary">•</span>{grant}
                </li>
              {/each}
            </ul>
          {/if}
          <p class="text-sm text-muted-foreground">연결한 날 {app.date}</p>
          {#if confirming === app.clientId}
            <div class="flex flex-col gap-2" role="group" aria-label="{app.name} 연결 끊기">
              <p class="text-sm break-keep text-destructive">
                끊으면 이 앱은 다시 허락하기 전에는 로그인할 수 없습니다.
              </p>
              <div class="grid grid-cols-2 gap-2">
                <Button variant="ghost" class="h-10" {disabled} onclick={() => (confirming = null)}>
                  취소
                </Button>
                <Button
                  variant="destructive"
                  class="h-10 font-bold"
                  {disabled}
                  onclick={() => {
                    confirming = null;
                    ondisconnect(app.clientId);
                  }}
                >
                  끊기
                </Button>
              </div>
            </div>
          {:else}
            <Button
              variant="ghost"
              class="h-10 text-destructive"
              {disabled}
              onclick={() => (confirming = app.clientId)}
            >
              연결 끊기
            </Button>
          {/if}
        </li>
      {/each}
    </ul>
  {/if}
</AccountFrame>

{#snippet back()}
  <a href={returnHref} class="font-medium text-primary underline-offset-4 hover:underline">
    돌아가기
  </a>
{/snippet}
