<script lang="ts">
  import type { Snippet } from 'svelte';
  import AccountField from '#lib/components/AccountField.svelte';
  import AccountFrame from '#lib/components/AccountFrame.svelte';
  import { Button } from '#lib/components/ui/button/index.js';
  import type { Notice } from '#lib/account/outcome.js';
  import { m } from '#lib/paraglide/messages.js';

  // 게스트로 참여하는 화면: 닉네임, 비밀번호, 사람 확인 상자, 거절 안내, 들어가기. 앱의 게스트 폼과 같고, 약관 동의는 들어간 뒤 앱에서 받는다
  type Props = {
    name: string;
    password: string;
    // 닉네임을 찾은 결과. known은 이미 참여한 닉네임, new는 처음 쓰는 닉네임, null은 아직 모른다
    kind?: 'known' | 'new' | null;
    nameErrors?: string[];
    passwordErrors?: string[];
    // 폼 아래의 거절 안내
    message?: string | null;
    // 화면 위의 알림(플로우 만료, 연결 실패)
    notice?: Notice | null;
    disabled?: boolean;
    // 사람 확인 상자
    turnstileBox: Snippet;
    onnameblur: () => void;
    onsubmit: () => void;
    // 회원 로그인으로 돌아간다
    onlogin: () => void;
  };

  let {
    name = $bindable(),
    password = $bindable(),
    kind = null,
    nameErrors = [],
    passwordErrors = [],
    message = null,
    notice = null,
    disabled = false,
    turnstileBox,
    onnameblur,
    onsubmit,
    onlogin
  }: Props = $props();
</script>

<AccountFrame title={m.login_join_as_guest()} lead={m.guest_lead()} {notice} trust>
  <form
    class="flex flex-col gap-4"
    novalidate
    onsubmit={(event) => {
      event.preventDefault();
      onsubmit();
    }}
  >
    <AccountField
      id="guest-name"
      label={m.guest_name_label()}
      type="text"
      autocomplete="username"
      placeholder={m.guest_name_placeholder()}
      hint={kind === 'known' ? m.guest_name_known_hint() : undefined}
      bind:value={name}
      errors={nameErrors}
      onblur={onnameblur}
    />
    <AccountField
      id="guest-password"
      label={m.field_password()}
      type="password"
      autocomplete={kind === 'new' ? 'new-password' : 'current-password'}
      hint={kind === 'new' ? m.guest_password_new_hint() : undefined}
      bind:value={password}
      errors={passwordErrors}
    />
    {@render turnstileBox()}
    {#if message}
      <p role="alert" class="text-sm break-keep text-destructive">{message}</p>
    {/if}
    <Button type="submit" class="h-12 text-base font-bold" {disabled}>
      {kind === 'new' ? m.guest_submit_new() : m.guest_submit_known()}
    </Button>
  </form>

  {#snippet footer()}
    <p class="text-muted-foreground">
      {m.have_account_question()}
      <button
        type="button"
        class="ml-1 font-medium text-primary underline-offset-4 hover:underline"
        onclick={onlogin}
      >
        {m.action_sign_in()}
      </button>
    </p>
  {/snippet}
</AccountFrame>
