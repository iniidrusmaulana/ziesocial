import 'package:flutter/material.dart';

class ShellRouteNames {
  ShellRouteNames._();

  static const String login = '/login';
  static const String register = '/register';
  static const String splash = '/splash';
  static const String storyViewer = '/story-viewer';
  static const String storyCreator = '/story-creator';
  static const String dmChat = '/dm-chat';

  static bool isFullscreenRoute(Route<dynamic>? route) {
    final name = route?.settings.name;
    return name == login ||
        name == register ||
        name == splash ||
        name == storyViewer ||
        name == storyCreator ||
        name == dmChat;
  }
}

class ShellLayoutMetrics {
  ShellLayoutMetrics._();

  static const double bottomNavBarHeight = 68.0;
  static const double bottomNavBarMargin = 16.0;
  static const double bottomNavClearance = 116.0;

  static double contentBottomPadding(BuildContext context) {
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return bottomNavClearance + safeBottom;
  }

  static double modalBottomPadding(BuildContext context) {
    final viewInsetsBottom = MediaQuery.viewInsetsOf(context).bottom;
    if (viewInsetsBottom > 0) {
      return viewInsetsBottom + 12.0;
    }
    final safeBottom = MediaQuery.paddingOf(context).bottom;
    return safeBottom + bottomNavBarHeight + bottomNavBarMargin + 16.0;
  }
}

class MainShellScope extends InheritedWidget {
  final int currentTabIndex;
  final ValueChanged<int> selectTab;
  final VoidCallback openOwnProfile;
  final Future<T?> Function<T>(Route<T> route) pushInCurrentTab;
  final ValueChanged<bool> setFullscreenOverride;

  const MainShellScope({
    super.key,
    required this.currentTabIndex,
    required this.selectTab,
    required this.openOwnProfile,
    required this.pushInCurrentTab,
    required this.setFullscreenOverride,
    required super.child,
  });

  static MainShellScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<MainShellScope>();
  }

  @override
  bool updateShouldNotify(MainShellScope oldWidget) {
    return currentTabIndex != oldWidget.currentTabIndex;
  }
}
