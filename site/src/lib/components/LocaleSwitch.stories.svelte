<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import { fn } from 'storybook/test';
  import LocaleSwitch from './LocaleSwitch.svelte';

  // 계정 화면 오른쪽 위의 언어 선택. 고른 언어는 이 화면에만 쓰고 저장하지 않는다
  const { Story } = defineMeta({
    title: 'Components/LocaleSwitch',
    component: LocaleSwitch,
    tags: ['autodocs'],
    args: { onchange: fn() }
  });
</script>

<Story name="한국어" exportName="Korean" args={{ locale: 'ko' }} />

<Story name="English" exportName="English" args={{ locale: 'en' }} />

<Story
  name="한국어, 어두운 화면"
  exportName="KoreanDark"
  globals={{ theme: 'dark' }}
  args={{ locale: 'ko' }}
/>
