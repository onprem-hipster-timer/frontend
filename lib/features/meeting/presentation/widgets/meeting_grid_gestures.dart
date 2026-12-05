import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// 격자를 칠하는 터치 기기(마우스는 따로 받는다)
const _touchDevices = {
  PointerDeviceKind.touch,
  PointerDeviceKind.stylus,
  PointerDeviceKind.invertedStylus,
  PointerDeviceKind.unknown,
};

/// 터치의 누르기(한 칸)와 길게 누른 뒤 끌기(여러 칸)
Map<Type, GestureRecognizerFactory> meetingTouchGestures({
  required ValueChanged<Offset> onTap,
  required ValueChanged<Offset> onStart,
  required ValueChanged<Offset> onMove,
  required ValueChanged<Offset> onEnd,
  required VoidCallback onCancel,
}) => {
  TapGestureRecognizer:
      GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
        () => TapGestureRecognizer(supportedDevices: _touchDevices),
        (recognizer) =>
            recognizer.onTapUp = (details) => onTap(details.localPosition),
      ),
  LongPressGestureRecognizer:
      GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
        () => LongPressGestureRecognizer(supportedDevices: _touchDevices),
        (recognizer) => recognizer
          ..onLongPressStart = (details) {
            HapticFeedback.selectionClick();
            onStart(details.globalPosition);
          }
          ..onLongPressMoveUpdate = (details) {
            onMove(details.globalPosition);
          }
          ..onLongPressEnd = (details) {
            onEnd(details.globalPosition);
          }
          ..onLongPressCancel = onCancel,
      ),
};
