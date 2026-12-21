import 'package:appflowy_editor/src/editor/util/platform_extension.dart';
import 'package:flutter/widgets.dart';

typedef KeyboardHeightCallback = void Function(double height);

// نسخة محلية بديلة عن keyboard_height_plugin: بنقيس ارتفاع الكيبورد من
// viewInsets بتاع Flutter، فمش محتاجين بلاجن أصلي ولا compileSdk أحدث.
class KeyboardHeightObserver {
  static int androidSDKVersion = -1;

  KeyboardHeightObserver._() {
    WidgetsBinding.instance.addObserver(_InsetsObserver());
  }

  static final KeyboardHeightObserver instance = KeyboardHeightObserver._();

  static double currentKeyboardHeight = 0;

  final List<KeyboardHeightCallback> _listeners = [];

  void addListener(KeyboardHeightCallback listener) {
    _listeners.add(listener);
  }

  void removeListener(KeyboardHeightCallback listener) {
    _listeners.remove(listener);
  }

  void dispose() {
    _listeners.clear();
  }

  void notify(double height) {
    // على أندرويد القيمة بتتبعت مرتين بنفس الرقم
    if (PlatformExtension.isAndroid && height == currentKeyboardHeight) {
      return;
    }
    currentKeyboardHeight = height;
    for (final listener in List<KeyboardHeightCallback>.of(_listeners)) {
      listener(height);
    }
  }
}

class _InsetsObserver with WidgetsBindingObserver {
  @override
  void didChangeMetrics() {
    final views = WidgetsBinding.instance.platformDispatcher.views;
    if (views.isEmpty) return;
    final view = views.first;
    final ratio = view.devicePixelRatio == 0 ? 1.0 : view.devicePixelRatio;
    KeyboardHeightObserver.instance.notify(view.viewInsets.bottom / ratio);
  }
}
