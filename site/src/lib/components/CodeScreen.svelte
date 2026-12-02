<script lang="ts">
  import AccountField from '#lib/components/AccountField.svelte';
  import AccountFrame from '#lib/components/AccountFrame.svelte';
  import { Button } from '#lib/components/ui/button/index.js';
  import type { FieldErrors, Notice } from '#lib/account/outcome.js';

  // 메일로 받은 코드로 확인하는 화면. 이메일 인증과 계정 복구(비밀번호 재설정)가 같은 단계를 거친다
  type Props = {
    kind: 'verification' | 'recovery';
    // 플로우의 state. choose_method는 이메일, sent_email은 코드를 받는다
    step: 'choose_method' | 'sent_email' | 'passed_challenge';
    email: string;
    code: string;
    // 코드를 보낸 주소. 모르면 빈 문자열
    sentTo?: string;
    fieldErrors?: FieldErrors;
    notice?: Notice | null;
    disabled?: boolean;
    // 브라우저에 세션이 있어 계정 복구를 시작할 수 없다. 로그아웃을 먼저 하게 한다
    signedIn?: boolean;
    loginHref: string;
    onsendemail: () => void;
    onsubmitcode: () => void;
    onresend: () => void;
    onlogout?: () => void;
  };

  let {
    kind,
    step,
    email = $bindable(),
    code = $bindable(),
    sentTo = '',
    fieldErrors = {},
    notice = null,
    disabled = false,
    signedIn = false,
    loginHref,
    onsendemail,
    onsubmitcode,
    onresend,
    onlogout
  }: Props = $props();

  const texts = {
    verification: {
      title: '이메일 인증',
      chooseLead: '인증 코드를 받을 이메일을 입력해주세요.',
      codeLabel: '인증 코드',
      submit: '인증하기'
    },
    recovery: {
      title: '비밀번호 재설정',
      chooseLead: '가입한 이메일 주소를 입력해주세요.\n비밀번호 재설정 코드를 보내드립니다.',
      codeLabel: '재설정 코드',
      submit: '확인'
    }
  };

  const text = $derived(texts[kind]);

  // 로그아웃만 할 수 있을 때는 입력을 묻지 않는다
  const lead = $derived(
    signedIn
      ? kind === 'recovery'
        ? '비밀번호를 변경하려면 먼저 로그아웃한 뒤 메일로 본인을 확인해주세요.'
        : undefined
      : step === 'passed_challenge'
        ? '이메일이 인증되었습니다. 로그인해주세요.'
        : step === 'sent_email'
          ? sentTo
            ? `${sentTo}(으)로 보낸 6자리 코드를 입력해주세요.`
            : '메일로 받은 6자리 코드를 입력해주세요.'
          : text.chooseLead
  );

  function submit(event: SubmitEvent, send: () => void) {
    event.preventDefault();
    send();
  }
</script>

<!-- 코드를 보냈다는 안내는 lead가 하므로 알림에는 오류만 보인다 -->
<AccountFrame title={text.title} {lead} notice={notice?.tone === 'error' ? notice : null}>
  {#if signedIn}
    <Button class="h-12 text-base font-semibold" {disabled} onclick={onlogout}>로그아웃</Button>
  {:else if step === 'passed_challenge'}
    <Button href={loginHref} data-sveltekit-reload class="h-12 text-base font-semibold">
      로그인
    </Button>
  {:else if step === 'sent_email'}
    <form class="flex flex-col gap-4" novalidate onsubmit={(event) => submit(event, onsubmitcode)}>
      <AccountField
        id="code"
        label={text.codeLabel}
        type="text"
        inputmode="numeric"
        autocomplete="one-time-code"
        hint="6자리 숫자"
        bind:value={code}
        errors={fieldErrors.code}
      />
      <Button type="submit" class="mt-2 h-12 text-base font-semibold" {disabled}>
        {text.submit}
      </Button>
      <Button variant="outline" class="h-12 text-base" {disabled} onclick={onresend}>
        코드 다시 받기
      </Button>
    </form>
  {:else}
    <form class="flex flex-col gap-4" novalidate onsubmit={(event) => submit(event, onsendemail)}>
      <AccountField
        id="email"
        label="이메일"
        type="email"
        inputmode="email"
        autocomplete="email"
        bind:value={email}
        errors={fieldErrors.email}
      />
      <Button type="submit" class="mt-2 h-12 text-base font-semibold" {disabled}>코드 받기</Button>
    </form>
  {/if}

  {#snippet footer()}
    {#if step !== 'passed_challenge'}
      <a
        href={loginHref}
        data-sveltekit-reload
        class="font-medium text-primary underline-offset-4 hover:underline"
      >
        로그인 화면으로
      </a>
    {/if}
  {/snippet}
</AccountFrame>
