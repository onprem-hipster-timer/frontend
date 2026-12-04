<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import AccountField from './AccountField.svelte';

  // 계정 화면의 입력 칸. 비밀번호 칸은 오른쪽 버튼으로 입력한 글자를 보이거나 숨긴다
  const { Story } = defineMeta({
    title: 'Components/AccountField',
    component: AccountField,
    tags: ['autodocs']
  });
</script>

<Story
  name="이메일, 빈 칸"
  exportName="EmailEmpty"
  args={{ id: 'email', label: '이메일', type: 'email', autocomplete: 'username', value: '' }}
/>

<Story
  name="비밀번호, 입력함"
  exportName="PasswordFilled"
  args={{
    id: 'password',
    label: '비밀번호',
    type: 'password',
    autocomplete: 'new-password',
    hint: '8자 이상',
    value: 'momeet-2026'
  }}
/>

<Story
  name="비밀번호, 오류"
  exportName="PasswordInvalid"
  args={{
    id: 'password',
    label: '비밀번호',
    type: 'password',
    autocomplete: 'new-password',
    hint: '8자 이상',
    value: 'abcd',
    errors: ['비밀번호는 8자 이상이어야 합니다']
  }}
/>

<Story
  name="코드"
  exportName="Code"
  args={{
    id: 'code',
    label: '인증 코드',
    type: 'text',
    inputmode: 'numeric',
    autocomplete: 'one-time-code',
    hint: '6자리 숫자',
    value: '482915'
  }}
/>
