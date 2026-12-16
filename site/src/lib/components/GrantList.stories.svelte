<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import GrantList from './GrantList.svelte';

  // 앱이 할 수 있는 일의 목록. 클라이언트 승인 화면과 연결된 앱 화면이 쓴다
  const { Story } = defineMeta({
    title: 'Components/GrantList',
    component: GrantList,
    tags: ['autodocs'],
    args: {
      grants: [
        { kind: 'profile', text: '내 이메일 주소와 이름 보기' },
        { kind: 'stay', text: '매번 로그인하지 않고 계속 연결하기' }
      ]
    }
  });
</script>

<Story name="이메일 주소와 이름, 계속 연결" exportName="Default" />

<!-- 주소로 된 앱은 이메일 주소와 이름을 받지 않는다 -->
<Story
  name="주소로 된 앱"
  exportName="UrlClient"
  args={{
    grants: [
      { kind: 'read', text: '내 일정, 할 일, 약속 보기' },
      { kind: 'write', text: '내 일정, 할 일, 약속 수정하기' },
      { kind: 'stay', text: '매번 로그인하지 않고 계속 연결하기' }
    ]
  }}
/>

<!-- 설명을 정하지 않은 권한은 이름을 그대로 보인다 -->
<Story
  name="설명 없는 권한"
  exportName="UnknownScope"
  args={{
    grants: [
      { kind: 'profile', text: '내 이메일 주소와 이름 보기' },
      { kind: 'scope', text: 'https://www.googleapis.com/auth/calendar.events.readonly' }
    ]
  }}
/>
