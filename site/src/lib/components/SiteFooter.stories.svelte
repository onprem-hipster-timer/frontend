<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import '#lib/landing/style.css';
  import { landingBody } from './landing-body.js';
  import SiteFooter from './SiteFooter.svelte';

  const { Story } = defineMeta({
    title: 'Components/SiteFooter',
    component: SiteFooter,
    tags: ['autodocs'],
    beforeEach: landingBody
  });
</script>

<Story name="기본" exportName="Default" />
