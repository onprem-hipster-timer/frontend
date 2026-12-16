<script lang="ts">
  import { onMount } from 'svelte';
  import AuthErrorScreen from '#lib/components/AuthErrorScreen.svelte';
  import { accountHref, readFlowError } from '#lib/account/auth.js';
  import { m } from '#lib/paraglide/messages.js';

  // 오류 화면(KRATOS_ERROR_UI_URL). Kratos가 ?id=에 붙인 오류를 읽어 보인다. debug 등 다른 필드는 보이지 않는다
  let errorId = $state('');

  let detail = $state('');

  onMount(async () => {
    const id = new URLSearchParams(location.search).get('id');

    if (!id) return;

    const res = await readFlowError(fetch, id);

    if (res.status !== 200) return;

    const { code, message, reason } = res.body.error ?? {};

    errorId = res.body.id ?? id;
    detail = [code, message, reason].filter(Boolean).join(' | ');
  });
</script>

<svelte:head>
  <title>{m.page_title_auth_error()}</title>
</svelte:head>

<AuthErrorScreen {errorId} {detail} loginHref={accountHref('login', null, null)} />
