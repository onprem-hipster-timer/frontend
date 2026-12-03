<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import { Input } from '#lib/components/ui/input/index.js';
  import { Field, FieldError, FieldLabel } from './index.js';

  const { Story } = defineMeta({
    title: 'UI/Field',
    component: Field,
    tags: ['autodocs']
  });
</script>

<Story name="Default">
  <Field>
    <FieldLabel for="field-email">이메일</FieldLabel>
    <Input id="field-email" type="email" placeholder="example@email.com" />
  </Field>
</Story>

<Story name="오류" exportName="Invalid">
  <Field data-invalid="true">
    <FieldLabel for="field-password">비밀번호</FieldLabel>
    <Input
      id="field-password"
      type="password"
      value="1234"
      aria-invalid="true"
      aria-describedby="field-password-error"
    />
    <FieldError id="field-password-error">비밀번호는 8자 이상이어야 합니다</FieldError>
  </Field>
</Story>
