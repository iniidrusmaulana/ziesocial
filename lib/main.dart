import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ziesocial/core/app_colors.dart';
import 'package:ziesocial/core/network.dart';
import 'package:ziesocial/core/shell_navigation.dart';
import 'package:ziesocial/view/home_view.dart';
import 'package:ziesocial/view/login_view.dart';
import 'package:ziesocial/viewmodel/comment_viewmodel.dart';
import 'package:ziesocial/viewmodel/create_post_viewmodel.dart';
import 'package:ziesocial/viewmodel/dm_viewmodel.dart';
import 'package:ziesocial/viewmodel/highlight_viewmodel.dart';
import 'package:ziesocial/viewmodel/login_viewmodel.dart';
import 'package:ziesocial/viewmodel/memory_viewmodel.dart';
import 'package:ziesocial/viewmodel/post_viewmodel.dart';
import 'package:ziesocial/viewmodel/profile_viewmodel.dart';
import 'package:ziesocial/viewmodel/register_viewmodel.dart';
import 'package:ziesocial/viewmodel/story_viewmodel.dart';

final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

void main() {
  final apiClient = ApiClient();
  final loginViewModel = LoginViewModel(apiClient);
  bool isHandlingSessionExpired = false;

  ApiClient.onSessionExpired = () {
    if (isHandlingSessionExpired) return;
    isHandlingSessionExpired = true;
    loginViewModel.logout();

    final nav = appNavigatorKey.currentState;
    if (nav != null) {
      nav
          .push(
            MaterialPageRoute(
              settings: const RouteSettings(name: ShellRouteNames.login),
              builder: (_) => const LoginView(),
            ),
          )
          .whenComplete(() {
            isHandlingSessionExpired = false;
          });
    } else {
      isHandlingSessionExpired = false;
    }
  };

  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => RegisterViewModel(apiClient),
        ),
        ChangeNotifierProvider.value(
          value: loginViewModel,
        ),
        ChangeNotifierProvider(
          create: (_) => CreatePostViewModel(apiClient),
        ),
        ChangeNotifierProvider(
          create: (_) => PostViewModel(apiClient),
        ),
        ChangeNotifierProvider(
          create: (_) => CommentViewModel(apiClient),
        ),
        ChangeNotifierProvider(
          create: (_) => ProfileViewModel(apiClient),
        ),
        ChangeNotifierProvider(
          create: (_) => StoryViewModel(apiClient),
        ),
        ChangeNotifierProvider(
          create: (_) => MemoryViewModel(apiClient),
        ),
        ChangeNotifierProvider(
          create: (_) => HighlightViewModel(apiClient),
        ),
        ChangeNotifierProvider(
          create: (_) => DmViewModel(apiClient),
        ),
      ],
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: appNavigatorKey,
      title: 'ZieSocial',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: const ColorScheme.dark(
          surface: StitchColors.surface,
          onSurface: StitchColors.onSurface,
          primary: StitchColors.primary,
          onPrimary: StitchColors.onPrimary,
          secondary: StitchColors.secondary,
          onSecondary: StitchColors.onSecondary,
          error: StitchColors.error,
        ),
        scaffoldBackgroundColor: StitchColors.background,
        appBarTheme: const AppBarTheme(
          backgroundColor: StitchColors.surfaceContainerLow,
          foregroundColor: StitchColors.onSurface,
          elevation: 0,
        ),
      ),
      home: const HomeView(),
    );
  }
}
