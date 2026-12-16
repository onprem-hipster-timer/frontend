<script lang="ts">
  type Item = { title: string; when: string };

  type Props = {
    // 화면 읽기 프로그램이 그림 대신 읽는 한 줄. 말풍선은 읽지 않는다
    label: string;
    assistant: string;
    placeholder: string;
    // 말로 한 요청, 그 답, 만들어진 일정
    voice: string;
    reply: string;
    schedule: Item;
    // 글로 친 요청, 그 답, 만들어진 할 일
    typed: string;
    followUp: string;
    todo: Item;
    // 움직이지 않고 대화가 끝난 모습만 보인다
    still?: boolean;
  };

  let {
    label,
    assistant,
    placeholder,
    voice,
    reply,
    schedule,
    typed,
    followUp,
    todo,
    still = false
  }: Props = $props();

  // 글 길이와 상관없이 정한 시간 안에 받아 적고 친다. 낱말·글자마다 차례(--i)와 개수(--n)를 넘긴다
  const voiceWords = $derived(voice.split(/(?<=\s)/));

  const typedChars = $derived([...typed]);
</script>

<figure class={['phone-preview', 'chat', still && 'still']} role="img" aria-label={label}>
  <div class="screen" aria-hidden="true">
    <div class="head"><span class="avatar"></span>{assistant}</div>

    <div class="log">
      <div class="row me row-voice">
        <div class="row-in"><p class="bubble">{voice}</p></div>
      </div>
      <div class="row think think-1">
        <div class="row-in">
          <p class="bubble dots"><span></span><span></span><span></span></p>
        </div>
      </div>
      <div class="row row-reply">
        <div class="row-in"><p class="bubble">{reply}</p></div>
      </div>
      <div class="row row-schedule">
        <div class="row-in">
          <p class="event"><b>{schedule.title}</b><span>{schedule.when}</span></p>
        </div>
      </div>
      <div class="row me row-typed">
        <div class="row-in"><p class="bubble">{typed}</p></div>
      </div>
      <div class="row think think-2">
        <div class="row-in">
          <p class="bubble dots"><span></span><span></span><span></span></p>
        </div>
      </div>
      <div class="row row-follow">
        <div class="row-in"><p class="bubble">{followUp}</p></div>
      </div>
      <div class="row row-todo">
        <div class="row-in">
          <p class="todo"><span class="check"></span><b>{todo.title}</b><span>{todo.when}</span></p>
        </div>
      </div>
    </div>

    <div class="input">
      <div class="field">
        <span class="placeholder">{placeholder}</span>
        <span class="wave"><i></i><i></i><i></i><i></i><i></i><i></i><i></i></span>
        <span class="said" style:--n={voiceWords.length}>
          {#each voiceWords as word, i (i)}<span class="word" style:--i={i}>{word}</span>{/each}
        </span>
        <span class="typing" style:--n={typedChars.length}>
          {#each typedChars as char, i (i)}<span class="char" style:--i={i}>{char}</span>{/each}
        </span>
      </div>
      <span class="mic">
        <svg viewBox="0 0 24 24" width="16" height="16">
          <rect x="9" y="3" width="6" height="12" rx="3" />
          <path d="M5.5 11a6.5 6.5 0 0 0 13 0M12 17.5V21" fill="none" />
        </svg>
      </span>
    </div>
  </div>
</figure>

<style>
  /* 한 바퀴 20초. 기본 모양은 대화가 끝난 모습이고, 움직임은 그 위에 얹는다 */
  .chat {
    --loop: 20s;
    --event: #009688;
  }

  .screen {
    display: flex;
    flex-direction: column;
    height: 520px;
    background: var(--surface);
    border-radius: 28px;
    box-shadow:
      0 0 0 1px rgba(0, 0, 0, 0.08),
      0 16px 48px rgba(15, 23, 42, 0.12);
    overflow: hidden;
    font-size: 0.8125rem;
    line-height: 1.45;
    word-break: keep-all;
    overflow-wrap: anywhere;
  }

  .head {
    display: flex;
    align-items: center;
    gap: 0.5rem;
    padding: 1.25rem 1rem 0.75rem;
    font-weight: 700;
    border-bottom: 1px solid rgba(0, 0, 0, 0.06);
  }

  .avatar {
    width: 1.375rem;
    height: 1.375rem;
    border-radius: 50%;
    background: linear-gradient(135deg, #93c5fd, var(--accent));
  }

  /* 새 말풍선이 아래에서 올라오고, 넘치면 위쪽부터 흐리게 밀려난다 */
  .log {
    flex: 1;
    min-height: 0;
    display: flex;
    flex-direction: column;
    justify-content: flex-end;
    overflow: hidden;
    padding: 0 0.875rem 0.75rem;
    mask-image: linear-gradient(to bottom, transparent, #000 1.25rem);
    animation: log var(--loop) linear infinite;
  }

  .row {
    display: grid;
    grid-template-rows: 1fr;
  }

  .row-in {
    min-height: 0;
    overflow: hidden;
    display: flex;
    padding-top: 0.5rem;
  }

  .me .row-in {
    justify-content: flex-end;
  }

  .bubble {
    max-width: 82%;
    margin: 0;
    padding: 0.5rem 0.75rem;
    border-radius: 1rem 1rem 1rem 0.25rem;
    background: var(--surface-alt);
  }

  .me .bubble {
    border-radius: 1rem 1rem 0.25rem 1rem;
    background: var(--accent);
    color: #fff;
  }

  .think {
    grid-template-rows: 0fr;
    opacity: 0;
  }

  .dots {
    display: flex;
    gap: 0.25rem;
    padding: 0.75rem 0.875rem;
  }

  .dots span {
    width: 0.375rem;
    height: 0.375rem;
    border-radius: 50%;
    background: var(--ink-muted);
    animation: dot 1s ease-in-out infinite;
  }

  .dots span:nth-child(2) {
    animation-delay: 0.15s;
  }

  .dots span:nth-child(3) {
    animation-delay: 0.3s;
  }

  /* 앱 달력의 일정 막대처럼 색을 꽉 채우고 흰 굵은 글씨로 쓴다 */
  .event,
  .todo {
    display: grid;
    margin: 0;
    width: 82%;
    padding: 0.5rem 0.75rem;
    border-radius: var(--radius-sm);
  }

  .event {
    background: var(--event);
    color: #fff;
  }

  .event span,
  .todo span {
    font-size: 0.75rem;
    opacity: 0.85;
  }

  .todo {
    grid-template-columns: auto 1fr;
    column-gap: 0.5rem;
    box-shadow: inset 0 0 0 1px rgba(0, 0, 0, 0.1);
  }

  .todo span:not(.check) {
    grid-column: 2;
  }

  .check {
    grid-row: span 2;
    align-self: center;
    width: 1rem;
    height: 1rem;
    border-radius: 50%;
    box-shadow: inset 0 0 0 1.5px var(--event);
  }

  .input {
    display: flex;
    align-items: flex-end;
    gap: 0.5rem;
    margin: 0 0.75rem 1rem;
    padding: 0.375rem 0.375rem 0.375rem 0.875rem;
    border-radius: 1.25rem;
    box-shadow: inset 0 0 0 1px rgba(0, 0, 0, 0.12);
  }

  .field {
    position: relative;
    flex: 1;
    min-width: 0;
    min-height: 1.75rem;
    display: flex;
    flex-direction: column;
    justify-content: center;
  }

  .placeholder,
  .wave {
    position: absolute;
    inset: 0;
    display: flex;
    align-items: center;
  }

  .placeholder {
    color: var(--ink-muted);
    white-space: nowrap;
    overflow: hidden;
    animation: placeholder var(--loop) linear infinite;
  }

  .wave {
    gap: 3px;
    opacity: 0;
    animation: wave var(--loop) linear infinite;
  }

  .wave i {
    width: 3px;
    height: 1rem;
    border-radius: 2px;
    background: var(--accent);
    animation: bar 0.8s ease-in-out infinite alternate;
  }

  .wave i:nth-child(2n) {
    animation-delay: -0.3s;
  }

  .wave i:nth-child(3n) {
    animation-delay: -0.55s;
  }

  /* 입력창 안의 글은 숨길 때 글자 크기를 0으로 둬 자리를 차지하지 않는다 */
  .said,
  .typing {
    font-size: 0;
  }

  .said {
    animation: said var(--loop) linear infinite;
  }

  .typing {
    animation: typing var(--loop) linear infinite;
  }

  .typing::after {
    content: '';
    display: inline-block;
    width: 1.5px;
    height: 1.1em;
    margin-left: 1px;
    vertical-align: -0.2em;
    background: var(--accent);
    animation: caret 0.9s steps(1) infinite;
  }

  /* 낱말·글자마다 같은 모양을 시작만 늦춰 돌린다. 한 바퀴의 뒤 절반 동안 보이므로 지연에서 절반을 뺀다 */
  .word {
    animation: word var(--loop) linear infinite;
    animation-delay: calc(2.4s + 0.6s * var(--i) / var(--n) - var(--loop) / 2);
  }

  .char {
    animation: char var(--loop) linear infinite;
    animation-delay: calc(7.9s + 2s * var(--i) / var(--n) - var(--loop) / 2);
  }

  .mic {
    position: relative;
    flex: none;
    display: grid;
    place-items: center;
    width: 1.75rem;
    height: 1.75rem;
    border-radius: 50%;
    background: var(--surface-alt);
    color: var(--ink-light);
    animation: mic var(--loop) linear infinite;
  }

  .mic::after {
    content: '';
    position: absolute;
    inset: 0;
    border-radius: 50%;
    background: var(--accent);
    opacity: 0;
    animation: ring var(--loop) ease-out infinite;
  }

  .mic svg {
    position: relative;
    z-index: 1;
    fill: currentColor;
    stroke: currentColor;
    stroke-width: 2;
    stroke-linecap: round;
  }

  .row-voice {
    animation: row-voice var(--loop) infinite;
  }

  .think-1 {
    animation: think-1 var(--loop) infinite;
  }

  .row-reply {
    animation: row-reply var(--loop) infinite;
  }

  .row-schedule {
    animation: row-schedule var(--loop) infinite;
  }

  .row-typed {
    animation: row-typed var(--loop) infinite;
  }

  .think-2 {
    animation: think-2 var(--loop) infinite;
  }

  .row-follow {
    animation: row-follow var(--loop) infinite;
  }

  .row-todo {
    animation: row-todo var(--loop) infinite;
  }

  .still *,
  .still *::after {
    animation: none !important;
  }

  @media (prefers-reduced-motion: reduce) {
    .chat *,
    .chat *::after {
      animation: none !important;
    }
  }

  /* 0.6초 듣기 → 2.4초 받아 적기 → 3.3초 보냄 → 3.9초 생각 → 5.2초 답 → 6초 일정
     → 7.6초 글 치기 → 10.2초 보냄 → 10.8초 생각 → 12초 답 → 13초 할 일 → 18초부터 비우고 쉰다 */
  /* 0%에서도 투명하게 두었다가 말풍선이 숨은 뒤 보인다. 반복이 끝날 때 말풍선과 한 프레임 어긋나도 끝난 대화가 비치지 않는다 */
  @keyframes log {
    0% {
      opacity: 0;
    }
    1%,
    90% {
      opacity: 1;
    }
    94%,
    100% {
      opacity: 0;
    }
  }

  @keyframes placeholder {
    0%,
    2.5%,
    17%,
    37.5%,
    52%,
    100% {
      opacity: 1;
    }
    3%,
    16.5%,
    38%,
    51.5% {
      opacity: 0;
    }
  }

  @keyframes wave {
    0%,
    3%,
    12%,
    100% {
      opacity: 0;
    }
    4%,
    11% {
      opacity: 1;
    }
  }

  @keyframes mic {
    0%,
    2.5%,
    12%,
    100% {
      background: var(--surface-alt);
      color: var(--ink-light);
    }
    3%,
    11.5% {
      background: var(--accent);
      color: #fff;
    }
  }

  @keyframes ring {
    0%,
    3%,
    11.01%,
    100% {
      opacity: 0;
      transform: none;
    }
    3.01%,
    7.01% {
      opacity: 0.4;
      transform: none;
    }
    7%,
    11% {
      opacity: 0;
      transform: scale(1.7);
    }
  }

  @keyframes said {
    0%,
    11.5%,
    16.5%,
    100% {
      font-size: 0;
    }
    11.51%,
    16.49% {
      font-size: 0.8125rem;
    }
  }

  @keyframes typing {
    0%,
    38%,
    51%,
    100% {
      font-size: 0;
    }
    38.01%,
    50.99% {
      font-size: 0.8125rem;
    }
  }

  @keyframes word {
    0%,
    50% {
      font-size: 0;
      opacity: 0;
    }
    50.01% {
      font-size: 1em;
      opacity: 0;
    }
    52%,
    100% {
      font-size: 1em;
      opacity: 1;
    }
  }

  @keyframes char {
    0%,
    50% {
      font-size: 0;
    }
    50.01%,
    100% {
      font-size: 1em;
    }
  }

  @keyframes caret {
    50% {
      opacity: 0;
    }
  }

  @keyframes bar {
    from {
      transform: scaleY(0.25);
    }
    to {
      transform: scaleY(1);
    }
  }

  @keyframes dot {
    0%,
    60%,
    100% {
      transform: none;
      opacity: 0.5;
    }
    30% {
      transform: translateY(-3px);
      opacity: 1;
    }
  }

  @keyframes row-voice {
    0%,
    16.5% {
      grid-template-rows: 0fr;
      opacity: 0;
      transform: translateY(0.75rem);
    }
    18.5%,
    100% {
      grid-template-rows: 1fr;
      opacity: 1;
      transform: none;
    }
  }

  @keyframes think-1 {
    0%,
    19.5%,
    27.5%,
    100% {
      grid-template-rows: 0fr;
      opacity: 0;
    }
    20.5%,
    26% {
      grid-template-rows: 1fr;
      opacity: 1;
    }
  }

  @keyframes row-reply {
    0%,
    26% {
      grid-template-rows: 0fr;
      opacity: 0;
      transform: translateY(0.75rem);
    }
    28%,
    100% {
      grid-template-rows: 1fr;
      opacity: 1;
      transform: none;
    }
  }

  @keyframes row-schedule {
    0%,
    30% {
      grid-template-rows: 0fr;
      opacity: 0;
      transform: scale(0.85);
    }
    32% {
      grid-template-rows: 1fr;
      opacity: 1;
      transform: scale(1.04);
    }
    33.5%,
    100% {
      grid-template-rows: 1fr;
      opacity: 1;
      transform: none;
    }
  }

  @keyframes row-typed {
    0%,
    51% {
      grid-template-rows: 0fr;
      opacity: 0;
      transform: translateY(0.75rem);
    }
    53%,
    100% {
      grid-template-rows: 1fr;
      opacity: 1;
      transform: none;
    }
  }

  @keyframes think-2 {
    0%,
    54%,
    61.5%,
    100% {
      grid-template-rows: 0fr;
      opacity: 0;
    }
    55%,
    60% {
      grid-template-rows: 1fr;
      opacity: 1;
    }
  }

  @keyframes row-follow {
    0%,
    60% {
      grid-template-rows: 0fr;
      opacity: 0;
      transform: translateY(0.75rem);
    }
    62%,
    100% {
      grid-template-rows: 1fr;
      opacity: 1;
      transform: none;
    }
  }

  @keyframes row-todo {
    0%,
    65% {
      grid-template-rows: 0fr;
      opacity: 0;
      transform: scale(0.85);
    }
    67% {
      grid-template-rows: 1fr;
      opacity: 1;
      transform: scale(1.04);
    }
    68.5%,
    100% {
      grid-template-rows: 1fr;
      opacity: 1;
      transform: none;
    }
  }
</style>
