import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:ziesocial/core/network.dart';
import 'package:ziesocial/main.dart';
import 'package:ziesocial/viewmodel/comment_viewmodel.dart';
import 'package:ziesocial/viewmodel/create_post_viewmodel.dart';
import 'package:ziesocial/viewmodel/login_viewmodel.dart';
import 'package:ziesocial/viewmodel/memory_viewmodel.dart';
import 'package:ziesocial/viewmodel/post_viewmodel.dart';
import 'package:ziesocial/viewmodel/profile_viewmodel.dart';
import 'package:ziesocial/viewmodel/register_viewmodel.dart';
import 'package:ziesocial/viewmodel/story_viewmodel.dart';

void main() {
  testWidgets('App smoke test - loads HomeView', (WidgetTester tester) async {
    final apiClient = ApiClient();

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(
            create: (_) => RegisterViewModel(apiClient),
          ),
          ChangeNotifierProvider(
            create: (_) => LoginViewModel(apiClient),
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
        ],
        child: const MyApp(),
      ),
    );

    expect(find.text('ZieSocial'), findsOneWidget);
  });
}
