// 랜딩 페이지처럼 body에 landing-active를 둬 글꼴·색을 맞춘다(static/landing/script.js가 페이지에서 붙이는 클래스)
export function landingBody(): () => void {
  document.body.classList.add('landing-active');

  return () => document.body.classList.remove('landing-active');
}
