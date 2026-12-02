<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import '#lib/landing/style.css';
  import { landingBody } from './landing-body.js';
  import ConsentBanner from './ConsentBanner.svelte';

  const { Story } = defineMeta({
    title: 'Components/ConsentBanner',
    component: ConsentBanner,
    tags: ['autodocs'],
    beforeEach: landingBody
  });
</script>

<!-- 페이지에서는 static/landing/consent-banner.js가 동의를 아직 고르지 않은 방문자에게 보인다 -->
<Story
  name="처음 방문"
  exportName="FirstVisit"
  play={({ canvasElement }) => {
    const banner = canvasElement.querySelector<HTMLElement>('#consent-banner');

    if (banner) banner.hidden = false;
  }}
/>
