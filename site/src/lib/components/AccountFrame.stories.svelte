<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import AccountFrame from './AccountFrame.svelte';

  // 계정 화면(로그인, 회원가입 등)이 함께 쓰는 틀. 휴대폰에서는 화면을 채우고, 넓은 화면에서는 가운데 카드로 보인다
  const { Story } = defineMeta({
    title: 'Components/AccountFrame',
    component: AccountFrame,
    tags: ['autodocs'],
    parameters: { layout: 'fullscreen' }
  });
</script>

<Story
  name="안내 문구만"
  exportName="Lead"
  args={{ title: '이메일 인증', lead: '인증 코드를 받을 이메일을 입력해주세요.' }}
>
  {#snippet template(args)}
    <AccountFrame title={args.title} lead={args.lead} notice={args.notice}>
      <p>화면마다 입력 칸과 버튼이 들어가는 자리</p>
    </AccountFrame>
  {/snippet}
</Story>

<Story
  name="알림이 있을 때"
  exportName="WithNotice"
  args={{
    title: '로그인',
    lead: '일상을 계획하고 기록하세요',
    notice: { text: '요청이 너무 많습니다.\n30초 뒤에 다시 시도해주세요', tone: 'error' }
  }}
>
  {#snippet template(args)}
    <AccountFrame title={args.title} lead={args.lead} notice={args.notice}>
      <p>화면마다 입력 칸과 버튼이 들어가는 자리</p>
    </AccountFrame>
  {/snippet}
</Story>

<!-- 로그인, 게스트 참여, 회원가입처럼 개인정보를 넣는 화면은 보호 조치 안내 링크를 더한다 -->
<Story
  name="보호 조치 안내가 있을 때"
  exportName="WithTrust"
  args={{ title: '로그인', trust: true }}
>
  {#snippet template(args)}
    <AccountFrame title={args.title} trust={args.trust}>
      <p>화면마다 입력 칸과 버튼이 들어가는 자리</p>
    </AccountFrame>
  {/snippet}
</Story>
