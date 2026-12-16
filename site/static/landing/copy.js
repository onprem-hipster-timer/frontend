// 소개 페이지의 코드 블록(data-copy)을 누르면 그 값을 클립보드에 복사하고, 옆의 상태 칸(role=status)에 결과를 잠깐 보인다
(function () {
  'use strict';

  document.querySelectorAll('[data-copy]').forEach(function (button) {
    var status = button.parentElement.querySelector('.copy-status');
    var timer = null;

    function show(text) {
      if (!status) return;
      status.textContent = text;
      clearTimeout(timer);
      timer = setTimeout(function () { status.textContent = ''; }, 2000);
    }

    button.addEventListener('click', function () {
      var value = button.getAttribute('data-copy');
      var failed = function () { show(button.getAttribute('data-copy-failed')); };

      if (!navigator.clipboard || !navigator.clipboard.writeText) {
        failed();
        return;
      }

      navigator.clipboard.writeText(value).then(function () {
        show(button.getAttribute('data-copy-done'));
      }, failed);
    });
  });
})();
