<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import { Input } from './index.js';

  const { Story } = defineMeta({
    title: 'UI/Input',
    component: Input,
    tags: ['autodocs']
  });
</script>

<Story name="빈 칸" exportName="Default">
  <Input type="email" aria-label="이메일" placeholder="example@email.com" />
</Story>

<Story name="입력함" exportName="Filled">
  <Input type="email" aria-label="이메일" value="haneul@example.com" />
</Story>

<Story name="오류" exportName="Invalid">
  <Input type="email" aria-label="이메일" value="haneul@" aria-invalid="true" />
</Story>
