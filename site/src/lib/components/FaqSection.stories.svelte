<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import '#lib/landing/style.css';
  import { landingBody } from './landing-body.js';
  import FaqSection from './FaqSection.svelte';

  const { Story } = defineMeta({
    title: 'Components/FaqSection',
    component: FaqSection,
    tags: ['autodocs'],
    beforeEach: landingBody
  });

  const meetItems = [
    {
      question: '가입해야 하나요?',
      answer:
        '모임을 만드는 사람은 로그인해야 합니다. 링크로 공유한 모임은 누구나 로그인 없이 볼 수 있고, 만든 사람이 게스트를 허용하면 닉네임과 비밀번호만으로 시간을 칠할 수 있습니다.'
    },
    {
      question: '휴대폰에서도 되나요?',
      answer: '네. 앱을 설치하지 않고 휴대폰 브라우저에서 링크를 열어 만들고 참여합니다.'
    },
    {
      question: '시간 없이 날짜만 고를 수 있나요?',
      answer:
        '네. 받는 방식을 날짜별로 고르면 되는 날만 받습니다. 매주 모이면 요일별로 받습니다. 시간별은 5일까지 받을 수 있습니다.'
    },
    {
      question: '만든 뒤에 고칠 수 있나요?',
      answer:
        '만든 사람은 모임 설정에서 제목, 날짜, 받는 방식, 시간, 공개 범위, 게스트 허용을 바꿀 수 있습니다. 참여자는 칠한 시간을 언제든 다시 고칠 수 있습니다.'
    },
    {
      question: '웬투밋(when2meet)을 써 봤는데 비슷하게 쓰나요?',
      answer:
        '네. 링크를 받은 사람이 되는 시간을 칠하는 방식으로 씁니다. 날짜만 받거나 요일별로도 받고, 모두 되는 시간은 내 달력에 일정으로 넣습니다.'
    }
  ];
</script>

<Story name="질문 다섯(모임 소개)" exportName="Many" args={{ items: meetItems }} />

<Story name="질문 둘" exportName="Few" args={{ items: meetItems.slice(0, 2) }} />

<Story
  name="좁은 화면(휴대폰)"
  exportName="Narrow"
  globals={{ viewport: { value: 'mobile1', isRotated: false } }}
  args={{ items: meetItems }}
/>
