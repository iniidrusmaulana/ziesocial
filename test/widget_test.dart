import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:ziesocial/core/network.dart';
import 'package:ziesocial/core/shell_navigation.dart';
import 'package:ziesocial/main.dart';
import 'package:ziesocial/model/post_model.dart';
import 'package:ziesocial/view/comments_modal.dart';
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

    expect(find.text('ZieSocial'), findsOneWidget);
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);

    // Buka Login -> navbar bawah harus tersembunyi
    await tester.tap(find.widgetWithText(ElevatedButton, 'Login'));
    await tester.pumpAndSettle();
    expect(find.text('Masuk untuk melanjutkan dan menjelajahi komunitas'), findsOneWidget);
    expect(find.text('Explore'), findsNothing);
    expect(find.text('Alerts'), findsNothing);

    // Pindah ke Register -> navbar bawah tetap tersembunyi
    await tester.tap(find.text('Belum punya akun? Register di sini'));
    await tester.pumpAndSettle();
    expect(find.text('Buat Akun Baru'), findsOneWidget);
    expect(find.text('Explore'), findsNothing);
    expect(find.text('Alerts'), findsNothing);

    // Kembali ke Login lalu kembali ke Beranda -> navbar bawah muncul lagi
    final backToLogin = find.text('Sudah punya akun? Login di sini');
    await tester.ensureVisible(backToLogin);
    await tester.pumpAndSettle();
    await tester.tap(backToLogin);
    await tester.pumpAndSettle();
    final backHome = find.text('Kembali ke Beranda Publik');
    await tester.ensureVisible(backHome);
    await tester.pumpAndSettle();
    await tester.tap(backHome);
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Explore'), findsOneWidget);
    expect(find.text('Alerts'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);

    // Verifikasi rute fullscreen menyembunyikan navbar
    expect(
      ShellRouteNames.isFullscreenRoute(
        MaterialPageRoute(
          settings: const RouteSettings(name: ShellRouteNames.dmChat),
          builder: (_) => const SizedBox.shrink(),
        ),
      ),
      isTrue,
    );
  });

  testWidgets('CommentsModal at 360px shows auto-preview, expand/collapse, and guest redirect', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final fakeApi = _FakeCommentApiClient();
    final post = PostModel(
      id: 10,
      caption: 'Halo',
      image: '',
      createDate: '2026-01-01 10:00:00',
      updatedDate: '2026-01-01 10:00:00',
      likeCount: 0,
      commentCount: 4,
      author: AuthorModel(
        id: 1,
        username: 'pembuat_konten',
        name: 'Pembuat Konten',
      ),
    );

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => RegisterViewModel(fakeApi)),
          ChangeNotifierProvider(create: (_) => LoginViewModel(fakeApi)),
          ChangeNotifierProvider(create: (_) => PostViewModel(fakeApi)),
          ChangeNotifierProvider(create: (_) => CommentViewModel(fakeApi)),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => CommentsModal.show(context, post),
                child: const Text('Buka Komentar'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Buka Komentar'));
    await tester.pumpAndSettle();

    // Auto-preview tampil: balasan pertama pembuat (berlabel Pembuat) + tombol Lihat 2 balasan lainnya
    expect(find.text('Pembuat'), findsOneWidget);
    expect(find.text('Lihat 2 balasan lainnya'), findsOneWidget);

    // Tekan Lihat 2 balasan lainnya -> semua balasan tampil + tombol Sembunyikan balasan
    final expandFinder = find.text('Lihat 2 balasan lainnya');
    await tester.ensureVisible(expandFinder);
    await tester.pumpAndSettle();
    await tester.tap(expandFinder);
    await tester.pumpAndSettle();
    final collapseFinder = find.text('Sembunyikan balasan');
    expect(collapseFinder, findsOneWidget);
    expect(
      find.textContaining('Balasan tersembunyi pertama', findRichText: true),
      findsOneWidget,
    );

    // Lipat kembali
    await tester.ensureVisible(collapseFinder);
    await tester.pumpAndSettle();
    await tester.tap(collapseFinder);
    await tester.pumpAndSettle();
    expect(find.text('Lihat 2 balasan lainnya'), findsOneWidget);

    // Tamu menekan tombol Balas -> diarahkan ke Login
    final replyBtn = find.text('Balas').first;
    await tester.ensureVisible(replyBtn);
    await tester.pumpAndSettle();
    await tester.tap(replyBtn);
    await tester.pumpAndSettle();
    expect(
      find.text('Masuk untuk melanjutkan dan menjelajahi komunitas'),
      findsOneWidget,
    );
  });

  for (final size in const [
    Size(360, 640),
    Size(390, 844),
    Size(768, 1024),
    Size(1280, 800),
  ]) {
    testWidgets(
      'Responsive layout without overflow at ${size.width.toInt()}x${size.height.toInt()}',
      (WidgetTester tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final fakeApi = _FakeCommentApiClient();
        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider(create: (_) => RegisterViewModel(fakeApi)),
              ChangeNotifierProvider(create: (_) => LoginViewModel(fakeApi)),
              ChangeNotifierProvider(
                create: (_) => CreatePostViewModel(fakeApi),
              ),
              ChangeNotifierProvider(create: (_) => PostViewModel(fakeApi)),
              ChangeNotifierProvider(create: (_) => CommentViewModel(fakeApi)),
              ChangeNotifierProvider(create: (_) => ProfileViewModel(fakeApi)),
              ChangeNotifierProvider(create: (_) => StoryViewModel(fakeApi)),
              ChangeNotifierProvider(create: (_) => MemoryViewModel(fakeApi)),
              ChangeNotifierProvider(
                create: (_) => HighlightViewModel(fakeApi),
              ),
              ChangeNotifierProvider(create: (_) => DmViewModel(fakeApi)),
            ],
            child: const MyApp(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('ZieSocial'), findsOneWidget);
        expect(find.text('Home'), findsOneWidget);
        expect(find.text('Profile'), findsOneWidget);
      },
    );
  }
}

class _FakeCommentApiClient extends ApiClient {
  @override
  Future<Map<String, dynamic>> get(
    String url, {
    Map<String, String>? headers,
  }) async {
    if (url.contains('comments/read.php')) {
      return {
        'total_comment_count': 4,
        'post_author_id': 1,
        'data': [
          {
            'id': 100,
            'user_id': 2,
            'post_id': 10,
            'parent_id': null,
            'reply_to_user_id': null,
            'reply_to_username': null,
            'text': 'Komentar utama uji responsif 360px dengan teks cukup panjang.',
            'create_date': '2026-12-09 17:00:00',
            'like_count': 1,
            'liked_by_me': false,
            'is_creator': false,
            'reply_count': 3,
            'author': {
              'id': 2,
              'username': 'pengguna_panjang_banget',
              'name': 'Pengguna Panjang',
              'avatar': '',
            },
            'preview_replies': [
              {
                'id': 101,
                'user_id': 1,
                'post_id': 10,
                'parent_id': 100,
                'reply_to_user_id': 2,
                'reply_to_username': 'pengguna_panjang_banget',
                'text': 'Terima kasih atas komentarnya!',
                'create_date': '2026-12-09 17:05:00',
                'like_count': 2,
                'liked_by_me': false,
                'is_creator': true,
                'author': {
                  'id': 1,
                  'username': 'pembuat_konten',
                  'name': 'Pembuat Konten',
                  'avatar': '',
                },
              },
            ],
          },
        ],
      };
    }

    if (url.contains('comments/replies.php')) {
      return {
        'total_replies': 3,
        'page': 1,
        'limit': 10,
        'has_more': false,
        'data': [
          {
            'id': 101,
            'user_id': 1,
            'post_id': 10,
            'parent_id': 100,
            'reply_to_user_id': 2,
            'reply_to_username': 'pengguna_panjang_banget',
            'text': 'Terima kasih atas komentarnya!',
            'create_date': '2026-12-09 17:05:00',
            'like_count': 2,
            'liked_by_me': false,
            'is_creator': true,
            'author': {
              'id': 1,
              'username': 'pembuat_konten',
              'name': 'Pembuat Konten',
              'avatar': '',
            },
          },
          {
            'id': 102,
            'user_id': 3,
            'post_id': 10,
            'parent_id': 100,
            'reply_to_user_id': 1,
            'reply_to_username': 'pembuat_konten',
            'text': 'Balasan tersembunyi pertama',
            'create_date': '2026-12-09 17:06:00',
            'like_count': 0,
            'liked_by_me': false,
            'is_creator': false,
            'author': {
              'id': 3,
              'username': 'teman_lain',
              'name': 'Teman Lain',
              'avatar': '',
            },
          },
          {
            'id': 103,
            'user_id': 4,
            'post_id': 10,
            'parent_id': 100,
            'reply_to_user_id': 3,
            'reply_to_username': 'teman_lain',
            'text': 'Balasan tersembunyi kedua',
            'create_date': '2026-12-09 17:07:00',
            'like_count': 1,
            'liked_by_me': false,
            'is_creator': false,
            'author': {
              'id': 4,
              'username': 'teman_empat',
              'name': 'Teman Empat',
              'avatar': '',
            },
          },
        ],
      };
    }

    return {'data': []};
  }
}
