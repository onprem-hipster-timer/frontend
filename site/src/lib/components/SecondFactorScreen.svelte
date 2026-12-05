<script lang="ts">
  import type { Snippet } from 'svelte';
  import AccountField from '#lib/components/AccountField.svelte';
  import AccountFrame from '#lib/components/AccountFrame.svelte';
  import { Button } from '#lib/components/ui/button/index.js';
  import type { FieldErrors, Notice } from '#lib/account/outcome.js';

  // 로그인의 2차 인증 단계. 인증 앱의 코드나 복구 코드 하나를 받는다.
  // 모임에서 시작한 로그인도 작은 휴대폰에서 스크롤 없이 보이도록 칸 하나, 사람 확인 상자, 버튼, 방법을 바꾸는 링크만 둔다
  type Props = {
    // totp는 인증 앱의 코드, lookup_secret은 복구 코드다
    method: 'totp' | 'lookup_secret';
    code: string;
    fieldErrors?: FieldErrors;
    notice?: Notice | null;
    disabled?: boolean;
    // 사람 확인 상자(TurnstileBox). Turnstile을 쓰지 않으면 없다
    turnstileBox?: Snippet;
    // 다른 방법으로 바꾼다. 플로우에 다른 방법이 없으면 없다
    onswitch?: () => void;
    onsubmit: () => void;
  };

  let {
    method,
    code = $bindable(),
    fieldErrors = {},
    notice = null,
    disabled = false,
    turnstileBox,
    onswitch,
    onsubmit
  }: Props = $props();

  const totp = $derived(method === 'totp');
</script>

<!-- 할 일은 lead가 말하므로 알림에는 오류만 보인다 -->
<AccountFrame
  title="2차 인증"
  lead={totp
    ? '인증 앱에 표시된 6자리 코드를 입력해주세요'
    : '보관해 둔 복구 코드 하나를 입력해주세요'}
  notice={notice?.tone === 'error' ? notice : null}
  footer={onswitch ? switcher : undefined}
>
  <form
    class="flex flex-col gap-4"
    novalidate
    onsubmit={(event) => {
      event.preventDefault();
      onsubmit();
    }}
  >
    <AccountField
      id={method === 'totp' ? 'totp_code' : 'lookup_secret'}
      label={totp ? '인증 앱 코드' : '복구 코드'}
      type="text"
      inputmode={totp ? 'numeric' : undefined}
      autocomplete={totp ? 'one-time-code' : 'off'}
      bind:value={code}
      errors={fieldErrors[method === 'totp' ? 'totp_code' : 'lookup_secret']}
    />
    {@render turnstileBox?.()}
    <Button type="submit" class="h-12 text-base font-bold" {disabled}>로그인</Button>
  </form>
</AccountFrame>

{#snippet switcher()}
  <p class="text-muted-foreground">
    {#if totp}인증 앱을 쓸 수 없나요?{/if}
    <button
      type="button"
      class="ml-1 font-medium text-primary underline-offset-4 hover:underline"
      {disabled}
      onclick={onswitch}
    >
      {totp ? '복구 코드로 로그인' : '인증 앱 코드로 로그인'}
    </button>
  </p>
{/snippet}
