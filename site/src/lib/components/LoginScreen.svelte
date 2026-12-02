<script lang="ts">
  import AccountField from '#lib/components/AccountField.svelte';
  import AccountFrame from '#lib/components/AccountFrame.svelte';
  import GoogleSignInButton from '#lib/components/GoogleSignInButton.svelte';
  import { Alert, AlertDescription } from '#lib/components/ui/alert/index.js';
  import { FieldSeparator } from '#lib/components/ui/field/index.js';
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
    // Google 버튼의 상태(GoogleSignInButton). null이면 auth가 Google 로그인을 켜지 않아 버튼을 두지 않는다
    google?: 'idle' | 'waiting' | 'starting' | null;
    ongoogle?: () => void;
    // Google 계정을 연결할 기존 계정의 이메일. 있으면 이메일 칸 대신 연결 안내를 두고 비밀번호만 받는다
    linkEmail?: string | null;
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
    google = null,
    ongoogle,
    linkEmail = null,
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
      {#if linkEmail}
        <Alert>
          <AlertDescription class="wrap-anywhere break-keep whitespace-pre-line">
            {`${linkEmail}(으)로 이미 가입된 계정이 있습니다.\n이 계정의 비밀번호로 로그인하면 Google 계정이 연결되고, 다음부터 Google로 로그인할 수 있습니다.`}
          </AlertDescription>
        </Alert>
      {:else}
        <AccountField
          id="email"
          label="이메일"
          type="email"
          inputmode="email"
          autocomplete="username"
          bind:value={email}
          errors={fieldErrors.identifier}
        />
      {/if}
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
      <Button type="submit" class="h-12 text-base font-semibold" {disabled}>
        {linkEmail ? '로그인하고 Google 연결' : '로그인'}
      </Button>
    </form>
    {#if !linkEmail && google}
      <div class="flex flex-col gap-4">
        <FieldSeparator class="md:*:data-[slot=field-separator-content]:bg-card">
          또는
        </FieldSeparator>
        <GoogleSignInButton state={google} {disabled} onclick={ongoogle} />
      </div>
    {/if}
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
