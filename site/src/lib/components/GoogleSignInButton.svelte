<script lang="ts">
  import IconLoader2 from '@tabler/icons-svelte/icons/loader-2';
  import logo from '../../../../assets/google_g_logo.webp?no-inline';
  import { Button } from '#lib/components/ui/button/index.js';
  import { m } from '#lib/paraglide/messages.js';

  // "Google 계정으로 계속하기" 버튼. 앱의 버튼(lib/features/auth/presentation/widgets/google_sign_in_button_view.dart)과 같다.
  // 모양·색·로고·글꼴은 Google 브랜딩 가이드라인을 따르므로 사이트 테마로 바꾸지 않는다.
  // https://developers.google.com/identity/branding-guidelines
  type Props = {
    // waiting은 auth가 Google 로그인을 켰는지 아직 모를 때(같은 자리·크기의 막힌 버튼),
    // starting은 누른 뒤 Google로 넘어가는 중(글자 대신 진행 표시)
    state?: 'idle' | 'waiting' | 'starting';
    // 다른 요청 중이라 누를 수 없다
    disabled?: boolean;
    onclick?: () => void;
  };

  let { state = 'idle', disabled = false, onclick }: Props = $props();
</script>

<!-- 묻는 동안은 가이드라인의 비활성 색(바탕 61%, 테두리 12%, 글자·로고 38%)이다. 누를 때는 글자색 8%를 덮는다 -->
<Button
  variant="outline"
  class={[
    'h-auto min-h-10 gap-2.5 rounded-full border-[#747775] bg-white px-3 font-google text-sm/5 font-medium text-[#1f1f1f] shadow-none hover:bg-[color-mix(in_srgb,#fff,#1f1f1f_8%)] hover:text-[#1f1f1f] disabled:opacity-100',
    'dark:border-[#8e918f] dark:bg-[#131314] dark:text-[#e3e3e3] dark:hover:bg-[color-mix(in_srgb,#131314,#e3e3e3_8%)] dark:hover:text-[#e3e3e3]',
    state === 'waiting' &&
      'border-[#1f1f1f]/12 bg-white/61 text-[#1f1f1f]/38 dark:border-[#8e918f]/12 dark:bg-[#131314]/61 dark:text-[#e3e3e3]/38'
  ]}
  disabled={disabled || state !== 'idle'}
  {onclick}
>
  {#if state === 'starting'}
    <IconLoader2 size={20} stroke={2} class="animate-spin" aria-hidden="true" />
    <span class="sr-only">{m.google_redirecting()}</span>
  {:else}
    <img
      src={logo}
      alt=""
      width="20"
      height="20"
      class={['size-5', state === 'waiting' && 'opacity-38']}
    />
    <span class="min-w-0 truncate">
      {state === 'waiting' ? m.loading_wait() : m.google_continue()}
    </span>
  {/if}
</Button>
