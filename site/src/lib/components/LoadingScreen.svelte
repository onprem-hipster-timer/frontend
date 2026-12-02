<script lang="ts">
  type Props = {
    // 체험하기처럼 로딩 화면이 그 페이지의 제목을 보일 때
    title?: string;
    text: string;
  };

  let { title, text }: Props = $props();
</script>

<!-- 앱(Flutter)이 뜨면 static/landing/script.js가 걷어 낸다 -->
<div id="loading" style="z-index:60;position:relative;">
  <div class="loading-screen">
    <div class="loading-logo">mo.momeet</div>

    <div class="loading-anim">
      <svg
        viewBox="0 0 72 72"
        width="72"
        height="72"
        fill="none"
        stroke-linecap="round"
        stroke-linejoin="round"
      >
        <circle cx="36" cy="36" r="34" stroke="#f0f0f0" stroke-width="1.2" />
        <circle
          class="anim-arc"
          cx="36"
          cy="36"
          r="34"
          stroke="#2563eb"
          stroke-width="1.8"
          stroke-dasharray="18 196"
          opacity="0.5"
        />

        <g class="anim-phase anim-phase-1">
          <rect x="24" y="25" width="24" height="22" rx="3" stroke="#2563eb" stroke-width="1.8" />
          <line x1="31" y1="23" x2="31" y2="28" stroke="#2563eb" stroke-width="1.8" />
          <line x1="41" y1="23" x2="41" y2="28" stroke="#2563eb" stroke-width="1.8" />
          <line x1="24" y1="33" x2="48" y2="33" stroke="#2563eb" stroke-width="1.8" />
        </g>

        <g class="anim-phase anim-phase-2">
          <rect x="24" y="24" width="24" height="24" rx="3" stroke="#16a34a" stroke-width="1.8" />
          <path d="M31 36 L34.5 39.5 L42 31" stroke="#16a34a" stroke-width="2.5" />
        </g>

        <g class="anim-phase anim-phase-3">
          <circle cx="36" cy="38" r="12" stroke="#ea580c" stroke-width="1.8" />
          <polyline points="36,32 36,38 40,41" stroke="#ea580c" stroke-width="1.8" />
          <line x1="33" y1="24" x2="39" y2="24" stroke="#ea580c" stroke-width="1.8" />
          <line x1="36" y1="24" x2="36" y2="27" stroke="#ea580c" stroke-width="1.8" />
        </g>
      </svg>

      <div class="anim-wave">
        <span class="wave-dot"></span>
        <span class="wave-dot"></span>
        <span class="wave-dot"></span>
      </div>
    </div>

    {#if title}
      <h1 class="loading-title">{title}</h1>
    {/if}
    <p class="loading-text">{text}</p>
  </div>
</div>
