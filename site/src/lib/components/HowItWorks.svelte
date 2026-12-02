<script lang="ts">
  type Step = {
    title: string;
    text: string;
  };

  type Props = {
    title: string;
    // 순서대로 번호(1, 2, 3…)가 붙는다
    steps: Step[];
  };

  let { title, steps }: Props = $props();
</script>

<section class="how">
  <div class="how-inner">
    <p class="bento-label">How it works</p>
    <h2 class="bento-title">{title}</h2>
    <ol class="how-list">
      {#each steps as step (step.title)}
        <li class="how-item">
          <div>
            <h3>{step.title}</h3>
            <p>{step.text}</p>
          </div>
        </li>
      {/each}
    </ol>
  </div>
</section>
