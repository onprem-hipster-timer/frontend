<script lang="ts">
  import AccountField from '#lib/components/AccountField.svelte';
  import AccountFrame from '#lib/components/AccountFrame.svelte';
  import { Button } from '#lib/components/ui/button/index.js';
  import { confirmPasswordErrors, type FieldErrors, type Notice } from '#lib/account/outcome.js';

  // 계정 복구로 본인을 확인한 뒤 새 비밀번호를 받는 화면(설정 플로우)
  type Props = {
    // 비밀번호 관리자가 어느 계정의 비밀번호인지 알도록 숨은 칸에 넣는다
    account: string;
    password: string;
    fieldErrors?: FieldErrors;
    notice?: Notice | null;
    disabled?: boolean;
    // 비밀번호를 바꿨다
    done?: boolean;
    // 이 브라우저의 앱이 로그인되어 있다. 바꾼 뒤 로그인 대신 앱으로 돌아가게 한다
    appSignedIn?: boolean;
    // 계정 복구로 만든 세션이 없어 바꿀 수 없다
    needsRecovery?: boolean;
    loginHref: string;
    recoveryHref: string;
    onsubmit: () => void;
  };

  let {
    account,
    password = $bindable(),
    fieldErrors = {},
    notice = null,
    disabled = false,
    done = false,
    appSignedIn = false,
    needsRecovery = false,
    loginHref,
    recoveryHref,
    onsubmit
  }: Props = $props();

  let confirm = $state('');

  // 확인 칸은 auth로 보내지 않고 이 화면에서만 맞춰 본다
  let confirmErrors = $state<string[]>([]);

  function submit(event: SubmitEvent) {
    event.preventDefault();
    confirmErrors = confirmPasswordErrors(password, confirm);

    if (confirmErrors.length === 0) onsubmit();
  }
</script>

<!-- 본인 확인을 마쳤다는 안내(1060001)는 lead가 하므로 알림에는 오류만 보인다 -->
<AccountFrame
  title="비밀번호 변경"
  lead={done
    ? '비밀번호를 바꿨습니다. 다른 기기의 로그인은 끊겼습니다.'
    : '새 비밀번호를 입력해주세요.'}
  notice={done || notice?.tone !== 'error' ? null : notice}
>
  {#if done && appSignedIn}
    <Button href="/#/" data-sveltekit-reload class="h-12 text-base font-semibold">
      모모밋으로 돌아가기
    </Button>
  {:else if done}
    <Button href={loginHref} data-sveltekit-reload class="h-12 text-base font-semibold">
      로그인
    </Button>
  {:else if needsRecovery}
    <Button href={recoveryHref} class="h-12 text-base font-semibold">비밀번호 재설정</Button>
  {:else}
    <form class="flex flex-col gap-4" novalidate onsubmit={submit}>
      <input type="email" name="email" autocomplete="username" value={account} readonly hidden />
      <AccountField
        id="password"
        label="새 비밀번호"
        type="password"
        autocomplete="new-password"
        hint="8자 이상"
        bind:value={password}
        errors={fieldErrors.password}
      />
      <AccountField
        id="password-confirm"
        label="새 비밀번호 확인"
        type="password"
        autocomplete="new-password"
        bind:value={confirm}
        errors={confirmErrors}
      />
      <Button type="submit" class="mt-2 h-12 text-base font-semibold" {disabled}>
        비밀번호 변경
      </Button>
    </form>
  {/if}

  {#snippet footer()}
    {#if !done}
      <a
        href={loginHref}
        data-sveltekit-reload
        class="font-medium text-primary underline-offset-4 hover:underline"
      >
        로그인 화면으로
      </a>
      {#if !needsRecovery}
        <a href={recoveryHref} class="text-muted-foreground underline-offset-4 hover:underline">
          비밀번호 재설정
        </a>
      {/if}
    {/if}
  {/snippet}
</AccountFrame>
