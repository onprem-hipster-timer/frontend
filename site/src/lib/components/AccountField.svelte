<script lang="ts">
  import IconEye from '@tabler/icons-svelte/icons/eye';
  import IconEyeOff from '@tabler/icons-svelte/icons/eye-off';
  import type { FullAutoFill } from 'svelte/elements';
  import {
    Field,
    FieldDescription,
    FieldError,
    FieldLabel
  } from '#lib/components/ui/field/index.js';
  import { Input } from '#lib/components/ui/input/index.js';
  import { m } from '#lib/paraglide/messages.js';

  type Props = {
    id: string;
    label: string;
    type: 'email' | 'password' | 'text';
    autocomplete: FullAutoFill;
    value: string;
    hint?: string;
    placeholder?: string;
    errors?: string[];
    inputmode?: 'numeric' | 'email';
    ref?: HTMLInputElement | null;
    onblur?: () => void;
  };

  let {
    id,
    label,
    type,
    autocomplete,
    value = $bindable(),
    hint,
    placeholder,
    errors = [],
    inputmode,
    ref = $bindable(null),
    onblur
  }: Props = $props();

  let shown = $state(false);

  const invalid = $derived(errors.length > 0);

  const describedBy = $derived(
    [hint ? `${id}-hint` : '', invalid ? `${id}-error` : ''].filter(Boolean).join(' ') || undefined
  );
</script>

<!-- 앱의 테두리 입력 칸(OutlineInputBorder)처럼 고르면 칸과 이름이 주 색(primary), 오류면 오류 색이다 -->
<Field data-invalid={invalid} class="gap-2">
  <FieldLabel
    for={id}
    class="text-sm text-muted-foreground group-focus-within/field:text-primary group-data-[invalid=true]/field:text-destructive"
  >
    {label}
  </FieldLabel>
  <div class="relative">
    <Input
      bind:ref
      bind:value
      {id}
      name={id}
      type={type === 'password' && shown ? 'text' : type}
      {autocomplete}
      {inputmode}
      {placeholder}
      required
      autocapitalize="off"
      spellcheck="false"
      aria-invalid={invalid}
      aria-describedby={describedBy}
      {onblur}
      class={[
        'h-12 rounded-lg bg-background px-4 text-base shadow-none hover:border-foreground focus-visible:border-primary focus-visible:ring-1 focus-visible:ring-primary md:text-base dark:bg-background',
        'aria-invalid:border-destructive aria-invalid:ring-0 aria-invalid:focus-visible:ring-1 aria-invalid:focus-visible:ring-destructive dark:aria-invalid:border-destructive',
        type === 'password' && 'pr-12'
      ]}
    />
    {#if type === 'password'}
      <button
        type="button"
        class="absolute inset-y-0 right-0 flex w-12 items-center justify-center rounded-lg text-muted-foreground outline-none hover:text-foreground focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-inset"
        aria-label={shown ? m.account_field_hide_password() : m.account_field_show_password()}
        aria-controls={id}
        onclick={() => (shown = !shown)}
      >
        {#if shown}
          <IconEyeOff size={20} aria-hidden="true" />
        {:else}
          <IconEye size={20} aria-hidden="true" />
        {/if}
      </button>
    {/if}
  </div>
  {#if hint}
    <FieldDescription id="{id}-hint">{hint}</FieldDescription>
  {/if}
  {#if invalid}
    <FieldError id="{id}-error" class="break-keep whitespace-pre-line">
      {errors.join('\n')}
    </FieldError>
  {/if}
</Field>
