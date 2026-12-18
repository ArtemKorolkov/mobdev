import 'package:flutter/widgets.dart';

/// Приложение активно, только пока оно на переднем плане.
class AppActivity with WidgetsBindingObserver {
  AppLifecycleState lifecycle = AppLifecycleState.resumed;
  void Function()? onResumed;
  void Function()? onPaused;

  bool get isActive => lifecycle == AppLifecycleState.resumed;

  void start() {
    WidgetsBinding.instance.addObserver(this);
  }

  void stop() {
    WidgetsBinding.instance.removeObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final wasActive = isActive;
    lifecycle = state;
    if (!wasActive && isActive) {
      onResumed?.call();
    } else if (wasActive && !isActive) {
      onPaused?.call();
    }
  }
}
