<script lang="ts">
  import '#lib/landing/style.css';
  import type { LayoutProps } from './$types';

  let { children }: LayoutProps = $props();
</script>

{@render children()}
