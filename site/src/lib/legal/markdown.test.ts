import { describe, expect, it } from 'vitest';
import { sectionId } from './markdown';

describe('sectionId', () => {
  it('맨 앞 번호가 5.이면 s5를 준다', () => {
    expect(sectionId('5. 개인정보의 제3자 제공')).toBe('s5');
  });

  it('맨 앞 번호가 1.5.처럼 겹쳐 있으면 점을 하이픈으로 바꿔 s1-5를 준다', () => {
    expect(sectionId('1.5. 다른 앱 연결')).toBe('s1-5');
  });

  it('두 자리 번호도 그대로 쓴다', () => {
    expect(sectionId('10. 방침의 변경')).toBe('s10');
  });

  it('맨 앞에 번호가 없으면 주지 않는다', () => {
    expect(sectionId('제4조 (회원 가입과 계정)')).toBeNull();
    expect(sectionId('모모밋 개인정보처리방침')).toBeNull();
  });

  it('번호 뒤에 마침표가 없으면 주지 않는다', () => {
    expect(sectionId('5 개인정보의 제3자 제공')).toBeNull();
    expect(sectionId('1.5 다른 앱 연결')).toBeNull();
  });

  it('숫자가 제목 중간에만 있으면 주지 않는다', () => {
    expect(sectionId('만 14세 미만 아동')).toBeNull();
    expect(sectionId('부록 2. 용어')).toBeNull();
  });
});
