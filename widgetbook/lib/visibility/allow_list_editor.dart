import 'package:material_ui/material_ui.dart';
import 'package:momeet/features/visibility/presentation/widgets/allow_list_editor.dart';
import 'package:widgetbook/widgetbook.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

const _errors = {
  '없음': null,
  '형식이 틀림': '이메일이나 도메인 형식이 아닙니다: momo@',
  '이미 넣음': '이미 넣었습니다: example.org',
};

@widgetbook.UseCase(name: '이메일·도메인 허용 목록', type: AllowListEditor, path: '[공유]')
Widget allowListEditor(BuildContext context) {
  final knobs = context.knobs;
  final filled = knobs.boolean(
    label: '넣은 항목 있음',
    initialValue: true,
    description: '이메일을 먼저, 도메인을 그 뒤에 넣은 순서대로 보인다',
  );
  final error = knobs.object.dropdown(
    label: '오류',
    options: _errors.keys.toList(),
  );
  final enabled = knobs.boolean(
    label: '누를 수 있음',
    initialValue: true,
    description: '저장하는 동안에는 넣거나 뺄 수 없다',
  );
  // 앱에서는 공유 설정 시트에서 '이메일·도메인 허용'을 고르면 그 아래에 펼쳐진다
  return SingleChildScrollView(
    padding: const EdgeInsets.all(16),
    child: _Editor(
      emails: [if (filled) 'momo@example.com'],
      domains: [if (filled) 'example.org'],
      error: _errors[error],
      enabled: enabled,
    ),
  );
}

/// 입력한 글자와 커서를 지키려고 칸의 controller를 여기서 가진다
class _Editor extends StatefulWidget {
  const _Editor({
    required this.emails,
    required this.domains,
    required this.error,
    required this.enabled,
  });

  final List<String> emails;
  final List<String> domains;
  final String? error;
  final bool enabled;

  @override
  State<_Editor> createState() => _EditorState();
}

class _EditorState extends State<_Editor> {
  final _draft = TextEditingController();

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AllowListEditor(
      emails: widget.emails,
      domains: widget.domains,
      draft: _draft,
      error: widget.error,
      enabled: widget.enabled,
      onSubmit: () {},
      onDraftChanged: () {},
      onRemove: (_) {},
    );
  }
}
