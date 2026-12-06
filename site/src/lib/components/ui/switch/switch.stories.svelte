<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import { Switch } from './index.js';

  const { Story } = defineMeta({
    title: 'UI/Switch',
    component: Switch,
    tags: ['autodocs']
  });
</script>

<Story name="Default">
  <Switch aria-label="알림 받기" />
</Story>

<Story name="켜짐" exportName="Checked">
  <Switch aria-label="알림 받기" checked />
</Story>
