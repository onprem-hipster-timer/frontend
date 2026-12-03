<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import { Separator } from './index.js';

  const { Story } = defineMeta({
    title: 'UI/Separator',
    component: Separator,
    tags: ['autodocs']
  });
</script>

<Story name="Default">
  <Separator />
</Story>
