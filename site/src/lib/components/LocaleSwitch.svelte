<script lang="ts">
  import { Button } from '#lib/components/ui/button/index.js';
  import { m } from '#lib/paraglide/messages.js';
  import type { Locale } from '#lib/paraglide/runtime.js';

  // 계정 화면 오른쪽 위의 언어 선택. 언어 이름은 화면의 언어와 상관없이 그 언어로 적는다
  type Props = {
    locale: Locale;
    onchange: (locale: Locale) => void;
  };

  let { locale, onchange }: Props = $props();

  const options: { locale: Locale; name: string }[] = [
    { locale: 'ko', name: '한국어' },
    { locale: 'en', name: 'English' }
  ];
</script>

<div
  role="group"
  aria-label={m.locale_switch_label()}
  class="flex gap-0.5 rounded-md border bg-background p-0.5"
>
  {#each options as option (option.locale)}
    <Button
      variant="ghost"
      size="xs"
      lang={option.locale}
      aria-pressed={locale === option.locale}
      class="font-normal text-muted-foreground hover:text-foreground aria-pressed:bg-muted aria-pressed:font-medium aria-pressed:text-foreground"
      onclick={() => onchange(option.locale)}
    >
      {option.name}
    </Button>
  {/each}
</div>
