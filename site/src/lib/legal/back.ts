export type BackAction = 'history' | 'close' | 'link';

// 돌아가기: 이 사이트에서 같은 탭으로 왔으면 뒤로, 새 탭으로 열렸으면 탭을 닫고, 둘 다 아니면 링크대로 홈으로 간다
export function backAction(
  referrer: string,
  origin: string,
  historyLength: number,
  openedByPage: boolean
): BackAction {
  if (URL.canParse(referrer) && new URL(referrer).origin === origin && historyLength > 1) {
    return 'history';
  }

  if (openedByPage || historyLength === 1) return 'close';

  return 'link';
}
