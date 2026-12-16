<script lang="ts">
  // 글 아래 코드 블록으로 두고 누르면 복사하는 값. 누르는 동작은 static/landing/copy.js가 맡는다
  type Copy = {
    value: string;
    // 화면 읽기 프로그램이 읽는 이름
    label: string;
    // 복사한 뒤 잠깐 보이는 글
    done: string;
    // 복사하지 못했을 때 보이는 글
    failed: string;
  };

  type Step = {
    title: string;
    text: string;
    copy?: Copy;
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
            {#if step.copy}
              <div class="copy-block">
                <button
                  type="button"
                  class="copy-value"
                  aria-label={step.copy.label}
                  data-copy={step.copy.value}
                  data-copy-done={step.copy.done}
                  data-copy-failed={step.copy.failed}
                >
                  <code>{step.copy.value}</code>
                  <svg
                    aria-hidden="true"
                    viewBox="0 0 24 24"
                    width="16"
                    height="16"
                    fill="none"
                    stroke="currentColor"
                    stroke-width="2"
                    stroke-linecap="round"
                    stroke-linejoin="round"
                  >
                    <rect x="9" y="9" width="13" height="13" rx="2" />
                    <path d="M5 15H4a2 2 0 0 1-2-2V4a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v1" />
                  </svg>
                </button>
                <span class="copy-status" role="status" aria-live="polite"></span>
              </div>
            {/if}
          </div>
        </li>
      {/each}
    </ol>
  </div>
</section>
