import { describe, expect, it } from 'vitest';
import { backAction } from './back';

const origin = 'https://mo.momeet.date';

describe('backAction', () => {
  it('이 사이트의 다른 페이지에서 같은 탭으로 왔으면 뒤로 간다', () => {
    expect(backAction(`${origin}/meet`, origin, 3, false)).toBe('history');
  });

  it('다른 사이트에서 왔으면 뒤로 가지 않고 링크대로 홈으로 간다', () => {
    expect(backAction('https://search.example/q', origin, 3, false)).toBe('link');
  });

  it('리퍼러 없이 새 탭으로 열렸으면 탭을 닫는다', () => {
    expect(backAction('', origin, 1, false)).toBe('close');
  });

  it('다른 페이지가 연 탭이면 이 사이트에서 왔어도 기록이 없을 때 탭을 닫는다', () => {
    expect(backAction(`${origin}/`, origin, 1, true)).toBe('close');
  });

  it('다른 페이지가 연 탭이면 다른 사이트에서 왔어도 탭을 닫는다', () => {
    expect(backAction('https://search.example/q', origin, 2, true)).toBe('close');
  });

  it('리퍼러를 읽을 수 없고 기록이 있으면 링크대로 홈으로 간다', () => {
    expect(backAction('not a url', origin, 2, false)).toBe('link');
  });
});
