<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import TurnstileBox from './TurnstileBox.svelte';
  import { Turnstile } from '#lib/account/turnstile.svelte.js';

  // 게스트 참여의 사람 확인 상자. Cloudflare의 테스트 사이트 키로 Cloudflare가 그리는 실제 상자를 보인다.
  // 상자는 Cloudflare의 스크립트가 그리므로 자동 검사(test)에서는 뺀다
  const { Story } = defineMeta({
    title: 'Components/TurnstileBox',
    component: TurnstileBox,
    tags: ['autodocs', '!test']
  });
</script>

<!-- 늘 통과하는 테스트 키 -->
<Story
  name="통과"
  exportName="Passes"
  args={{ turnstile: new Turnstile('1x00000000000000000000AA') }}
/>

<Story
  name="통과, 어두운 화면"
  exportName="PassesDark"
  globals={{ theme: 'dark' }}
  args={{ turnstile: new Turnstile('1x00000000000000000000AA') }}
/>

<!-- 상자 안에서 눌러야 하는 테스트 키 -->
<Story
  name="눌러야 함"
  exportName="Interactive"
  args={{ turnstile: new Turnstile('3x00000000000000000000FF') }}
/>

<!-- 늘 실패하는 테스트 키 -->
<Story
  name="실패"
  exportName="Fails"
  args={{ turnstile: new Turnstile('2x00000000000000000000AB') }}
/>
