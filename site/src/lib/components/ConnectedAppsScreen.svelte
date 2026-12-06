<script lang="ts">
  import IconAlertTriangle from '@tabler/icons-svelte/icons/alert-triangle';
  import AccountFrame from '#lib/components/AccountFrame.svelte';
  import GrantList from '#lib/components/GrantList.svelte';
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
        ? '내 모모밋 계정에 연결한 앱이에요.'
        : '연결한 앱이 없어요.\n다른 앱에서 모모밋 계정으로 로그인하면 여기에 보여요.'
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
            <p class="flex gap-3 text-sm wrap-anywhere break-keep">
              <IconAlertTriangle
                class="mt-[0.125em] size-[1.25em] shrink-0 text-primary"
                aria-hidden="true"
              />
              <span>
                <strong class="font-bold">누가 만든 앱인지 알 수 없어요.</strong>
                {app.declaredName
                  ? `앱이 적은 이름 ‘${app.declaredName}’도 지어낸 것일 수 있어요.`
                  : ''}
              </span>
            </p>
          {/if}
          {#if app.grants.length}
            <div class="text-sm">
              <GrantList grants={app.grants} label="할 수 있는 일" />
            </div>
          {/if}
          <p class="text-sm text-muted-foreground">연결한 날 {app.date}</p>
          {#if confirming === app.clientId}
            <div class="flex flex-col gap-2" role="group" aria-label="{app.name} 연결 끊기">
              <p class="text-sm break-keep text-destructive">
                끊으면 이 앱은 다시 로그인하기 전까지 내 계정을 쓸 수 없어요.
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
