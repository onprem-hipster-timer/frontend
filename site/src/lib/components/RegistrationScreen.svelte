<script lang="ts">
  import AccountField from '#lib/components/AccountField.svelte';
  import AccountFrame from '#lib/components/AccountFrame.svelte';
  import GoogleSignInButton from '#lib/components/GoogleSignInButton.svelte';
  import { Button } from '#lib/components/ui/button/index.js';
  import { FieldSeparator } from '#lib/components/ui/field/index.js';
  import { confirmPasswordErrors, type FieldErrors, type Notice } from '#lib/account/outcome.js';
  import { m } from '#lib/paraglide/messages.js';

  type Props = {
    email: string;
    password: string;
    fieldErrors?: FieldErrors;
    notice?: Notice | null;
    disabled?: boolean;
    // 브라우저에 세션이 있어 가입할 수 없다. 로그아웃을 먼저 하게 한다
    signedIn?: boolean;
    loginHref: string;
    // Google 버튼의 상태(GoogleSignInButton). null이면 auth가 Google 로그인을 켜지 않아 버튼을 두지 않는다
    google?: 'idle' | 'waiting' | 'starting' | null;
    ongoogle?: () => void;
    onsubmit: () => void;
    onlogout: () => void;
  };

  let {
    email = $bindable(),
    password = $bindable(),
    fieldErrors = {},
    notice = null,
    disabled = false,
    signedIn = false,
    loginHref,
    google = null,
    ongoogle,
    onsubmit,
    onlogout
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

<AccountFrame
  title={m.registration_title()}
  lead={m.registration_lead()}
  {notice}
  trust={!signedIn}
>
  {#if signedIn}
    <Button class="h-12 text-base font-bold" {disabled} onclick={onlogout}>
      {m.action_sign_out()}
    </Button>
  {:else}
    <form class="flex flex-col gap-4" novalidate onsubmit={submit}>
      <AccountField
        id="email"
        label={m.field_email()}
        type="email"
        inputmode="email"
        autocomplete="username"
        bind:value={email}
        errors={fieldErrors['traits.email']}
      />
      <AccountField
        id="password"
        label={m.field_password()}
        type="password"
        autocomplete="new-password"
        hint={m.password_hint_min_length()}
        bind:value={password}
        errors={fieldErrors.password}
      />
      <AccountField
        id="password-confirm"
        label={m.field_password_confirm()}
        type="password"
        autocomplete="new-password"
        bind:value={confirm}
        errors={confirmErrors}
      />
      <Button type="submit" class="mt-2 h-12 text-base font-bold" {disabled}>
        {m.registration_submit()}
      </Button>
    </form>
    {#if google && !signedIn}
      <div class="flex flex-col gap-4">
        <FieldSeparator class="md:*:data-[slot=field-separator-content]:bg-card">
          {m.separator_or()}
        </FieldSeparator>
        <GoogleSignInButton state={google} {disabled} onclick={ongoogle} />
      </div>
    {/if}
  {/if}

  {#snippet footer()}
    <p class="text-muted-foreground">
      {m.have_account_question()}
      <a
        href={loginHref}
        data-sveltekit-reload
        class="ml-1 font-medium text-primary underline-offset-4 hover:underline"
      >
        {m.action_sign_in()}
      </a>
    </p>
  {/snippet}
</AccountFrame>
