<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import '#lib/landing/style.css';
  import { landingBody } from './landing-body.js';
  import SiteNav from './SiteNav.svelte';

  const { Story } = defineMeta({
    title: 'Components/SiteNav',
    component: SiteNav,
    tags: ['autodocs'],
    beforeEach: landingBody
  });
</script>

<Story
  name="랜딩"
  exportName="Landing"
  args={{ current: 'landing', actionHref: '/#/login', actionLabel: '로그인' }}
/>

<Story
  name="모임 소개"
  exportName="Meet"
  args={{ current: 'meet', actionHref: '/meetings', actionLabel: '모임 만들기' }}
/>

<Story
  name="메뉴에 없는 페이지(타이머 안내)"
  exportName="Timer"
  args={{ current: null, actionHref: '/meetings', actionLabel: '모임 만들기' }}
/>
