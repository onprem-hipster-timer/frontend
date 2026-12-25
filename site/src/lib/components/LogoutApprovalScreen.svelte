<script lang="ts">
  import IconAlertTriangle from '@tabler/icons-svelte/icons/alert-triangle';
  import AccountFrame from '#lib/components/AccountFrame.svelte';
  import { Alert, AlertDescription } from '#lib/components/ui/alert/index.js';
  import { Button } from '#lib/components/ui/button/index.js';
  import type { Notice } from '#lib/account/outcome.js';
  import { m } from '#lib/paraglide/messages.js';

  // 로그아웃 승인. 클라이언트가 요청한 로그아웃을 할지 묻는다
  type Props = {
    // 클라이언트 이름(consentClientName). 요청을 읽기 전이나 읽지 못했으면 빈 문자열
    client: string;
    // 이름을 확인하지 않은 클라이언트인지
    unverified?: boolean;
    // 확인되지 않은 클라이언트가 스스로 밝힌 이름. 없으면 빈 문자열
    declaredName?: string;
    notice?: Notice | null;
    disabled?: boolean;
    onaccept: () => void;
    ondeny: () => void;
  };

  let {
    client,
    unverified = false,
    declaredName = '',
    notice = null,
    disabled = false,
    onaccept,
    ondeny
  }: Props = $props();

  // 요청을 읽지 못했으면 물을 것이 없으므로 앱으로 가는 버튼만 둔다
  const unreadable = $derived(!client && !!notice);
</script>

<AccountFrame
  title={unreadable ? m.logout_approval_error_title() : m.logout_approval_title()}
  {notice}
>
  {#if client}
    <!-- 본문의 '이 앱'이 가리키는 이름을 바로 위에 둔다 -->
    <div class="flex flex-col gap-3 text-center">
      <p class="text-lg font-bold wrap-anywhere">
        <span class="rounded-md bg-primary/10 box-decoration-clone px-2 py-0.5 text-primary">
          {client}
        </span>
      </p>
      <p class="text-balance wrap-anywhere break-keep text-muted-foreground">
        {m.logout_approval_lead()}
      </p>
    </div>
    {#if unverified}
      <Alert role="note">
        <IconAlertTriangle class="size-5" aria-hidden="true" />
        <AlertDescription class="wrap-anywhere break-keep">
          <p>
            <strong class="font-bold">{m.app_unknown_maker()}</strong>
            {declaredName ? m.app_declared_name({ name: declaredName }) : ''}
          </p>
        </AlertDescription>
      </Alert>
    {/if}
    <div class="flex flex-col gap-3">
      <Button class="h-12 text-base font-bold" {disabled} onclick={onaccept}>
        {m.action_sign_out()}
      </Button>
      <Button variant="outline" class="h-12 text-base" {disabled} onclick={ondeny}>
        {m.logout_approval_stay()}
      </Button>
    </div>
  {:else if unreadable}
    <Button href="/#/" data-sveltekit-reload class="h-12 text-base font-bold">
      {m.new_password_back_to_app()}
    </Button>
  {/if}
</AccountFrame>
