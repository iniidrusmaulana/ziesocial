import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:provider/provider.dart';
import 'package:ziesocial/card/post_card.dart';
import 'package:ziesocial/core/app_colors.dart';
import 'package:ziesocial/core/constants.dart';
import 'package:ziesocial/core/network.dart';
import 'package:ziesocial/model/post_model.dart';
import 'package:ziesocial/model/user_model.dart';
import 'package:ziesocial/view/create_post_view.dart';
import 'package:ziesocial/view/edit_profile_view.dart';
import 'package:ziesocial/view/login_view.dart';
import 'package:ziesocial/view/profile_view.dart';
import 'package:ziesocial/viewmodel/login_viewmodel.dart';
import 'package:ziesocial/viewmodel/post_viewmodel.dart';
import 'package:ziesocial/widget/user_avatar.dart';

class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  int _selectedNavIndex = 0; // 0: Home, 1: Explore, 2: Alerts
  String _selectedFilter = 'For You';

  // Explore state
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  // Notifications state
  List<Map<String, dynamic>> _notifications = [];
  bool _isLoadingNotifications = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchFeed();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _fetchFeed() {
    final user = context.read<LoginViewModel>().user;
    final currentUserId = user != null ? int.tryParse(user.id) : null;
    context.read<PostViewModel>().fetchPosts(currentUserId: currentUserId);
    if (currentUserId != null && currentUserId > 0) {
      _fetchNotifications(currentUserId);
    }
  }

  Future<void> _fetchNotifications(int userId) async {
    setState(() => _isLoadingNotifications = true);
    try {
      final api = ApiClient();
      final res = await api.get('${ApiConstants.readNotifications}?user_id=$userId');
      if (res['data'] is List && mounted) {
        setState(() {
          _notifications = (res['data'] as List)
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        });
      }
    } catch (_) {
    } finally {
      if (mounted) {
        setState(() => _isLoadingNotifications = false);
      }
    }
  }

  void _logout() {
    context.read<LoginViewModel>().logout();
    setState(() {
      _selectedNavIndex = 0;
      _selectedFilter = 'For You';
      _notifications = [];
    });
    _fetchFeed();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: StitchColors.surfaceContainerHigh,
        content: Text(
          'Berhasil logout.',
          style: TextStyle(color: StitchColors.onSurface),
        ),
      ),
    );
  }

  void _goToProfile({int? targetUserId}) {
    final user = context.read<LoginViewModel>().user;
    final idToOpen = targetUserId ?? (user != null ? int.tryParse(user.id) : null);

    if (idToOpen == null || idToOpen <= 0) {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const LoginView()),
      ).then((_) {
        if (mounted) _fetchFeed();
      });
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => ProfileView(userId: idToOpen)),
    ).then((_) {
      if (mounted) _fetchFeed();
    });
  }

  Future<void> _goToCreatePost() async {
    final user = context.read<LoginViewModel>().user;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: StitchColors.surfaceContainerHigh,
          content: const Text(
            'Silakan login terlebih dahulu untuk membuat postingan.',
            style: TextStyle(color: StitchColors.onSurface),
          ),
          action: SnackBarAction(
            label: 'Login',
            textColor: StitchColors.secondaryContainer,
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const LoginView()),
              );
            },
          ),
        ),
      );
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const LoginView()),
      ).then((_) {
        if (mounted) _fetchFeed();
      });
      return;
    }

    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CreatePostView()),
    );

    if (!mounted) return;
    _fetchFeed();
  }

  void _showAccountMenu(UserModel user) {
    showModalBottomSheet(
      context: context,
      backgroundColor: StitchColors.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: 12),
                  decoration: BoxDecoration(
                    color: StitchColors.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                ListTile(
                  leading: UserAvatar(
                    radius: 20,
                    imageUrl: user.fullAvatarUrl,
                    displayName: user.name,
                  ),
                  title: Text(
                    user.name,
                    style: const TextStyle(
                      color: StitchColors.onSurface,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  subtitle: Text(
                    '@${user.username} • ${user.email}',
                    style: const TextStyle(
                      color: StitchColors.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                ),
                const Divider(color: StitchColors.outlineVariant),
                ListTile(
                  leading: const Icon(
                    Icons.person_outline,
                    color: StitchColors.secondaryContainer,
                  ),
                  title: const Text(
                    'Lihat Profil Saya',
                    style: TextStyle(color: StitchColors.onSurface),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _goToProfile();
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.edit_outlined,
                    color: StitchColors.primary,
                  ),
                  title: const Text(
                    'Edit Profil & Foto',
                    style: TextStyle(color: StitchColors.onSurface),
                  ),
                  onTap: () async {
                    Navigator.pop(ctx);
                    final updated = await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => EditProfileView(user: user),
                      ),
                    );
                    if (updated != null && mounted) {
                      _fetchFeed();
                    }
                  },
                ),
                ListTile(
                  leading: const Icon(
                    Icons.logout,
                    color: StitchColors.error,
                  ),
                  title: const Text(
                    'Logout',
                    style: TextStyle(
                      color: StitchColors.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(ctx);
                    _logout();
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  List<String> _buildFilterCategories(List<PostModel> posts) {
    final base = <String>['For You', 'Following', 'Saved'];
    final extractedTags = <String>{};
    final regex = RegExp(r'#[a-zA-Z0-9_]+');
    for (final p in posts) {
      for (final m in regex.allMatches(p.caption)) {
        final tag = m.group(0)!;
        if (extractedTags.length < 5) {
          extractedTags.add(tag);
        }
      }
    }
    return [...base, ...extractedTags];
  }

  List<PostModel> _getFilteredPosts(
    PostViewModel vm,
    int? currentUserId,
  ) {
    final all = vm.posts;
    if (_selectedFilter == 'For You') {
      return all;
    }
    if (_selectedFilter == 'Following') {
      return all
          .where((p) =>
              (p.author?.isFollowed ?? false) ||
              (currentUserId != null && p.author?.id == currentUserId))
          .toList();
    }
    if (_selectedFilter == 'Saved') {
      return all.where((p) => vm.isBookmarked(p.id)).toList();
    }
    if (_selectedFilter.startsWith('#')) {
      final tagLower = _selectedFilter.toLowerCase();
      return all
          .where((p) => p.caption.toLowerCase().contains(tagLower))
          .toList();
    }
    return all;
  }

  @override
  Widget build(BuildContext context) {
    final postViewModel = context.watch<PostViewModel>();
    final user = context.watch<LoginViewModel>().user;
    final currentUserId = user != null ? int.tryParse(user.id) : null;
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 960;

    return Scaffold(
      backgroundColor: StitchColors.background,
      body: Stack(
        children: [
          // 1. Ambient Atmospheric Back-Glows (Stitch Design)
          Positioned(
            top: -50,
            left: screenWidth * 0.25,
            child: IgnorePointer(
              child: Container(
                width: 340,
                height: 220,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: StitchColors.secondaryContainer.withValues(alpha: 0.09),
                  boxShadow: [
                    BoxShadow(
                      color: StitchColors.secondaryContainer
                          .withValues(alpha: 0.12),
                      blurRadius: 110,
                      spreadRadius: 40,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            top: 480,
            right: -60,
            child: IgnorePointer(
              child: Container(
                width: 290,
                height: 290,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: StitchColors.primary.withValues(alpha: 0.08),
                  boxShadow: [
                    BoxShadow(
                      color: StitchColors.primary.withValues(alpha: 0.12),
                      blurRadius: 120,
                      spreadRadius: 40,
                    ),
                  ],
                ),
              ),
            ),
          ),

          // 2. Main Content Area (Responsive for Mobile & Desktop)
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.only(top: 64),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: isDesktop ? 1080 : 660,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Primary Column (Home Feed / Explore / Alerts)
                      Expanded(
                        flex: 7,
                        child: _buildSelectedTabContent(
                          postViewModel,
                          user,
                          currentUserId,
                        ),
                      ),

                      // Desktop Right Sidebar (Responsive enhancement on wide screens)
                      if (isDesktop) ...[
                        const Gap(28),
                        SizedBox(
                          width: 320,
                          child: _buildDesktopSidebar(
                            postViewModel,
                            user,
                            currentUserId,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),

          // 3. Fixed Top Glass Header (Stitch Design)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: ClipRect(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                child: Container(
                  decoration: BoxDecoration(
                    color: StitchColors.surface.withValues(alpha: 0.78),
                    border: Border(
                      bottom: BorderSide(
                        color:
                            StitchColors.outlineVariant.withValues(alpha: 0.25),
                      ),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.25),
                        blurRadius: 8,
                        offset: const Offset(0, 1),
                      ),
                    ],
                  ),
                  child: SafeArea(
                    bottom: false,
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: isDesktop ? 1080 : 660,
                        ),
                        child: SizedBox(
                          height: 64,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                // Brand Logo & Section Title
                                GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      _selectedNavIndex = 0;
                                    });
                                    _fetchFeed();
                                  },
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(
                                        width: 34,
                                        height: 34,
                                        decoration: BoxDecoration(
                                          borderRadius:
                                              BorderRadius.circular(10),
                                          gradient: StitchColors.fabGradient,
                                          boxShadow: [
                                            BoxShadow(
                                              color: StitchColors
                                                  .secondaryContainer
                                                  .withValues(alpha: 0.4),
                                              blurRadius: 12,
                                            ),
                                          ],
                                        ),
                                        alignment: Alignment.center,
                                        child: const Text(
                                          'Z',
                                          style: TextStyle(
                                            fontSize: 19,
                                            fontWeight: FontWeight.w900,
                                            color: Colors.white,
                                          ),
                                        ),
                                      ),
                                      const Gap(10),
                                      const Text(
                                        'ZieSocial',
                                        style: TextStyle(
                                          fontSize: 18,
                                          fontWeight: FontWeight.w700,
                                          color: StitchColors.onSurface,
                                          letterSpacing: -0.3,
                                        ),
                                      ),
                                      if (screenWidth > 380) ...[
                                        const Gap(8),
                                        Text(
                                          _selectedNavIndex == 0
                                              ? 'HOME FEED'
                                              : (_selectedNavIndex == 1
                                                  ? 'EXPLORE'
                                                  : 'ALERTS'),
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            letterSpacing: 0.8,
                                            color: StitchColors.onSurfaceVariant
                                                .withValues(alpha: 0.65),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),

                                // Header Action Icons
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    // Explore / Search Button
                                    _buildHeaderIconButton(
                                      icon: Icons.person_search_outlined,
                                      tooltip: 'Cari Pengguna & Explore',
                                      dotColor: StitchColors.secondaryContainer,
                                      onTap: () {
                                        setState(() {
                                          _selectedNavIndex = 1;
                                        });
                                      },
                                    ),
                                    const Gap(6),

                                    // Notifications Button
                                    _buildHeaderIconButton(
                                      icon: Icons.notifications_none_rounded,
                                      tooltip: 'Notifikasi',
                                      dotColor: _notifications.isNotEmpty
                                          ? StitchColors.primary
                                          : null,
                                      onTap: () {
                                        setState(() {
                                          _selectedNavIndex = 2;
                                        });
                                        if (currentUserId != null &&
                                            currentUserId > 0) {
                                          _fetchNotifications(currentUserId);
                                        }
                                      },
                                    ),
                                    const Gap(10),

                                    // Profile Avatar / Login Button
                                    if (user != null)
                                      GestureDetector(
                                        onTap: _goToProfile,
                                        onLongPress: () =>
                                            _showAccountMenu(user),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.all(2),
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                border: Border.all(
                                                  color: StitchColors.primary
                                                      .withValues(alpha: 0.45),
                                                  width: 2,
                                                ),
                                              ),
                                              child: UserAvatar(
                                                radius: 15,
                                                imageUrl: user.fullAvatarUrl,
                                                displayName: user.name,
                                                fontSize: 12,
                                              ),
                                            ),
                                            const Gap(4),
                                            IconButton(
                                              icon: const Icon(
                                                Icons.tune_rounded,
                                                size: 19,
                                                color: StitchColors
                                                    .onSurfaceVariant,
                                              ),
                                              tooltip:
                                                  'Pengaturan Akun & Logout',
                                              visualDensity:
                                                  VisualDensity.compact,
                                              onPressed: () =>
                                                  _showAccountMenu(user),
                                            ),
                                          ],
                                        ),
                                      )
                                    else
                                      ElevatedButton.icon(
                                        onPressed: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => const LoginView(),
                                            ),
                                          ).then((_) {
                                            if (mounted) _fetchFeed();
                                          });
                                        },
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor:
                                              StitchColors.secondaryContainer,
                                          foregroundColor: StitchColors
                                              .onSecondaryContainer,
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                            vertical: 8,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius:
                                                BorderRadius.circular(999),
                                          ),
                                        ),
                                        icon: const Icon(Icons.login, size: 16),
                                        label: const Text(
                                          'Login',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // 4. Floating Bottom Glass Navigation Bar (Stitch Design)
          Positioned(
            bottom: 16,
            left: 20,
            right: 20,
            child: SafeArea(
              top: false,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 448),
                  child: _buildFloatingBottomNav(user),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderIconButton({
    required IconData icon,
    required String tooltip,
    Color? dotColor,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: StitchColors.surfaceContainerHigh.withValues(alpha: 0.45),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 42,
            height: 42,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Icon(
                  icon,
                  size: 21,
                  color: StitchColors.onSurface,
                ),
                if (dotColor != null)
                  Positioned(
                    top: 10,
                    right: 10,
                    child: Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: dotColor,
                        boxShadow: [
                          BoxShadow(
                            color: dotColor.withValues(alpha: 0.8),
                            blurRadius: 8,
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSelectedTabContent(
    PostViewModel postViewModel,
    UserModel? user,
    int? currentUserId,
  ) {
    if (_selectedNavIndex == 1) {
      return _buildExploreTab(postViewModel, currentUserId);
    }
    if (_selectedNavIndex == 2) {
      return _buildNotificationsTab(user, currentUserId);
    }
    return RefreshIndicator(
      color: StitchColors.secondaryContainer,
      backgroundColor: StitchColors.surfaceContainerHigh,
      onRefresh: () => postViewModel.refresh(currentUserId: currentUserId),
      child: _buildHomeFeedBody(postViewModel, user, currentUserId),
    );
  }

  Widget _buildHomeFeedBody(
    PostViewModel viewModel,
    UserModel? currentUser,
    int? currentUserId,
  ) {
    if (viewModel.isLoading && viewModel.posts.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(
          color: StitchColors.secondaryContainer,
        ),
      );
    }

    if (viewModel.errorMessage != null && viewModel.posts.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.error_outline,
                size: 64,
                color: StitchColors.error,
              ),
              const Gap(16),
              const Text(
                'Gagal Memuat Postingan',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: StitchColors.onSurface,
                ),
              ),
              const Gap(8),
              Text(
                viewModel.errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: StitchColors.onSurfaceVariant),
              ),
              const Gap(24),
              ElevatedButton.icon(
                onPressed: () =>
                    viewModel.fetchPosts(currentUserId: currentUserId),
                style: ElevatedButton.styleFrom(
                  backgroundColor: StitchColors.secondaryContainer,
                  foregroundColor: StitchColors.onSecondaryContainer,
                ),
                icon: const Icon(Icons.refresh),
                label: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    final categories = _buildFilterCategories(viewModel.posts);
    final filteredPosts = _getFilteredPosts(viewModel, currentUserId);
    final storyUsers = _getStoryUsers(viewModel, currentUser);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(top: 8, bottom: 112),
      children: [
        // 1. Category Quick Filter Chips (Stitch Design)
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: categories.length,
            separatorBuilder: (_, _) => const Gap(8),
            itemBuilder: (context, index) {
              final category = categories[index];
              final isSelected = _selectedFilter == category;
              return Center(
                child: Material(
                  color: isSelected
                      ? StitchColors.secondaryContainer
                      : StitchColors.surfaceContainerHigh
                          .withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () {
                      setState(() {
                        _selectedFilter = category;
                      });
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(999),
                        boxShadow: isSelected
                            ? [
                                BoxShadow(
                                  color: StitchColors.secondaryContainer
                                      .withValues(alpha: 0.35),
                                  blurRadius: 12,
                                ),
                              ]
                            : null,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (isSelected) ...[
                            Container(
                              width: 6,
                              height: 6,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: StitchColors.onSecondaryContainer,
                              ),
                            ),
                            const Gap(6),
                          ],
                          Text(
                            category,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: isSelected
                                  ? FontWeight.w700
                                  : FontWeight.w500,
                              color: isSelected
                                  ? StitchColors.onSecondaryContainer
                                  : StitchColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),

        const Gap(12),

        // 2. Stories / Creators Carousel (Real Users from Database)
        SizedBox(
          height: 98,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: 1 + storyUsers.length,
            separatorBuilder: (_, _) => const Gap(16),
            itemBuilder: (context, index) {
              if (index == 0) {
                return _buildYourStoryItem(currentUser);
              }
              final storyUser = storyUsers[index - 1];
              return _buildUserStoryItem(storyUser);
            },
          ),
        ),

        const Gap(16),

        // 3. Feed Posts Stream
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: filteredPosts.isEmpty
              ? Container(
                  padding: const EdgeInsets.all(32),
                  decoration: BoxDecoration(
                    color:
                        StitchColors.surfaceContainerLow.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color:
                          StitchColors.outlineVariant.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Column(
                    children: [
                      const Icon(
                        Icons.photo_library_outlined,
                        size: 56,
                        color: StitchColors.secondaryContainer,
                      ),
                      const Gap(12),
                      Text(
                        _selectedFilter == 'For You'
                            ? 'Belum Ada Postingan'
                            : 'Tidak ada postingan pada filter "$_selectedFilter"',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: StitchColors.onSurface,
                        ),
                      ),
                      const Gap(8),
                      const Text(
                        'Jadilah yang pertama membagikan momen terbaikmu di ZieSocial!',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          color: StitchColors.onSurfaceVariant,
                        ),
                      ),
                      const Gap(18),
                      ElevatedButton.icon(
                        onPressed: _selectedFilter == 'For You'
                            ? _goToCreatePost
                            : () => setState(() => _selectedFilter = 'For You'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: StitchColors.secondaryContainer,
                          foregroundColor: StitchColors.onSecondaryContainer,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        icon: Icon(_selectedFilter == 'For You'
                            ? Icons.add
                            : Icons.clear_all),
                        label: Text(
                          _selectedFilter == 'For You'
                              ? 'Buat Postingan Baru'
                              : 'Tampilkan Semua Postingan',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                )
              : Column(
                  children: [
                    for (final post in filteredPosts)
                      PostCard(
                        post: post,
                        onPostUpdated: _fetchFeed,
                      ),

                    // 4. Micro-Delight End of Stream Card (Stitch Design)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: StitchColors.surfaceContainerLow
                            .withValues(alpha: 0.55),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: StitchColors.outlineVariant
                              .withValues(alpha: 0.2),
                        ),
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: StitchColors.secondaryContainer
                                  .withValues(alpha: 0.12),
                              boxShadow: [
                                BoxShadow(
                                  color: StitchColors.secondaryContainer
                                      .withValues(alpha: 0.2),
                                  blurRadius: 20,
                                ),
                              ],
                            ),
                            child: const Icon(
                              Icons.task_alt_rounded,
                              color: StitchColors.secondaryContainer,
                              size: 26,
                            ),
                          ),
                          const Gap(10),
                          const Text(
                            "You're All Caught Up",
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                              color: StitchColors.onSurface,
                            ),
                          ),
                          const Gap(4),
                          const Text(
                            'Semua postingan terbaru telah ditampilkan. Muat ulang kapan saja untuk melihat pembaruan.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              color: StitchColors.onSurfaceVariant,
                            ),
                          ),
                          const Gap(14),
                          Material(
                            color: StitchColors.surfaceContainerHigh,
                            borderRadius: BorderRadius.circular(999),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(999),
                              onTap: () => viewModel.refresh(
                                currentUserId: currentUserId,
                              ),
                              child: const Padding(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 9,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.refresh_rounded,
                                      size: 16,
                                      color: StitchColors.secondary,
                                    ),
                                    Gap(6),
                                    Text(
                                      'Check New Stories',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: StitchColors.onSurface,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  List<UserModel> _getStoryUsers(PostViewModel vm, UserModel? currentUser) {
    if (vm.users.isNotEmpty) {
      return vm.users
          .where((u) => currentUser == null || u.id != currentUser.id)
          .toList();
    }
    final seenIds = <int>{};
    final result = <UserModel>[];
    for (final p in vm.posts) {
      final a = p.author;
      if (a != null && a.id > 0 && !seenIds.contains(a.id)) {
        if (currentUser != null && a.id.toString() == currentUser.id) continue;
        seenIds.add(a.id);
        result.add(
          UserModel(
            id: a.id.toString(),
            username: a.username,
            email: '',
            name: a.name,
            avatar: a.avatar ?? '',
            bio: '',
          ),
        );
      }
    }
    return result;
  }

  Widget _buildYourStoryItem(UserModel? currentUser) {
    final avatarUrl = currentUser?.fullAvatarUrl ?? '';
    return GestureDetector(
      onTap: _goToCreatePost,
      child: SizedBox(
        width: 72,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Stack(
              children: [
                Container(
                  width: 68,
                  height: 68,
                  padding: const EdgeInsets.all(2.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: StitchColors.surfaceContainerHighest
                        .withValues(alpha: 0.8),
                  ),
                  child: UserAvatar(
                    radius: 31,
                    backgroundColor: StitchColors.surfaceContainerLow,
                    imageUrl: avatarUrl,
                    displayName: currentUser?.name,
                    fallbackText: '+',
                    fontSize: 20,
                  ),
                ),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: StitchColors.fabGradient,
                      boxShadow: [
                        BoxShadow(
                          color: StitchColors.secondaryContainer
                              .withValues(alpha: 0.6),
                          blurRadius: 8,
                        ),
                      ],
                    ),
                    child: const Icon(
                      Icons.add,
                      size: 15,
                      color: StitchColors.onPrimaryContainer,
                    ),
                  ),
                ),
              ],
            ),
            const Gap(6),
            const Text(
              'Your Story',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: StitchColors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildUserStoryItem(UserModel storyUser) {
    final avatarUrl = storyUser.fullAvatarUrl;
    final userId = int.tryParse(storyUser.id) ?? 0;

    return GestureDetector(
      onTap: () => _goToProfile(targetUserId: userId),
      child: SizedBox(
        width: 72,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 68,
              height: 68,
              padding: const EdgeInsets.all(2.5),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: StitchColors.storyRingGradient,
                boxShadow: [
                  BoxShadow(
                    color: StitchColors.secondaryContainer
                        .withValues(alpha: 0.35),
                    blurRadius: 12,
                  ),
                ],
              ),
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: StitchColors.surface,
                ),
                child: UserAvatar(
                  radius: 29,
                  imageUrl: avatarUrl,
                  displayName: storyUser.name,
                  fontSize: 18,
                ),
              ),
            ),
            const Gap(6),
            Text(
              storyUser.username.isNotEmpty
                  ? storyUser.username
                  : storyUser.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: StitchColors.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // Explore & User Search Tab (Real API Data)
  Widget _buildExploreTab(PostViewModel vm, int? currentUserId) {
    final queryLower = _searchQuery.trim().toLowerCase();
    final filteredUsers = vm.users.where((u) {
      if (queryLower.isEmpty) return true;
      return u.username.toLowerCase().contains(queryLower) ||
          u.name.toLowerCase().contains(queryLower) ||
          u.bio.toLowerCase().contains(queryLower);
    }).toList();

    final filteredPosts = vm.posts.where((p) {
      if (queryLower.isEmpty) return true;
      return p.caption.toLowerCase().contains(queryLower) ||
          (p.author?.username.toLowerCase().contains(queryLower) ?? false) ||
          (p.author?.name.toLowerCase().contains(queryLower) ?? false);
    }).toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 112),
      children: [
        // Search Input Bar
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          decoration: BoxDecoration(
            color: StitchColors.surfaceContainerHigh.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: StitchColors.outlineVariant.withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.search,
                color: StitchColors.secondaryContainer,
                size: 20,
              ),
              const Gap(10),
              Expanded(
                child: TextField(
                  controller: _searchController,
                  style: const TextStyle(
                    color: StitchColors.onSurface,
                    fontSize: 14,
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Cari pengguna (@username, nama) atau caption...',
                    hintStyle: TextStyle(
                      color: StitchColors.onSurfaceVariant,
                      fontSize: 13,
                    ),
                    border: InputBorder.none,
                  ),
                  onChanged: (val) {
                    setState(() => _searchQuery = val);
                    vm.fetchUsers(currentUserId: currentUserId, query: val);
                  },
                ),
              ),
              if (_searchQuery.isNotEmpty)
                IconButton(
                  icon: const Icon(
                    Icons.clear,
                    size: 18,
                    color: StitchColors.onSurfaceVariant,
                  ),
                  onPressed: () {
                    _searchController.clear();
                    setState(() => _searchQuery = '');
                    vm.fetchUsers(currentUserId: currentUserId);
                  },
                ),
            ],
          ),
        ),
        const Gap(20),

        // Users Section
        const Text(
          'Pengguna ZieSocial',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: StitchColors.onSurface,
          ),
        ),
        const Gap(10),
        if (filteredUsers.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'Tidak ada pengguna yang cocok.',
              style: TextStyle(color: StitchColors.onSurfaceVariant),
            ),
          )
        else
          ...filteredUsers.map((u) {
            final uid = int.tryParse(u.id) ?? 0;
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: StitchColors.surfaceContainer.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: StitchColors.outlineVariant.withValues(alpha: 0.25),
                ),
              ),
              child: ListTile(
                onTap: () => _goToProfile(targetUserId: uid),
                leading: UserAvatar(
                  radius: 20,
                  imageUrl: u.fullAvatarUrl,
                  displayName: u.name,
                ),
                title: Text(
                  u.name,
                  style: const TextStyle(
                    color: StitchColors.onSurface,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                subtitle: Text(
                  '@${u.username}${u.bio.isNotEmpty ? ' • ${u.bio}' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: StitchColors.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
                trailing: const Icon(
                  Icons.chevron_right,
                  color: StitchColors.secondaryContainer,
                ),
              ),
            );
          }),

        const Gap(20),
        const Text(
          'Explore Postingan',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: StitchColors.onSurface,
          ),
        ),
        const Gap(12),
        for (final post in filteredPosts)
          PostCard(
            post: post,
            onPostUpdated: _fetchFeed,
          ),
      ],
    );
  }

  // Notifications Tab (Real Activity from MySQL)
  Widget _buildNotificationsTab(UserModel? user, int? currentUserId) {
    if (user == null || currentUserId == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.notifications_outlined,
                size: 56,
                color: StitchColors.secondaryContainer,
              ),
              const Gap(12),
              const Text(
                'Login untuk melihat Notifikasi',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: StitchColors.onSurface,
                ),
              ),
              const Gap(8),
              const Text(
                'Lihat siapa yang menyukai, mengomentari postingan, dan mengikuti akun Anda.',
                textAlign: TextAlign.center,
                style: TextStyle(color: StitchColors.onSurfaceVariant),
              ),
              const Gap(18),
              ElevatedButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginView()),
                  ).then((_) {
                    if (mounted) _fetchFeed();
                  });
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: StitchColors.secondaryContainer,
                  foregroundColor: StitchColors.onSecondaryContainer,
                ),
                child: const Text('Login Sekarang'),
              ),
            ],
          ),
        ),
      );
    }

    if (_isLoadingNotifications && _notifications.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(
          color: StitchColors.secondaryContainer,
        ),
      );
    }

    return RefreshIndicator(
      color: StitchColors.secondaryContainer,
      backgroundColor: StitchColors.surfaceContainerHigh,
      onRefresh: () => _fetchNotifications(currentUserId),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 112),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Notifikasi Aktivitas',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: StitchColors.onSurface,
                ),
              ),
              IconButton(
                onPressed: () => _fetchNotifications(currentUserId),
                icon: const Icon(
                  Icons.refresh,
                  color: StitchColors.secondaryContainer,
                ),
              ),
            ],
          ),
          const Gap(8),
          if (_notifications.isEmpty)
            Container(
              padding: const EdgeInsets.all(32),
              decoration: BoxDecoration(
                color: StitchColors.surfaceContainer.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Column(
                children: [
                  Icon(
                    Icons.notifications_none_rounded,
                    size: 48,
                    color: StitchColors.onSurfaceVariant,
                  ),
                  Gap(12),
                  Text(
                    'Belum ada aktivitas baru',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: StitchColors.onSurface,
                    ),
                  ),
                  Gap(4),
                  Text(
                    'Saat pengguna lain menyukai postingan, berkomentar, atau mengikuti Anda, notifikasi akan muncul di sini.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: StitchColors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            )
          else
            ..._notifications.map((item) {
              final type = item['type']?.toString() ?? '';
              final actor = item['actor'] is Map
                  ? Map<String, dynamic>.from(item['actor'])
                  : <String, dynamic>{};
              final actorId = int.tryParse(actor['id']?.toString() ?? '') ?? 0;
              final actorUsername = actor['username']?.toString() ?? 'user';
              final actorAvatar =
                  ApiConstants.getImageUrl(actor['avatar']?.toString());
              final detail = item['detail_text']?.toString() ?? '';
              final date = item['create_date']?.toString() ?? '';

              IconData badgeIcon = Icons.favorite;
              Color badgeColor = StitchColors.pinkAccent;
              String actionLabel = 'menyukai postingan Anda';
              if (type == 'comment') {
                badgeIcon = Icons.mode_comment;
                badgeColor = StitchColors.primary;
                actionLabel = 'mengomentari: "$detail"';
              } else if (type == 'follow') {
                badgeIcon = Icons.person_add;
                badgeColor = StitchColors.secondaryContainer;
                actionLabel = 'mulai mengikuti Anda';
              }

              return Container(
                margin: const EdgeInsets.only(bottom: 10),
                decoration: BoxDecoration(
                  color: StitchColors.surfaceContainer.withValues(alpha: 0.82),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: StitchColors.outlineVariant.withValues(alpha: 0.25),
                  ),
                ),
                child: ListTile(
                  onTap: () {
                    if (actorId > 0) {
                      _goToProfile(targetUserId: actorId);
                    }
                  },
                  leading: Stack(
                    children: [
                      UserAvatar(
                        radius: 20,
                        imageUrl: actorAvatar,
                        displayName: actorUsername,
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: badgeColor,
                          ),
                          child: Icon(
                            badgeIcon,
                            size: 10,
                            color: Colors.black,
                          ),
                        ),
                      ),
                    ],
                  ),
                  title: RichText(
                    text: TextSpan(
                      style: const TextStyle(
                        fontSize: 13,
                        color: StitchColors.onSurface,
                      ),
                      children: [
                        TextSpan(
                          text: '@$actorUsername ',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: StitchColors.primary,
                          ),
                        ),
                        TextSpan(text: actionLabel),
                      ],
                    ),
                  ),
                  subtitle: Text(
                    date,
                    style: const TextStyle(
                      fontSize: 11,
                      color: StitchColors.onSurfaceVariant,
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }

  // Desktop Sidebar for Responsive Wide Screens
  Widget _buildDesktopSidebar(
    PostViewModel vm,
    UserModel? currentUser,
    int? currentUserId,
  ) {
    final creators = _getStoryUsers(vm, currentUser).take(6).toList();
    return Padding(
      padding: const EdgeInsets.only(top: 12, right: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Current User Profile Card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: StitchColors.surfaceContainer.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: StitchColors.outlineVariant.withValues(alpha: 0.25),
              ),
            ),
            child: currentUser != null
                ? Row(
                    children: [
                      GestureDetector(
                        onTap: _goToProfile,
                        child: UserAvatar(
                          radius: 24,
                          imageUrl: currentUser.fullAvatarUrl,
                          displayName: currentUser.name,
                        ),
                      ),
                      const Gap(12),
                      Expanded(
                        child: GestureDetector(
                          onTap: _goToProfile,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                currentUser.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: StitchColors.onSurface,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14.5,
                                ),
                              ),
                              Text(
                                '@${currentUser.username}',
                                style: const TextStyle(
                                  color: StitchColors.secondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: _goToProfile,
                        child: const Text(
                          'Profil',
                          style: TextStyle(
                            color: StitchColors.secondaryContainer,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Selamat Datang di ZieSocial',
                        style: TextStyle(
                          color: StitchColors.onSurface,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                      const Gap(6),
                      const Text(
                        'Login untuk mengunggah foto, menyukai postingan, dan berinteraksi.',
                        style: TextStyle(
                          color: StitchColors.onSurfaceVariant,
                          fontSize: 12,
                        ),
                      ),
                      const Gap(12),
                      ElevatedButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const LoginView(),
                            ),
                          ).then((_) {
                            if (mounted) _fetchFeed();
                          });
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: StitchColors.secondaryContainer,
                          foregroundColor: StitchColors.onSecondaryContainer,
                        ),
                        child: const Text('Login / Register'),
                      ),
                    ],
                  ),
          ),
          const Gap(18),

          // Suggested Creators from MySQL
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: StitchColors.surfaceContainer.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(24),
              border: Border.all(
                color: StitchColors.outlineVariant.withValues(alpha: 0.25),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Kreator ZieSocial',
                      style: TextStyle(
                        color: StitchColors.onSurface,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() => _selectedNavIndex = 1),
                      child: const Text(
                        'Lihat Semua',
                        style: TextStyle(
                          color: StitchColors.secondaryContainer,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const Gap(8),
                if (creators.isEmpty)
                  const Text(
                    'Belum ada kreator lain.',
                    style: TextStyle(
                      color: StitchColors.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  )
                else
                  ...creators.map((c) {
                    final uid = int.tryParse(c.id) ?? 0;
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () => _goToProfile(targetUserId: uid),
                        child: Row(
                          children: [
                            UserAvatar(
                              radius: 17,
                              imageUrl: c.fullAvatarUrl,
                              displayName: c.name,
                              fontSize: 12,
                            ),
                            const Gap(10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    c.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: StitchColors.onSurface,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13,
                                    ),
                                  ),
                                  Text(
                                    '@${c.username}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: StitchColors.onSurfaceVariant,
                                      fontSize: 11,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Icon(
                              Icons.arrow_forward_ios,
                              size: 12,
                              color: StitchColors.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Stitch Floating Glass Bottom Navigation Bar
  Widget _buildFloatingBottomNav(UserModel? user) {
    final avatarUrl = user?.fullAvatarUrl ?? '';

    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: Container(
          height: 68,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: StitchColors.surfaceContainerLow.withValues(alpha: 0.85),
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: StitchColors.outlineVariant.withValues(alpha: 0.35),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.65),
                blurRadius: 40,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavItem(
                icon: Icons.dynamic_feed_rounded,
                label: 'Home',
                isActive: _selectedNavIndex == 0,
                onTap: () => setState(() => _selectedNavIndex = 0),
              ),
              _buildNavItem(
                icon: Icons.explore_outlined,
                label: 'Explore',
                isActive: _selectedNavIndex == 1,
                onTap: () => setState(() => _selectedNavIndex = 1),
              ),

              // Center Gradient Create Post Button
              GestureDetector(
                onTap: _goToCreatePost,
                child: Container(
                  width: 52,
                  height: 52,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: StitchColors.fabGradient,
                    boxShadow: [
                      BoxShadow(
                        color: StitchColors.secondaryContainer
                            .withValues(alpha: 0.45),
                        blurRadius: 20,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.add,
                    size: 28,
                    color: Colors.white,
                  ),
                ),
              ),

              _buildNavItem(
                icon: Icons.notifications_none_rounded,
                label: 'Alerts',
                isActive: _selectedNavIndex == 2,
                hasDot: _notifications.isNotEmpty,
                onTap: () {
                  setState(() => _selectedNavIndex = 2);
                  final uid = user != null ? int.tryParse(user.id) : null;
                  if (uid != null && uid > 0) {
                    _fetchNotifications(uid);
                  }
                },
              ),

              // Profile Item
              InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: _goToProfile,
                child: SizedBox(
                  width: 52,
                  height: 50,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      UserAvatar(
                        radius: 11,
                        imageUrl: avatarUrl,
                        displayName: user?.name,
                        fontSize: 10,
                        fallbackIcon: Icons.person_outline,
                        fallbackIconSize: 15,
                        fallbackIconColor: StitchColors.onSurfaceVariant,
                      ),
                      const Gap(3),
                      const Text(
                        'Profile',
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: StitchColors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem({
    required IconData icon,
    required String label,
    required bool isActive,
    bool hasDot = false,
    required VoidCallback onTap,
  }) {
    return InkWell(
      borderRadius: BorderRadius.circular(999),
      onTap: onTap,
      child: Container(
        width: 52,
        height: 50,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isActive
              ? Colors.white.withValues(alpha: 0.06)
              : Colors.transparent,
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color:
                        StitchColors.secondaryContainer.withValues(alpha: 0.25),
                    blurRadius: 16,
                  ),
                ]
              : null,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  icon,
                  size: 22,
                  color: isActive
                      ? StitchColors.secondary
                      : StitchColors.onSurfaceVariant,
                ),
                const Gap(2),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w600,
                    color: isActive
                        ? StitchColors.secondary
                        : StitchColors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            if (hasDot)
              Positioned(
                top: 8,
                right: 12,
                child: Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: StitchColors.secondaryContainer,
                    boxShadow: [
                      BoxShadow(
                        color: StitchColors.secondaryContainer
                            .withValues(alpha: 0.8),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
