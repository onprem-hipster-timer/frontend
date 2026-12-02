<!-- 처음에는 숨겨 두고 static/landing/consent-banner.js가 보이거나 숨긴다 -->
<div
  id="consent-banner"
  class="consent-banner"
  role="dialog"
  aria-labelledby="consent-banner-title"
  hidden
>
  <p id="consent-banner-title" class="consent-banner-title">
    더 편한 화면을 만드는 데 도움을 주시겠어요?
  </p>
  <p class="consent-banner-text">
    입력한 내용은 가려지고, 거부해도 그대로 쓸 수 있어요. 허용하면 화면 이용 기록이 Microsoft
    Clarity(미국)로 전송되어 최대 9개월 보관됩니다.
    <a href="/privacy" target="_blank" rel="noopener">개인정보처리방침</a>
  </p>
  <div class="consent-banner-actions">
    <button type="button" class="consent-banner-btn" data-consent="denied">거부</button>
    <button type="button" class="consent-banner-btn primary" data-consent="granted">허용</button>
  </div>
</div>
