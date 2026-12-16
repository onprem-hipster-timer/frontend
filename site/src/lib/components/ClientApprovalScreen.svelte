<script lang="ts">
  import IconAlertTriangle from '@tabler/icons-svelte/icons/alert-triangle';
  import AccountFrame from '#lib/components/AccountFrame.svelte';
  import GrantList, { grantIcons } from '#lib/components/GrantList.svelte';
  import { Alert, AlertDescription } from '#lib/components/ui/alert/index.js';
  import { Button } from '#lib/components/ui/button/index.js';
  import { Switch } from '#lib/components/ui/switch/index.js';
  import type { ClientIdMetadata } from '#lib/account/auth.js';
  import type { Grant, OptInGrant } from '#lib/account/steps.js';
  import type { Notice } from '#lib/account/outcome.js';

  // 클라이언트 승인. 클라이언트가 내 계정으로 토큰을 받아도 되는지 묻는다
  type Props = {
    // 클라이언트 이름(consentClientName). 인가 요청을 읽기 전이나 읽지 못했으면 빈 문자열
    client: string;
    // 계속하면 클라이언트가 할 수 있는 일
    grants: Grant[];
    // client_id가 https 주소인 클라이언트이면 auth가 준 값. 다른 클라이언트면 없다
    metadata?: ClientIdMetadata | null;
    // 일정, 할 일, 약속을 수정하는 권한을 켰는지
    write?: boolean;
    // metadata의 opt_in_requested마다 하나(optInGrant)
    optIns?: OptInGrant[];
    // optIns 가운데 켠 scope. optIns의 차례를 따른다
    optIn?: string[];
    notice?: Notice | null;
    disabled?: boolean;
    onaccept: () => void;
    ondeny: () => void;
  };

  let {
    client,
    grants,
    metadata = null,
    write = $bindable(false),
    optIns = [],
    optIn = $bindable([]),
    notice = null,
    disabled = false,
    onaccept,
    ondeny
  }: Props = $props();

  // 일정, 할 일, 약속을 보는 권한을 요청하지 않았으면 스위치를 하나 이상 켜야 계속할 수 있다. 줄 권한 없이 계속하면 auth가 거부한다
  const canApprove = $derived(
    !metadata || metadata.read_requested || (metadata.write_requested && write) || optIn.length > 0
  );

  // 따로 켜는 권한. 수정하는 권한을 먼저, opt_in_requested를 요청한 차례로 둔다
  const switches = $derived([
    ...(metadata?.write_requested
      ? [
          {
            id: 'consent-write',
            kind: 'write' as const,
            text: '내 일정, 할 일, 약속을 대신 적고 고쳐 주기',
            description: '켜면 이 앱이 일정, 할 일, 약속을 만들고, 바꾸고, 지울 수 있어요.',
            get: () => write,
            set: (on: boolean) => (write = on)
          }
        ]
      : []),
    ...optIns.map((grant, i) => ({
      id: `consent-opt-in-${i}`,
      kind: grant.kind,
      text: grant.text,
      description: grant.description,
      get: () => optIn.includes(grant.scope),
      set: (on: boolean) =>
        (optIn = optIns
          .map((other) => other.scope)
          .filter((scope) => (scope === grant.scope ? on : optIn.includes(scope))))
    }))
  ]);

  // 켜야 계속할 수 있다는 안내는 스위치 아래에 한 번만 둔다
  const switchNeeded = $derived(!canApprove && switches.length > 0);

  const lead = '계속하면 이 앱이 할 수 있는 일이에요.';

  // 확인할 점은 상자 하나에 모은다. 누구인지에 관한 것을 먼저, 결과를 받는 곳에 관한 것을 나중에 둔다
  const cautions = $derived.by(() => {
    if (!metadata) return [];

    const items: Array<{ title: string; text?: string }> = [];

    if (!metadata.trusted || metadata.loopback_redirect) {
      items.push({
        title: '누가 만든 앱인지 알 수 없어요.',
        text: metadata.declared_name
          ? `앱이 적은 이름 ‘${metadata.declared_name}’도 지어낸 것일 수 있어요.`
          : ''
      });
    }

    if (metadata.new_domain === 'yes') {
      items.push({
        title: '주소가 생긴 지 얼마 안 된 앱이에요.',
        text: '피싱하려고 갓 구워낸 사이트일 수 있어요.'
      });
    }

    if (metadata.loopback_redirect) {
      items.push({
        title: '방금 이 기기에서 이 앱을 직접 실행하셨나요?',
        text: '아니라면 몰래 실행된 악성 프로그램일 수 있으니 취소하세요.'
      });
    }

    return items;
  });
</script>

<!-- client_id가 https 주소인 클라이언트는 누구인지와 확인할 점, 할 수 있는 일, 이동할 주소를 차례로 보이고 버튼을 둔다 -->
<AccountFrame
  name={client}
  title={client ? '에 로그인' : '로그인'}
  lead={client && !metadata ? lead : undefined}
  {notice}
>
  {#if client}
    {#if cautions.length}
      <Alert role="note">
        <IconAlertTriangle class="size-5" aria-hidden="true" />
        <AlertDescription class="wrap-anywhere break-keep">
          <ul class="flex flex-col gap-2">
            {#each cautions as caution (caution.title)}
              <li>
                <strong class="font-bold">{caution.title}</strong>
                {caution.text}
              </li>
            {/each}
          </ul>
        </AlertDescription>
      </Alert>
    {/if}
    <!-- 주소로 된 클라이언트는 줄 권한이 하나도 없으면 목록 상자를 두지 않는다 -->
    {#if !metadata || grants.length || switches.length}
      {#if metadata}
        <p class="wrap-anywhere break-keep text-muted-foreground">{lead}</p>
      {/if}
      <div class="flex flex-col rounded-lg bg-muted px-4 py-3">
        {#if grants.length}
          <GrantList {grants} />
        {/if}
        <!-- 따로 켜는 권한. 할 수 있는 일과 같은 모양의 줄에 스위치를 둔다 -->
        {#if switches.length}
          <div class={['flex flex-col gap-3', grants.length && 'mt-3 border-t border-border pt-3']}>
            {#each switches as item (item.id)}
              {@const Icon = grantIcons[item.kind]}
              <div class="flex items-center gap-3">
                <Icon class="mt-0.5 size-5 shrink-0 self-start text-primary" aria-hidden="true" />
                <div class="flex min-w-0 flex-1 flex-col wrap-anywhere break-keep">
                  <label for={item.id}>{item.text}</label>
                  {#if item.description}
                    <span id="{item.id}-description" class="text-sm text-muted-foreground">
                      {item.description}
                    </span>
                  {/if}
                </div>
                <Switch
                  id={item.id}
                  bind:checked={item.get, item.set}
                  {disabled}
                  aria-describedby={[
                    item.description && `${item.id}-description`,
                    switchNeeded && 'consent-switch-hint'
                  ]
                    .filter(Boolean)
                    .join(' ') || undefined}
                />
              </div>
            {/each}
            {#if switchNeeded}
              <span id="consent-switch-hint" class="pl-8 text-sm text-muted-foreground">
                {switches.length > 1
                  ? '하나 이상 켜야 계속할 수 있어요.'
                  : '켜야 계속할 수 있어요.'}
              </span>
            {/if}
          </div>
        {/if}
      </div>
    {/if}
    {#if metadata}
      <dl class="flex flex-wrap items-baseline justify-between gap-x-4 px-1">
        <dt class="text-muted-foreground">이동할 주소</dt>
        <dd class="min-w-0 font-medium wrap-anywhere">{metadata.redirect_host}</dd>
      </dl>
    {/if}
    <!-- 새 탭으로 열어 이 탭의 인가 요청을 잃지 않는다 -->
    <p class="px-1 text-sm break-keep text-muted-foreground">
      이 앱은 받아 간 정보를 자체 방침에 따라 보관하고, 국외에서 처리할 수 있어요. 연결은 언제든
      끊을 수 있어요.
      <a
        href="/privacy#s5"
        target="_blank"
        rel="noopener"
        aria-label="개인정보처리방침에서 자세히 보기"
        class="rounded-sm underline underline-offset-4"
      >
        자세히 보기
      </a>
    </p>
    <div class="flex flex-col gap-3">
      <Button
        class="h-12 text-base font-bold"
        disabled={disabled || !canApprove}
        onclick={onaccept}
      >
        계속하기
      </Button>
      <Button variant="outline" class="h-12 text-base" {disabled} onclick={ondeny}>취소</Button>
    </div>
  {/if}
</AccountFrame>
