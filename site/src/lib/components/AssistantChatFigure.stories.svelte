<script module lang="ts">
  import { defineMeta } from '@storybook/addon-svelte-csf';
  import '#lib/landing/style.css';
  import { landingBody } from './landing-body.js';
  import AssistantChatFigure from './AssistantChatFigure.svelte';

  const { Story } = defineMeta({
    title: 'Components/AssistantChatFigure',
    component: AssistantChatFigure,
    tags: ['autodocs'],
    beforeEach: landingBody,
    args: {
      label:
        'AI 비서에게 말과 글로 부탁하자 모모밋에 저녁 약속 일정과 장소 정하기 할 일이 들어가는 대화',
      assistant: 'AI 비서',
      placeholder: '메시지 입력',
      voice: '금요일 저녁 7시에 길동이랑 저녁 약속 잡아 줘',
      reply: "12월 19일 금요일 저녁 7시에 '길동이랑 저녁'을 넣었어요.",
      schedule: { title: '길동이랑 저녁', when: '12월 19일(금) 19:00' },
      typed: '전날 장소 정하기도 할 일로 넣어 줘',
      followUp: "12월 18일 할 일에 '저녁 장소 정하기'를 넣었어요.",
      todo: { title: '저녁 장소 정하기', when: '12월 18일(목)까지' }
    }
  });
</script>

<Story name="AI 비서와 나누는 대화(움직임)" exportName="Default" />

<!-- 움직임 줄이기를 켠 화면과 같은 모습이다 -->
<Story name="대화가 끝난 모습" exportName="Still" args={{ still: true }} />

<Story
  name="좁은 화면(휴대폰)"
  exportName="Narrow"
  globals={{ viewport: { value: 'mobile1', isRotated: false } }}
/>
