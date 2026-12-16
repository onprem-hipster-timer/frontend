<script lang="ts">
  import IconLink from '@tabler/icons-svelte/icons/link';
  import { tick } from 'svelte';
  import AccountField from '#lib/components/AccountField.svelte';
  import AccountFrame from '#lib/components/AccountFrame.svelte';
  import GoogleSignInButton from '#lib/components/GoogleSignInButton.svelte';
  import { Alert, AlertDescription } from '#lib/components/ui/alert/index.js';
  import { FieldSeparator } from '#lib/components/ui/field/index.js';
  import { Button } from '#lib/components/ui/button/index.js';
  import type { FieldErrors, Notice } from '#lib/account/outcome.js';
  import { m } from '#lib/paraglide/messages.js';

  type Props = {
    email: string;
    password: string;
    fieldErrors?: FieldErrors;
    notice?: Notice | null;
    // 플로우를 받기 전이거나 제출 중이면 제출할 수 없다
    disabled?: boolean;
    // login_challenge 없이 연 화면에서 로그인을 마쳤다
    signedIn?: boolean;
    // 인가 요청이 만료되었거나 없어 앱에서 로그인을 다시 시작해야 한다
    expired?: boolean;
    registrationHref: string;
    recoveryHref: string;
    // Google 버튼의 상태(GoogleSignInButton). null이면 auth가 Google 로그인을 켜지 않아 버튼을 두지 않는다
    google?: 'idle' | 'waiting' | 'starting' | null;
    ongoogle?: () => void;
    // Google 계정을 연결할 기존 계정의 이메일. 있으면 이메일 칸 대신 연결 안내를 두고 비밀번호만 받는다
    linkEmail?: string | null;
    // 게스트를 받는 모임에서 시작한 로그인이면 게스트로 참여하는 폼을 연다. 있으면 입력 칸 없이 참여 방법부터 고르게 한다
    onguest?: () => void;
    // 참여 방법 중 이메일로 로그인을 골라 이메일 폼을 열었다
    emailOpen?: boolean;
    onsubmit: () => void;
  };

  let {
    email = $bindable(),
    password = $bindable(),
    fieldErrors = {},
    notice = null,
    disabled = false,
    signedIn = false,
    expired = false,
    registrationHref,
    recoveryHref,
    google = null,
    ongoogle,
    linkEmail = null,
    onguest,
    emailOpen = $bindable(false),
    onsubmit
  }: Props = $props();

  // 게스트를 받는 모임에서 시작한 로그인은 참여 방법(게스트, Google, 이메일)을 고르는 단계와 이메일 폼 단계로 나눈다.
  // 작은 휴대폰에서도 단계마다 스크롤 없이 보이도록 이메일 폼 단계에는 안내 문구와 회원가입 링크를 두지 않는다
  const steps = $derived(!signedIn && !expired && !linkEmail && !!onguest);

  const choosing = $derived(steps && !emailOpen);

  let emailField = $state<HTMLInputElement | null>(null);

  async function openEmail() {
    emailOpen = true;
    await tick();
    emailField?.focus();
  }
</script>

<AccountFrame
  title={signedIn
    ? m.login_signed_in_title()
    : choosing
      ? m.login_join_meeting_title()
      : m.login_title()}
  lead={signedIn || steps ? undefined : expired ? m.error_request_expired() : m.login_lead()}
  notice={signedIn || expired ? null : notice}
  trust={!signedIn && !expired}
>
  {#if signedIn}
    <Button href="/#/login" data-sveltekit-reload class="h-12 text-base font-bold">
      {m.login_go_to_app()}
    </Button>
  {:else if expired}
    <Button href="/#/login" data-sveltekit-reload class="h-12 text-base font-bold">
      {m.login_sign_in_again()}
    </Button>
  {:else if choosing}
    <div class="flex flex-col gap-2">
      <Button class="h-12 text-base font-bold" {disabled} onclick={onguest}>
        {m.login_join_as_guest()}
      </Button>
      <p class="text-center text-sm break-keep text-muted-foreground">
        {m.login_guest_hint()}
      </p>
    </div>
    <div class="flex flex-col gap-4">
      <FieldSeparator class="md:*:data-[slot=field-separator-content]:bg-card">
        {m.login_have_account_separator()}
      </FieldSeparator>
      {#if google}
        <GoogleSignInButton state={google} {disabled} onclick={ongoogle} />
      {/if}
      <!-- Google 버튼과 같은 크기·모양이다 -->
      <Button
        variant="outline"
        class="h-auto min-h-10 rounded-full px-3 text-sm/5 font-medium shadow-none"
        {disabled}
        onclick={openEmail}
      >
        {m.login_with_email()}
      </Button>
    </div>
  {:else}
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
          <IconLink class="size-5" aria-hidden="true" />
          <AlertDescription class="wrap-anywhere break-keep whitespace-pre-line">
            {m.login_link_google_notice({ email: linkEmail })}
          </AlertDescription>
        </Alert>
      {:else}
        <AccountField
          id="email"
          label={m.field_email()}
          type="email"
          inputmode="email"
          autocomplete="username"
          bind:value={email}
          bind:ref={emailField}
          errors={fieldErrors.identifier}
        />
      {/if}
      <AccountField
        id="password"
        label={m.field_password()}
        type="password"
        autocomplete="current-password"
        bind:value={password}
        errors={fieldErrors.password}
      />
      <a
        href={recoveryHref}
        class="self-end text-sm text-primary underline-offset-4 hover:underline"
      >
        {m.login_forgot_password()}
      </a>
      <Button type="submit" class="h-12 text-base font-bold" {disabled}>
        {linkEmail ? m.login_submit_and_link_google() : m.action_sign_in()}
      </Button>
    </form>
    {#if !linkEmail && !onguest && google}
      <div class="flex flex-col gap-4">
        <FieldSeparator class="md:*:data-[slot=field-separator-content]:bg-card">
          {m.separator_or()}
        </FieldSeparator>
        <GoogleSignInButton state={google} {disabled} onclick={ongoogle} />
      </div>
    {/if}
  {/if}

  {#snippet footer()}
    {#if steps && emailOpen}
      <p class="text-muted-foreground">
        {m.login_other_method_question()}
        <button
          type="button"
          class="ml-1 font-medium text-primary underline-offset-4 hover:underline"
          onclick={() => (emailOpen = false)}
        >
          {m.action_go_back()}
        </button>
      </p>
    {:else if !signedIn && !expired}
      <p class="text-muted-foreground">
        {m.login_no_account_question()}
        <a
          href={registrationHref}
          class="ml-1 font-medium text-primary underline-offset-4 hover:underline"
        >
          {m.login_registration_link()}
        </a>
      </p>
    {/if}
  {/snippet}
</AccountFrame>
