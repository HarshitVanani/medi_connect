import 'package:flutter/foundation.dart';

/// Lets any screen ask the bottom navigation to switch tabs.
class ShellNavigation {
  ShellNavigation._();

  /// Set to a tab index; MainShell switches to it and resets this to null.
  static final ValueNotifier<int?> requestedTab = ValueNotifier<int?>(null);
}
