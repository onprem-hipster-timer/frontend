<script lang="ts">
  import logo from '../../../../assets/google_g_logo.webp?no-inline';
  import { Button } from '#lib/components/ui/button/index.js';
  import { FieldSeparator } from '#lib/components/ui/field/index.js';

  // 로그인·회원가입 화면의 주 버튼 아래 '또는' 구분선과 "Google 계정으로 계속하기" 버튼.
  // 색과 모양은 앱(lib/features/auth/presentation/widgets/google_sign_in_button_view.dart)처럼 Google 브랜딩 가이드라인을 따른다
  type Props = {
    disabled?: boolean;
    onclick: () => void;
  };

  let { disabled = false, onclick }: Props = $props();
</script>

<div class="flex flex-col gap-4">
  <FieldSeparator class="md:*:data-[slot=field-separator-content]:bg-card">또는</FieldSeparator>
  <Button
    variant="outline"
    class="h-12 gap-2.5 rounded-full border-[#747775] bg-white text-base text-[#1f1f1f] hover:bg-[#f2f2f2] hover:text-[#1f1f1f] dark:border-[#8e918f] dark:bg-[#131314] dark:text-[#e3e3e3] dark:hover:bg-[#1f1f20]"
    {disabled}
    {onclick}
  >
    <img src={logo} alt="" width="20" height="20" />
    Google 계정으로 계속하기
  </Button>
</div>
