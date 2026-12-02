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

  type Props = {
    id: string;
    label: string;
    type: 'email' | 'password' | 'text';
    autocomplete: FullAutoFill;
    value: string;
    hint?: string;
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

<Field data-invalid={invalid}>
  <FieldLabel for={id} class="text-sm">{label}</FieldLabel>
  <div class="relative">
    <Input
      bind:ref
      bind:value
      {id}
      name={id}
      type={type === 'password' && shown ? 'text' : type}
      {autocomplete}
      {inputmode}
      required
      autocapitalize="off"
      spellcheck="false"
      aria-invalid={invalid}
      aria-describedby={describedBy}
      {onblur}
      class={['h-12 text-base', type === 'password' && 'pr-12']}
    />
    {#if type === 'password'}
      <button
        type="button"
        class="absolute inset-y-0 right-0 flex w-12 items-center justify-center rounded-md text-muted-foreground outline-none hover:text-foreground focus-visible:ring-3 focus-visible:ring-ring/50"
        aria-label={shown ? '비밀번호 숨기기' : '비밀번호 보기'}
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
