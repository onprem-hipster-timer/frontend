<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import '#lib/landing/style.css';
  import { landingBody } from './landing-body.js';
  import HowItWorks from './HowItWorks.svelte';

  const { Story } = defineMeta({
    title: 'Components/HowItWorks',
    component: HowItWorks,
    tags: ['autodocs'],
    beforeEach: landingBody
  });
</script>

<!-- 랜딩에서는 단계가 스크롤하면 하나씩 나타나고(static/landing/script.js), 다른 페이지와 여기서는 처음부터 보인다 -->
<Story
  name="랜딩"
  exportName="Landing"
  args={{
    title: '3분이면 오늘 하루가 정리됩니다',
    steps: [
      { title: '오늘 일정 확인', text: '캘린더를 열면 오늘의 약속이 한눈에 보입니다.' },
      { title: '할 일 정리', text: '빈 시간에 해야 할 일을 투두리스트에 추가하세요.' },
      { title: '하나씩 실행', text: '타이머를 켜고 집중하세요. 완료하면 다음 할 일로.' }
    ]
  }}
/>

<Story
  name="모임 소개(긴 단계 이름)"
  exportName="Meet"
  args={{
    title: '만들고, 보내고, 확인하세요',
    steps: [
      {
        title: '날짜를 고르고 모임을 만드세요',
        text: '후보 날짜와 받는 방식을 고르면 모임 링크가 생깁니다.'
      },
      {
        title: '링크나 QR로 보내세요',
        text: '링크를 복사해 단톡방에 붙이거나, 만나서 QR 코드를 보여 주세요.'
      },
      {
        title: '모두 되는 시간을 확인하세요',
        text: '각자 되는 시간을 칠하면 많이 되는 시간부터 추천 시간에 모입니다.'
      }
    ]
  }}
/>

<Story
  name="두 단계"
  exportName="TwoSteps"
  args={{
    title: '고르고, 시작하세요',
    steps: [
      {
        title: '할 일을 고르세요',
        text: '할 일 옆 재생 버튼을 누르면 그 할 일을 고른 채 타이머 창이 열립니다.'
      },
      {
        title: '집중 시간을 정하고 시작하세요',
        text: '15분, 25분, 45분, 60분 중에 고르거나 직접 넣고 시작합니다.'
      }
    ]
  }}
/>

<Story
  name="좁은 화면(휴대폰, 타이머 안내)"
  exportName="Narrow"
  globals={{ viewport: { value: 'mobile1', isRotated: false } }}
  args={{
    title: '고르고, 시작하고, 남기세요',
    steps: [
      {
        title: '할 일을 고르세요',
        text: '할 일 옆 재생 버튼을 누르면 그 할 일을 고른 채 타이머 창이 열립니다.'
      },
      {
        title: '집중 시간을 정하고 시작하세요',
        text: '15분, 25분, 45분, 60분 중에 고르거나 직접 넣고 시작합니다.'
      },
      {
        title: '집중한 흔적이 남습니다',
        text: '타이머 목록에 시작과 끝 시각이 남고, 할 일마다 집중한 시간이 더해져 보입니다.'
      }
    ]
  }}
/>
