<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import { Button } from './index.js';

  const { Story } = defineMeta({
    title: 'UI/Button',
    component: Button,
    tags: ['autodocs']
  });
</script>

<Story name="주 버튼" exportName="Default">
  <Button>로그인</Button>
</Story>

<Story name="보조 버튼" exportName="Outline">
  <Button variant="outline">코드 다시 받기</Button>
</Story>

<Story name="링크" exportName="Link">
  <Button variant="link">비밀번호를 잊으셨나요?</Button>
</Story>

<Story name="누를 수 없음" exportName="Disabled">
  <Button disabled>로그인</Button>
</Story>
