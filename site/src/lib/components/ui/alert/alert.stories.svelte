<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import { Alert, AlertDescription } from './index.js';

  const { Story } = defineMeta({
    title: 'UI/Alert',
    component: Alert,
    tags: ['autodocs']
  });
</script>

<Story name="안내" exportName="Default">
  <Alert>
    <AlertDescription>메일로 인증 코드를 보냈습니다. 받은 코드를 입력해주세요.</AlertDescription>
  </Alert>
</Story>

<Story name="오류" exportName="Destructive">
  <Alert variant="destructive">
    <AlertDescription>이메일 또는 비밀번호가 올바르지 않습니다</AlertDescription>
  </Alert>
</Story>
