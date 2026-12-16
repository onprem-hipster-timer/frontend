import 'package:material_ui/material_ui.dart';
import 'package:momeet/shared/ui/ui.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

@widgetbook.UseCase(name: '고친 칸 알림', type: AppChangeFlash, path: '[공통]/입력 양식')
Widget appChangeFlash(BuildContext context) {
  final day = context.knobs.int.slider(
    label: '시작 날짜',
    description: '바꾸면 반복 칸이 시작 요일을 따라 저절로 바뀌고, 그 칸이 잠깐 밝아진다',
    initialValue: 2,
    min: 1,
    max: 7,
  );
  const names = ['월', '화', '수', '목', '금', '토', '일'];
  final name = names[(day - 1) % 7];
  // 앱에서는 일정 입력 시트의 반복·종료 칸이 이렇게 알린다
  return ColoredBox(
    color: Theme.of(context).colorScheme.surface,
    child: Align(
      alignment: Alignment.topCenter,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: AppChangeFlash(
          token: day,
          child: AppPickerField(
            label: '반복',
            icon: Icons.repeat,
            value: '매주 $name요일',
            onTap: () {},
          ),
        ),
      ),
    ),
  );
}
