<script lang="ts">
  import AccountFrame from '#lib/components/AccountFrame.svelte';
  import { Button } from '#lib/components/ui/button/index.js';
  import type { Notice } from '#lib/account/outcome.js';

  // 클라이언트 승인. 클라이언트가 내 계정으로 토큰을 받아도 되는지 묻는다
  type Props = {
    // 클라이언트 이름(client_name, 없으면 client_id). 인가 요청을 읽기 전이나 읽지 못했으면 빈 문자열
    client: string;
    // 계속하면 클라이언트가 할 수 있는 일
    grants: string[];
    notice?: Notice | null;
    disabled?: boolean;
    onaccept: () => void;
    ondeny: () => void;
  };

  let { client, grants, notice = null, disabled = false, onaccept, ondeny }: Props = $props();
</script>

<AccountFrame
  name={client}
  title={client ? '에 로그인' : '로그인'}
  lead={client ? `계속하면 ${client}에서 다음을 할 수 있습니다.` : undefined}
  {notice}
>
  {#if client}
    <ul class="flex flex-col gap-2 rounded-lg bg-muted px-4 py-3">
      {#each grants as grant (grant)}
        <li class="flex gap-2 wrap-anywhere break-keep">
          <span aria-hidden="true" class="text-primary">•</span>{grant}
        </li>
      {/each}
    </ul>
    <div class="flex flex-col gap-3">
      <Button class="h-12 text-base font-semibold" {disabled} onclick={onaccept}>계속하기</Button>
      <Button variant="outline" class="h-12 text-base" {disabled} onclick={ondeny}>취소</Button>
    </div>
  {/if}
</AccountFrame>
