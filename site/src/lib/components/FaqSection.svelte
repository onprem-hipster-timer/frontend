<script lang="ts">
  import CardSection from './CardSection.svelte';

  type Item = {
    question: string;
    answer: string;
  };

  type Props = {
    items: Item[];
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
        <dd>{item.answer}</dd>
      </div>
    {/each}
  </dl>
</CardSection>
