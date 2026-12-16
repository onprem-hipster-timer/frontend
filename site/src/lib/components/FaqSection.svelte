<script lang="ts">
  import type { FaqItem } from '#lib/landing/json-ld.js';
  import CardSection from './CardSection.svelte';

  type Props = {
    items: FaqItem[];
  };

  let { items }: Props = $props();
</script>

<!-- 질문과 답을 접지 않고 모두 보인다 -->
<CardSection label="FAQ">
  {#snippet title()}자주 묻는 질문{/snippet}
  <dl class="faq-list">
    {#each items as item (item.question)}
      <div class="faq-item">
        <dt>{item.question}</dt>
        <dd>
          {item.link ? `${item.answer} ` : item.answer}{#if item.link}<a href={item.link.href}>
              {item.link.text}
            </a>{/if}
        </dd>
      </div>
    {/each}
  </dl>
</CardSection>
