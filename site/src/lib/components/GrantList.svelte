<script module lang="ts">
  import IconEye from '@tabler/icons-svelte/icons/eye';
  import IconKey from '@tabler/icons-svelte/icons/key';
  import IconLink from '@tabler/icons-svelte/icons/link';
  import IconPencil from '@tabler/icons-svelte/icons/pencil';
  import IconUser from '@tabler/icons-svelte/icons/user';
  import IconUsers from '@tabler/icons-svelte/icons/users';

  // 할 수 있는 일의 종류마다 앞에 둘 아이콘
  export const grantIcons = {
    profile: IconUser,
    read: IconEye,
    write: IconPencil,
    stay: IconLink,
    visibility: IconUsers,
    scope: IconKey
  };
</script>

<script lang="ts">
  import type { Grant } from '#lib/account/steps.js';

  // 앱이 할 수 있는 일의 목록. 줄마다 할 수 있는 일의 종류를 아이콘으로 앞에 둔다
  type Props = {
    grants: Grant[];
    // 목록의 이름. 한 화면에 목록이 여럿이면 붙인다
    label?: string;
  };

  let { grants, label }: Props = $props();
</script>

<ul class="flex flex-col gap-2" aria-label={label}>
  {#each grants as grant (grant.text)}
    {@const Icon = grantIcons[grant.kind]}
    <li class="flex gap-3 wrap-anywhere break-keep">
      <Icon class="mt-[0.125em] size-[1.25em] shrink-0 text-primary" aria-hidden="true" />
      {grant.text}
    </li>
  {/each}
</ul>
