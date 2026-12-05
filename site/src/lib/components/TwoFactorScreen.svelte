<script lang="ts">
  import IconAlertTriangle from '@tabler/icons-svelte/icons/alert-triangle';
  import type { Snippet } from 'svelte';
  import AccountField from '#lib/components/AccountField.svelte';
  import AccountFrame from '#lib/components/AccountFrame.svelte';
  import { Alert, AlertDescription } from '#lib/components/ui/alert/index.js';
  import { Button } from '#lib/components/ui/button/index.js';
  import type { FieldErrors, Notice } from '#lib/account/outcome.js';

  // 2차 인증 화면(/account/two-factor). 인증 앱 등록(QR 코드, 키, 코드 확인), 새로 만든 복구 코드, 등록한 계정의 관리(새 기기 등록,
  // 새 복구 코드, 끄기)를 보인다. 사람 확인 상자는 화면이 바뀌어도 같은 자리에 둔다
  type Props = {
    view: 'enrol' | 'codes' | 'manage';
    // 등록을 하는 까닭. login은 로그인 중 클라이언트가 요구했고, replace는 새 기기로 바꾸는 중이다
    reason?: 'login' | 'replace' | null;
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
    view === 'enrol' ? '2차 인증 설정' : view === 'codes' ? '복구 코드' : '2차 인증'
  );

  const lead = $derived(
    view === 'codes'
      ? '인증 앱을 쓸 수 없을 때 코드 하나로 로그인합니다. 코드마다 한 번만 쓸 수 있습니다.'
      : view === 'manage'
        ? '사용 중입니다. 로그인할 때 인증 앱의 코드를 입력합니다.'
        : reason === 'login'
          ? '로그인하려는 서비스가 2차 인증을 요구합니다.'
          : reason === 'replace'
            ? '새 기기의 인증 앱에 등록해주세요.'
            : '로그인할 때 비밀번호와 함께 인증 앱의 코드를 입력합니다.'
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
        <h2 class="self-start text-base font-bold">1. QR 코드 스캔</h2>
        <p class="self-start text-left text-sm break-keep text-muted-foreground">
          인증 앱(Google Authenticator 등)으로 QR 코드를 찍어주세요.
        </p>
        <img
          src={setup.qr}
          alt="인증 앱에 등록할 QR 코드"
          width="176"
          height="176"
          class="size-44 rounded-md border bg-white"
        />
        <p class="text-sm break-keep text-muted-foreground">
          QR 코드를 찍을 수 없으면 이 키를 입력해주세요.
        </p>
        <div class="flex w-full flex-wrap items-center justify-center gap-2">
          <code
            class="max-w-[24ch] rounded-md bg-muted px-2 py-1 text-center font-mono text-sm select-all"
          >
            {groupedSecret}
          </code>
          <Button variant="outline" size="sm" {disabled} onclick={() => copy('secret')}>
            {copied === 'secret' ? '복사했습니다' : '키 복사'}
          </Button>
        </div>
      </section>
      <section class="flex flex-col gap-3">
        <h2 class="text-base font-bold">2. 코드 입력</h2>
        <AccountField
          id="totp_code"
          label="인증 앱 코드"
          type="text"
          inputmode="numeric"
          autocomplete="one-time-code"
          hint="인증 앱에 표시된 6자리 숫자"
          bind:value={code}
          errors={fieldErrors.totp_code}
        />
      </section>
    {:else if view === 'codes'}
      <div class="flex flex-col gap-3">
        <ul
          class="grid grid-cols-2 gap-x-4 gap-y-2 rounded-md border bg-muted p-4 text-center font-mono text-base"
          aria-label="복구 코드"
        >
          {#each codes as item (item)}
            <li>{item}</li>
          {/each}
        </ul>
        <Button variant="outline" {disabled} onclick={() => copy('codes')}>
          {copied === 'codes' ? '복사했습니다' : '코드 복사'}
        </Button>
        <Alert>
          <IconAlertTriangle class="size-5" aria-hidden="true" />
          <AlertDescription class="break-keep">
            이 화면을 떠나면 코드를 다시 볼 수 없습니다. 안전한 곳에 보관해주세요.
          </AlertDescription>
        </Alert>
      </div>
    {:else if view === 'manage'}
      <section class="flex flex-col gap-2">
        <h2 class="text-base font-bold">인증 앱</h2>
        <p class="text-sm break-keep text-muted-foreground">
          휴대폰을 바꿨거나 잃어버렸다면 새 기기에 다시 등록하세요.
        </p>
        <Button variant="outline" {disabled} onclick={onreplace}>새 기기에 등록</Button>
      </section>
      <section class="flex flex-col gap-2">
        <h2 class="text-base font-bold">복구 코드</h2>
        <p class="text-sm break-keep text-muted-foreground">
          새 코드를 받으면 지금까지 받은 코드는 쓸 수 없습니다.
        </p>
        <Button variant="outline" {disabled} onclick={onregenerate}>새 복구 코드 받기</Button>
      </section>
    {/if}

    {@render turnstileBox?.()}

    {#if view === 'enrol'}
      <Button type="submit" class="h-12 text-base font-bold" {disabled}>인증 앱 등록</Button>
    {:else if view === 'codes'}
      <Button type="submit" class="h-12 text-base font-bold" {disabled}>계속하기</Button>
    {:else if confirmingOff}
      <div class="flex flex-col gap-2" role="group" aria-label="2차 인증 끄기">
        <p class="text-sm break-keep text-destructive">끄면 로그인할 때 비밀번호만 입력합니다.</p>
        <Button
          variant="destructive"
          class="h-12 text-base font-bold"
          {disabled}
          onclick={() => {
            confirmingOff = false;
            onturnoff();
          }}
        >
          끄기
        </Button>
        <Button
          variant="ghost"
          class="h-12 text-base"
          {disabled}
          onclick={() => (confirmingOff = false)}
        >
          취소
        </Button>
      </div>
    {:else}
      <Button
        variant="ghost"
        class="h-12 text-base text-destructive"
        {disabled}
        onclick={() => (confirmingOff = true)}
      >
        2차 인증 끄기
      </Button>
    {/if}
  </form>
</AccountFrame>

{#snippet back()}
  <a href={returnHref} class="font-medium text-primary underline-offset-4 hover:underline">
    돌아가기
  </a>
{/snippet}
