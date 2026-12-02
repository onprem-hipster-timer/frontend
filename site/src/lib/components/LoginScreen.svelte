<script lang="ts">
  import AccountField from '#lib/components/AccountField.svelte';
  import AccountFrame from '#lib/components/AccountFrame.svelte';
  import { Button } from '#lib/components/ui/button/index.js';
  import type { FieldErrors, Notice } from '#lib/account/outcome.js';

  type Props = {
    email: string;
    password: string;
    fieldErrors?: FieldErrors;
    notice?: Notice | null;
    // 플로우를 받기 전이거나 제출 중이면 제출할 수 없다
    disabled?: boolean;
    // login_challenge 없이 연 화면에서 로그인을 마쳤다
    signedIn?: boolean;
    registrationHref: string;
    recoveryHref: string;
    onsubmit: () => void;
  };

  let {
    email = $bindable(),
    password = $bindable(),
    fieldErrors = {},
    notice = null,
    disabled = false,
    signedIn = false,
    registrationHref,
    recoveryHref,
    onsubmit
  }: Props = $props();
</script>

<AccountFrame
  title="로그인"
  lead={signedIn ? '로그인했습니다' : '일상을 계획하고 기록하세요'}
  notice={signedIn ? null : notice}
>
  {#if !signedIn}
    <form
      class="flex flex-col gap-4"
      novalidate
      onsubmit={(event) => {
        event.preventDefault();
        onsubmit();
      }}
    >
      <AccountField
        id="email"
        label="이메일"
        type="email"
        inputmode="email"
        autocomplete="username"
        bind:value={email}
        errors={fieldErrors.identifier}
      />
      <AccountField
        id="password"
        label="비밀번호"
        type="password"
        autocomplete="current-password"
        bind:value={password}
        errors={fieldErrors.password}
      />
      <a
        href={recoveryHref}
        class="self-end text-sm text-primary underline-offset-4 hover:underline"
      >
        비밀번호를 잊으셨나요?
      </a>
      <Button type="submit" class="h-12 text-base font-semibold" {disabled}>로그인</Button>
    </form>
  {/if}

  {#snippet footer()}
    {#if !signedIn}
      <p class="text-muted-foreground">
        계정이 없으신가요?
        <a
          href={registrationHref}
          class="ml-1 font-medium text-primary underline-offset-4 hover:underline"
        >
          회원가입
        </a>
      </p>
    {/if}
  {/snippet}
</AccountFrame>
