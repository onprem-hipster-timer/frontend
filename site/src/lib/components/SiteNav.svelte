<script lang="ts">
  type Props = {
    // aria-current="page"를 둘 메뉴. 메뉴에 없는 페이지면 null
    current: 'landing' | 'meet' | 'mcp' | null;
    // 앱(Flutter)이 받는 주소(/#/login, /meetings). SvelteKit이 다루지 않고 프리렌더도 따라가지 않게 rel="external"을 둔다
    actionHref: string;
    actionLabel: string;
  };

  let { current, actionHref, actionLabel }: Props = $props();
</script>

<nav class="landing-nav">
  <a href="/#/landing" class="nav-logo">
    <img
      class="nav-badge"
      src="/landing/img/momo-badge-64.webp"
      srcset="/landing/img/momo-badge-64.webp 64w, /landing/img/momo-badge-128.webp 128w"
      sizes="28px"
      width="28"
      height="28"
      alt=""
      loading="eager"
      decoding="async"
    />mo.momeet
  </a>
  <div class="nav-actions">
    <a
      href="/#/landing"
      class="nav-link nav-link-plain"
      aria-current={current === 'landing' ? 'page' : undefined}
    >
      소개
    </a>
    <a
      href="/meet"
      class="nav-link nav-link-plain"
      aria-current={current === 'meet' ? 'page' : undefined}
    >
      모임
    </a>
    <a
      href="/mcp"
      class="nav-link nav-link-plain"
      aria-current={current === 'mcp' ? 'page' : undefined}
    >
      AI 비서
    </a>
    <a href="/demo" class="nav-link nav-link-plain">체험</a>
    <a href={actionHref} class="nav-link" rel="external">{actionLabel}</a>
  </div>
</nav>
