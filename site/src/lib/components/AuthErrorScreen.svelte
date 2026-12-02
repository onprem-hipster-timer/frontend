<script lang="ts">
  import AccountFrame from '#lib/components/AccountFrame.svelte';
  import { Button } from '#lib/components/ui/button/index.js';

  // Kratos가 플로우를 진행할 수 없을 때 보내는 화면
  type Props = {
    // Kratos가 저장한 오류의 id. 찾지 못했으면 빈 문자열
    errorId: string;
    // Kratos의 오류 설명(영어)
    detail: string;
    loginHref: string;
  };

  let { errorId, detail, loginHref }: Props = $props();

  const lead = '링크가 만료되었거나 올바르지 않습니다.\n처음부터 다시 시도해주세요.';
</script>

<AccountFrame title="인증 오류" {lead}>
  <Button href={loginHref} data-sveltekit-reload class="h-12 text-base font-semibold">
    로그인 화면으로
  </Button>

  {#if errorId}
    <section class="flex flex-col gap-1 rounded-lg bg-muted px-4 py-3 text-sm">
      <h2 class="font-medium">오류 ID</h2>
      <p class="font-mono wrap-anywhere select-all">{errorId}</p>
      <p class="text-muted-foreground">문의할 때 이 ID를 알려주세요.</p>
      {#if detail}
        <p lang="en" class="mt-2 wrap-anywhere text-muted-foreground">{detail}</p>
      {/if}
    </section>
  {/if}
</AccountFrame>
