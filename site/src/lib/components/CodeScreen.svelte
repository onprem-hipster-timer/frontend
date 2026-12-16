<script lang="ts">
  import AccountField from '#lib/components/AccountField.svelte';
  import AccountFrame from '#lib/components/AccountFrame.svelte';
  import { Button } from '#lib/components/ui/button/index.js';
  import type { FieldErrors, Notice } from '#lib/account/outcome.js';
  import { m } from '#lib/paraglide/messages.js';

  // 메일로 받은 코드로 확인하는 화면. 이메일 인증과 계정 복구(비밀번호 재설정)가 같은 단계를 거친다
  type Props = {
    kind: 'verification' | 'recovery';
    // 플로우의 state. choose_method는 이메일, sent_email은 코드를 받는다
    step: 'choose_method' | 'sent_email' | 'passed_challenge';
    email: string;
    code: string;
    // 이메일 인증의 코드 칸을 메일 링크의 코드로 채웠으면 true
    codeFromLink?: boolean;
    // 코드를 보낸 주소. 모르면 빈 문자열
    sentTo?: string;
    fieldErrors?: FieldErrors;
    notice?: Notice | null;
    disabled?: boolean;
    // 브라우저 세션 계정의 이메일. 있으면 이메일을 묻지 않고 이 주소로 코드를 받는다
    account?: string;
    loginHref: string;
    onsendemail: () => void;
    onsubmitcode: () => void;
    onresend: () => void;
  };

  let {
    kind,
    step,
    email = $bindable(),
    code = $bindable(),
    codeFromLink = false,
    sentTo = '',
    fieldErrors = {},
    notice = null,
    disabled = false,
    account = '',
    loginHref,
    onsendemail,
    onsubmitcode,
    onresend
  }: Props = $props();

  const texts = $derived({
    verification: {
      title: m.verification_title(),
      chooseLead: m.verification_choose_lead(),
      codeLabel: m.verification_code_label(),
      submit: m.verification_submit()
    },
    recovery: {
      title: m.recovery_title(),
      chooseLead: m.recovery_choose_lead(),
      codeLabel: m.recovery_code_label(),
      submit: m.recovery_submit()
    }
  });

  const text = $derived(texts[kind]);

  const lead = $derived(
    step === 'passed_challenge'
      ? m.message_email_verified()
      : step === 'sent_email'
        ? codeFromLink
          ? m.code_filled_from_link()
          : sentTo
            ? m.code_sent_to({ address: sentTo })
            : m.message_enter_emailed_code()
        : account
          ? m.code_account_lead({ account })
          : text.chooseLead
  );

  function submit(event: SubmitEvent, send: () => void) {
    event.preventDefault();
    send();
  }
</script>

<!-- 코드를 보냈다는 안내는 lead가 하므로 알림에는 오류만 보인다 -->
<AccountFrame title={text.title} {lead} notice={notice?.tone === 'error' ? notice : null}>
  {#if step === 'passed_challenge'}
    <Button href={loginHref} data-sveltekit-reload class="h-12 text-base font-bold">
      {m.action_sign_in()}
    </Button>
  {:else if step === 'sent_email'}
    <form class="flex flex-col gap-4" novalidate onsubmit={(event) => submit(event, onsubmitcode)}>
      <AccountField
        id="code"
        label={text.codeLabel}
        type="text"
        inputmode="numeric"
        autocomplete="one-time-code"
        hint={m.code_hint_six_digits()}
        bind:value={code}
        errors={fieldErrors.code}
      />
      <Button type="submit" class="mt-2 h-12 text-base font-bold" {disabled}>
        {text.submit}
      </Button>
      <Button variant="ghost" class="h-12 text-base" {disabled} onclick={onresend}>
        {m.code_resend()}
      </Button>
    </form>
  {:else if account}
    <Button class="h-12 text-base font-bold" {disabled} onclick={onsendemail}>
      {m.code_send()}
    </Button>
  {:else}
    <form class="flex flex-col gap-4" novalidate onsubmit={(event) => submit(event, onsendemail)}>
      <AccountField
        id="email"
        label={m.field_email()}
        type="email"
        inputmode="email"
        autocomplete="email"
        bind:value={email}
        errors={fieldErrors.email}
      />
      <Button type="submit" class="mt-2 h-12 text-base font-bold" {disabled}>
        {m.code_send()}
      </Button>
    </form>
  {/if}

  {#snippet footer()}
    {#if step !== 'passed_challenge'}
      <a
        href={loginHref}
        data-sveltekit-reload
        class="font-medium text-primary underline-offset-4 hover:underline"
      >
        {m.action_back_to_login()}
      </a>
    {/if}
  {/snippet}
</AccountFrame>
