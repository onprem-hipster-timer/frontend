<script lang="ts">
  import AccountFrame from '#lib/components/AccountFrame.svelte';
  import { Button } from '#lib/components/ui/button/index.js';
  import { m } from '#lib/paraglide/messages.js';

  // Kratos가 플로우를 진행할 수 없을 때 보내는 화면
  type Props = {
    // Kratos가 저장한 오류의 id. 찾지 못했으면 빈 문자열
    errorId: string;
    // Kratos의 오류 설명(영어)
    detail: string;
    loginHref: string;
  };

  let { errorId, detail, loginHref }: Props = $props();

  const lead = $derived(m.auth_error_lead());
</script>

<AccountFrame title={m.auth_error_title()} {lead}>
  <Button href={loginHref} data-sveltekit-reload class="h-12 text-base font-bold">
    {m.action_back_to_login()}
  </Button>

  {#if errorId}
    <section class="flex flex-col gap-1 rounded-lg bg-muted px-4 py-3 text-sm">
      <h2 class="font-medium">{m.auth_error_id_heading()}</h2>
      <p class="font-mono wrap-anywhere select-all">{errorId}</p>
      <p class="text-muted-foreground">{m.auth_error_id_hint()}</p>
      {#if detail}
        <p lang="en" class="mt-2 wrap-anywhere text-muted-foreground">{detail}</p>
      {/if}
    </section>
  {/if}
</AccountFrame>
