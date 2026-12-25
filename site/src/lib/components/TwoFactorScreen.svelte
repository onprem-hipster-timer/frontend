<script lang="ts">
  import IconAlertTriangle from '@tabler/icons-svelte/icons/alert-triangle';
  import type { Snippet } from 'svelte';
  import AccountField from '#lib/components/AccountField.svelte';
  import AccountFrame from '#lib/components/AccountFrame.svelte';
  import { Alert, AlertDescription } from '#lib/components/ui/alert/index.js';
  import { Button } from '#lib/components/ui/button/index.js';
  import type { FieldErrors, Notice } from '#lib/account/outcome.js';
  import { m } from '#lib/paraglide/messages.js';

  // 2차 인증 화면(/account/two-factor). 인증 앱 등록(QR 코드, 키, 코드 확인), 새로 만든 복구 코드, 등록한 계정의 관리(새 기기 등록,
  // 새 복구 코드, 끄기)를 보인다. 사람 확인 상자는 화면이 바뀌어도 같은 자리에 둔다
  type Props = {
    view: 'enrol' | 'codes' | 'manage';
    // 등록을 하는 까닭. replace는 새 기기로 바꾸는 중이다
    reason?: 'replace' | null;
    // 인증 앱에 등록할 QR 코드(data: 주소)와 키
    setup?: { qr: string; secret: string } | null;
    code: string;
    // 새로 만든 복구 코드
    codes?: string[];
    fieldErrors?: FieldErrors;
    notice?: Notice | null;
    disabled?: boolean;
    // 돌아갈 주소. 없으면 돌아가기 링크를 두지 않는다
    returnHref?: string | null;
    turnstileBox?: Snippet;
    onenrol: () => void;
    onconfirmcodes: () => void;
    onreplace: () => void;
    onregenerate: () => void;
    onturnoff: () => void;
  };

  let {
    view,
    reason = null,
    setup = null,
    code = $bindable(),
    codes = [],
    fieldErrors = {},
    notice = null,
    disabled = false,
    returnHref = null,
    turnstileBox,
    onenrol,
    onconfirmcodes,
    onreplace,
    onregenerate,
    onturnoff
  }: Props = $props();

  // 끄기를 한 번 더 확인하는 중
  let confirmingOff = $state(false);

  // 방금 복사한 것
  let copied = $state<'secret' | 'codes' | null>(null);

  const title = $derived(
    view === 'enrol'
      ? m.two_factor_setup_title()
      : view === 'codes'
        ? m.two_factor_recovery_codes()
        : m.two_factor_title()
  );

  const lead = $derived(
    view === 'codes'
      ? m.two_factor_codes_lead()
      : view === 'manage'
        ? m.two_factor_manage_lead()
        : reason === 'replace'
          ? m.two_factor_replace_lead()
          : m.two_factor_enrol_lead()
  );

  // 키는 손으로 옮겨 적기 쉽게 네 글자씩 띄운다
  const groupedSecret = $derived(setup?.secret.match(/.{1,4}/g)?.join(' ') ?? '');

  async function copy(what: 'secret' | 'codes') {
    const text = what === 'secret' ? (setup?.secret ?? '') : codes.join('\n');

    try {
      await navigator.clipboard.writeText(text);
      copied = what;
    } catch {
      // 복사할 수 없는 브라우저에서는 화면의 글자를 직접 고른다
    }
  }

  function submit(event: SubmitEvent) {
    event.preventDefault();

    if (view === 'enrol') onenrol();
    else if (view === 'codes') onconfirmcodes();
  }
</script>

<AccountFrame {title} {lead} {notice} footer={returnHref && view === 'manage' ? back : undefined}>
  <form class="flex flex-col gap-6" novalidate onsubmit={submit}>
    {#if view === 'enrol' && setup}
      <section class="flex flex-col items-center gap-3 text-center">
        <h2 class="self-start text-base font-bold">{m.two_factor_scan_heading()}</h2>
        <p class="self-start text-left text-sm break-keep text-muted-foreground">
          {m.two_factor_scan_hint()}
        </p>
        <img
          src={setup.qr}
          alt={m.two_factor_qr_alt()}
          width="176"
          height="176"
          class="size-44 rounded-md border bg-white"
        />
        <p class="text-sm break-keep text-muted-foreground">
          {m.two_factor_key_hint()}
        </p>
        <div class="flex w-full flex-wrap items-center justify-center gap-2">
          <code
            class="max-w-[24ch] rounded-md bg-muted px-2 py-1 text-center font-mono text-sm select-all"
          >
            {groupedSecret}
          </code>
          <Button variant="outline" size="sm" {disabled} onclick={() => copy('secret')}>
            {copied === 'secret' ? m.two_factor_copied() : m.two_factor_copy_key()}
          </Button>
        </div>
      </section>
      <section class="flex flex-col gap-3">
        <h2 class="text-base font-bold">{m.two_factor_enter_code_heading()}</h2>
        <AccountField
          id="totp_code"
          label={m.field_totp_code()}
          type="text"
          inputmode="numeric"
          autocomplete="one-time-code"
          hint={m.two_factor_code_hint()}
          bind:value={code}
          errors={fieldErrors.totp_code}
        />
      </section>
    {:else if view === 'codes'}
      <div class="flex flex-col gap-3">
        <ul
          class="grid grid-cols-2 gap-x-4 gap-y-2 rounded-md border bg-muted p-4 text-center font-mono text-base"
          aria-label={m.two_factor_recovery_codes()}
        >
          {#each codes as item (item)}
            <li>{item}</li>
          {/each}
        </ul>
        <Button variant="outline" {disabled} onclick={() => copy('codes')}>
          {copied === 'codes' ? m.two_factor_copied() : m.two_factor_copy_codes()}
        </Button>
        <Alert>
          <IconAlertTriangle class="size-5" aria-hidden="true" />
          <AlertDescription class="break-keep">
            {m.two_factor_codes_warning()}
          </AlertDescription>
        </Alert>
      </div>
    {:else if view === 'manage'}
      <section class="flex flex-col gap-2">
        <h2 class="text-base font-bold">{m.two_factor_app_heading()}</h2>
        <p class="text-sm break-keep text-muted-foreground">
          {m.two_factor_replace_hint()}
        </p>
        <Button variant="outline" {disabled} onclick={onreplace}>
          {m.two_factor_replace_action()}
        </Button>
      </section>
      <section class="flex flex-col gap-2">
        <h2 class="text-base font-bold">{m.two_factor_recovery_codes()}</h2>
        <p class="text-sm break-keep text-muted-foreground">
          {m.two_factor_regenerate_hint()}
        </p>
        <Button variant="outline" {disabled} onclick={onregenerate}>
          {m.two_factor_regenerate_action()}
        </Button>
      </section>
    {/if}

    {@render turnstileBox?.()}

    {#if view === 'enrol'}
      <Button type="submit" class="h-12 text-base font-bold" {disabled}>
        {m.two_factor_enrol_submit()}
      </Button>
    {:else if view === 'codes'}
      <Button type="submit" class="h-12 text-base font-bold" {disabled}>
        {m.action_continue()}
      </Button>
    {:else if confirmingOff}
      <div class="flex flex-col gap-2" role="group" aria-label={m.two_factor_turn_off()}>
        <p class="text-sm break-keep text-destructive">{m.two_factor_turn_off_warning()}</p>
        <Button
          variant="destructive"
          class="h-12 text-base font-bold"
          {disabled}
          onclick={() => {
            confirmingOff = false;
            onturnoff();
          }}
        >
          {m.two_factor_turn_off_confirm()}
        </Button>
        <Button
          variant="ghost"
          class="h-12 text-base"
          {disabled}
          onclick={() => (confirmingOff = false)}
        >
          {m.action_cancel()}
        </Button>
      </div>
    {:else}
      <Button
        variant="ghost"
        class="h-12 text-base text-destructive"
        {disabled}
        onclick={() => (confirmingOff = true)}
      >
        {m.two_factor_turn_off()}
      </Button>
    {/if}
  </form>
</AccountFrame>

{#snippet back()}
  <a
    href={returnHref}
    data-sveltekit-reload
    class="font-medium text-primary underline-offset-4 hover:underline"
  >
    {m.action_go_back()}
  </a>
{/snippet}
