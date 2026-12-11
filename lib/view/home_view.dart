import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:gap/gap.dart';
import 'package:provider/provider.dart';
import 'package:ziesocial/card/post_card.dart';
import 'package:ziesocial/core/app_colors.dart';
import 'package:ziesocial/core/constants.dart';
import 'package:ziesocial/core/network.dart';
import 'package:ziesocial/core/shell_navigation.dart';
import 'package:ziesocial/model/post_model.dart';
import 'package:ziesocial/model/story_model.dart';
import 'package:ziesocial/model/user_model.dart';
import 'package:ziesocial/view/create_post_view.dart';
import 'package:ziesocial/view/create_story_view.dart';
import 'package:ziesocial/view/edit_profile_view.dart';
import 'package:ziesocial/view/login_view.dart';
import 'package:ziesocial/view/messages_view.dart';
import 'package:ziesocial/view/profile_view.dart';
import 'package:ziesocial/view/story_viewer_view.dart';
import 'package:ziesocial/viewmodel/dm_viewmodel.dart';
import 'package:ziesocial/viewmodel/login_viewmodel.dart';
import 'package:ziesocial/viewmodel/memory_viewmodel.dart';
import 'package:ziesocial/viewmodel/post_viewmodel.dart';
import 'package:ziesocial/viewmodel/story_viewmodel.dart';
import 'package:ziesocial/widget/memory_card.dart';
import 'package:ziesocial/widget/story_reshare_sheet.dart';
import 'package:ziesocial/widget/user_avatar.dart';

class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  static const int _tabCount = 4; // 0: Home, 1: Explore, 2: Alerts, 3: Profile

  int _selectedNavIndex = 0;
  bool _fullscreenOverride = false;

  final List<GlobalKey<NavigatorState>> _tabNavigatorKeys = List.generate(
    _tabCount,
    (_) => GlobalKey<NavigatorState>(),
  );
  final List<bool> _tabCanPop = List.filled(_tabCount, false);
  final List<bool> _tabIsFullscreen = List.filled(_tabCount, false);
  late final List<_TabNavigatorObserver> _tabObservers;

  final ValueNotifier<List<Map<String, dynamic>>> _notificationsNotifier =
      ValueNotifier<List<Map<String, dynamic>>>(const []);
  final ValueNotifier<bool> _isLoadingNotificationsNotifier =
      ValueNotifier<bool>(false);
  final ValueNotifier<int> _profileRefreshNotifier = ValueNotifier<int>(0);
  final ValueNotifier<String> _selectedFilterNotifier =
      ValueNotifier<String>('For You');

  @override
  void initState() {
    super.initState();
    _tabObservers = List.generate(
      _tabCount,
      (index) => _TabNavigatorObserver(
        tabIndex: index,
        onStackChanged: _handleTabStackChanged,
      ),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fetchFeed();
    });
  }

  @override
  void dispose() {
    _notificationsNotifier.dispose();
    _isLoadingNotificationsNotifier.dispose();
    _profileRefreshNotifier.dispose();
    _selectedFilterNotifier.dispose();
    super.dispose();
  }

  void _handleTabStackChanged(int tabIndex, bool canPop, bool isFullscreen) {
    if (_tabCanPop[tabIndex] == canPop &&
        _tabIsFullscreen[tabIndex] == isFullscreen) {
      return;
    }
    _tabCanPop[tabIndex] = canPop;
    _tabIsFullscreen[tabIndex] = isFullscreen;
    if (!mounted) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() {});
      });
    } else {
      setState(() {});
    }
  }

  void _setFullscreenOverride(bool hidden) {
    if (_fullscreenOverride == hidden || !mounted) return;
    setState(() => _fullscreenOverride = hidden);
  }

  void _fetchFeed() {
    final user = context.read<LoginViewModel>().user;
    final currentUserId = user != null ? int.tryParse(user.id) : null;
    context.read<PostViewModel>().fetchPosts(currentUserId: currentUserId);
    context
        .read<StoryViewModel>()
        .fetchActiveStories(currentUserId: currentUserId);
    if (currentUserId != null && currentUserId > 0) {
      _fetchNotifications(currentUserId);
      context
          .read<MemoryViewModel>()
          .fetchTodayMemories(userId: currentUserId);
      context.read<DmViewModel>().startUnreadPolling(currentUserId);
      _profileRefreshNotifier.value++;
    } else {
      context.read<MemoryViewModel>().clear();
      context.read<DmViewModel>().clear();
    }
  }

  Future<void> _fetchNotifications(int userId) async {
    _isLoadingNotificationsNotifier.value = true;
    try {
      final api = ApiClient();
      final res =
          await api.get('${ApiConstants.readNotifications}?user_id=$userId');
      if (res['data'] is List && mounted) {
        _notificationsNotifier.value = (res['data'] as List)
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    } catch (_) {
    } finally {
      if (mounted) {
        _isLoadingNotificationsNotifier.value = false;
      }
    }
  }

  Future<T?> _pushInCurrentTab<T>(Route<T> route) {
    final nav = _tabNavigatorKeys[_selectedNavIndex].currentState;
    if (nav == null) return Future<T?>.value(null);
    return nav.push(route);
  }

  void _selectTab(int index, {bool popToRootIfActive = true}) {
    if (index < 0 || index >= _tabCount) return;

    if (_selectedNavIndex == index) {
      if (popToRootIfActive) {
        _tabNavigatorKeys[index].currentState?.popUntil((r) => r.isFirst);
      }
    } else {
      setState(() => _selectedNavIndex = index);
    }

    if (index == 2) {
      final user = context.read<LoginViewModel>().user;
      final uid = user != null ? int.tryParse(user.id) : null;
      if (uid != null && uid > 0) {
        _fetchNotifications(uid);
      }
    } else if (index == 3) {
      final user = context.read<LoginViewModel>().user;
      if (user != null) {
        _profileRefreshNotifier.value++;
      }
    }
  }

  void _openOwnProfile() {
    _selectTab(3, popToRootIfActive: true);
    _tabNavigatorKeys[3].currentState?.popUntil((r) => r.isFirst);
  }

  void _openProfileInCurrentTab({int? targetUserId}) {
    if (targetUserId == null) {
      _openOwnProfile();
      return;
    }

    if (targetUserId <= 0) {
      _openLogin();
      return;
    }

    _pushInCurrentTab(
      MaterialPageRoute(builder: (_) => ProfileView(userId: targetUserId)),
    ).then((_) {
      if (mounted) _fetchFeed();
    });
  }

  void _openLogin() {
    Navigator.of(context, rootNavigator: true)
        .push(
      MaterialPageRoute(
        settings: const RouteSettings(name: ShellRouteNames.login),
        builder: (_) => const LoginView(),
      ),
    )
        .then((_) {
      if (mounted) _fetchFeed();
    });
  }

  Future<void> _goToCreateStory() async {
    final user = context.read<LoginViewModel>().user;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: StitchColors.surfaceContainerHigh,
          content: const Text(
            'Silakan login terlebih dahulu untuk membuat story.',
            style: TextStyle(color: StitchColors.onSurface),
          ),
          action: SnackBarAction(
            label: 'Login',
            textColor: StitchColors.secondaryContainer,
            onPressed: _openLogin,
          ),
        ),
      );
      _openLogin();
      return;
    }

    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        settings: const RouteSettings(name: ShellRouteNames.storyCreator),
        builder: (_) => const CreateStoryView(),
      ),
    );

    if (!mounted) return;
    final uid = int.tryParse(user.id);
    context.read<StoryViewModel>().fetchActiveStories(currentUserId: uid);
  }

  Future<void> _openStoryViewer(
    List<StoryGroupModel> groups,
    int initialGroupIndex,
  ) async {
    if (groups.isEmpty) return;
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        settings: const RouteSettings(name: ShellRouteNames.storyViewer),
        builder: (_) => StoryViewerView(
          groups: groups,
          initialGroupIndex: initialGroupIndex,
        ),
      ),
    );
    if (!mounted) return;
    final user = context.read<LoginViewModel>().user;
    final uid = user != null ? int.tryParse(user.id) : null;
    context.read<StoryViewModel>().fetchActiveStories(currentUserId: uid);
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
            onPressed: _openLogin,
          ),
        ),
      );
      _openLogin();
      return;
    }

    await _pushInCurrentTab(
      MaterialPageRoute(builder: (_) => const CreatePostView()),
    );

    if (!mounted) return;
    _fetchFeed();
  }

  void _logout() {
    context.read<LoginViewModel>().logout();
    context.read<MemoryViewModel>().clear();
    _selectedFilterNotifier.value = 'For You';
    _notificationsNotifier.value = const [];
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: StitchColors.surfaceContainerHigh,
        content: Text(
          'Berhasil logout.',
          style: TextStyle(color: StitchColors.onSurface),
        ),
      ),
    );
    Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
      MaterialPageRoute(
        settings: const RouteSettings(name: ShellRouteNames.login),
        builder: (_) => const LoginView(),
      ),
      (route) => false,
    );
  }

  void _showAccountMenu(BuildContext tabContext, UserModel user) {
    showModalBottomSheet(
      context: tabContext,
      useRootNavigator: false,
      backgroundColor: StitchColors.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          top: false,
          bottom: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              8,
              12,
              8,
              ShellLayoutMetrics.modalBottomPadding(ctx),
            ),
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
                    _openOwnProfile();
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
                    final updated = await _pushInCurrentTab(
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

  Widget _buildTabNavigator(int index, Widget rootPage) {
    return Navigator(
      key: _tabNavigatorKeys[index],
      observers: [_tabObservers[index]],
      onGenerateRoute: (_) => MaterialPageRoute(
        builder: (_) => rootPage,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<LoginViewModel>().user;
    final isKeyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final hideBottomNav = isKeyboardOpen ||
        _tabIsFullscreen[_selectedNavIndex] ||
        _fullscreenOverride;
    final canSystemPop = _selectedNavIndex == 0 && !_tabCanPop[0];

    return MainShellScope(
      currentTabIndex: _selectedNavIndex,
      selectTab: (idx) => _selectTab(idx),
      openOwnProfile: _openOwnProfile,
      pushInCurrentTab: _pushInCurrentTab,
      setFullscreenOverride: _setFullscreenOverride,
      child: PopScope(
        canPop: canSystemPop,
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) return;
          final currentNav = _tabNavigatorKeys[_selectedNavIndex].currentState;
          if (currentNav != null && currentNav.canPop()) {
            currentNav.pop();
            return;
          }
          if (_selectedNavIndex != 0) {
            setState(() => _selectedNavIndex = 0);
          }
        },
        child: Scaffold(
          backgroundColor: StitchColors.background,
          resizeToAvoidBottomInset: false,
          body: Stack(
            children: [
              IndexedStack(
                index: _selectedNavIndex,
                children: [
                  _buildTabNavigator(
                    0,
                    _HomeFeedTabPage(
                      selectedFilterNotifier: _selectedFilterNotifier,
                      notificationsNotifier: _notificationsNotifier,
                      onSelectTab: _selectTab,
                      onOpenOwnProfile: _openOwnProfile,
                      onOpenProfile: (uid) =>
                          _openProfileInCurrentTab(targetUserId: uid),
                      onOpenLogin: _openLogin,
                      onCreatePost: _goToCreatePost,
                      onCreateStory: _goToCreateStory,
                      onOpenStoryViewer: _openStoryViewer,
                      onRefreshFeed: _fetchFeed,
                      onShowAccountMenu: _showAccountMenu,
                    ),
                  ),
                  _buildTabNavigator(
                    1,
                    _ExploreTabPage(
                      notificationsNotifier: _notificationsNotifier,
                      onSelectTab: _selectTab,
                      onOpenOwnProfile: _openOwnProfile,
                      onOpenProfile: (uid) =>
                          _openProfileInCurrentTab(targetUserId: uid),
                      onOpenLogin: _openLogin,
                      onRefreshFeed: _fetchFeed,
                      onShowAccountMenu: _showAccountMenu,
                    ),
                  ),
                  _buildTabNavigator(
                    2,
                    _AlertsTabPage(
                      notificationsNotifier: _notificationsNotifier,
                      isLoadingNotifier: _isLoadingNotificationsNotifier,
                      onSelectTab: _selectTab,
                      onOpenOwnProfile: _openOwnProfile,
                      onOpenProfile: (uid) =>
                          _openProfileInCurrentTab(targetUserId: uid),
                      onOpenLogin: _openLogin,
                      onRefreshFeed: _fetchFeed,
                      onRefreshNotifications: _fetchNotifications,
                      onShowAccountMenu: _showAccountMenu,
                    ),
                  ),
                  _buildTabNavigator(
                    3,
                    _ProfileTabPage(
                      refreshSignalNotifier: _profileRefreshNotifier,
                      onOpenLogin: _openLogin,
                    ),
                  ),
                ],
              ),
              Positioned(
                bottom: ShellLayoutMetrics.bottomNavBarMargin,
                left: 20,
                right: 20,
                child: IgnorePointer(
                  ignoring: hideBottomNav,
                  child: AnimatedSlide(
                    offset: hideBottomNav ? const Offset(0, 1.5) : Offset.zero,
                    duration: const Duration(milliseconds: 200),
                    curve: Curves.easeOutCubic,
                    child: AnimatedOpacity(
                      opacity: hideBottomNav ? 0.0 : 1.0,
                      duration: const Duration(milliseconds: 180),
                      child: SafeArea(
                        top: false,
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 448),
                            child: ValueListenableBuilder<
                                List<Map<String, dynamic>>>(
                              valueListenable: _notificationsNotifier,
                              builder: (_, notifications, _) {
                                return _buildFloatingBottomNav(
                                  user,
                                  hasNotifications: notifications.isNotEmpty,
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFloatingBottomNav(
    UserModel? user, {
    required bool hasNotifications,
  }) {
    final avatarUrl = user?.fullAvatarUrl ?? '';
    final isProfileActive = _selectedNavIndex == 3;

    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
        child: Container(
          height: ShellLayoutMetrics.bottomNavBarHeight,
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
                onTap: () => _selectTab(0),
              ),
              _buildNavItem(
                icon: Icons.explore_outlined,
                label: 'Explore',
                isActive: _selectedNavIndex == 1,
                onTap: () => _selectTab(1),
              ),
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
                hasDot: hasNotifications,
                onTap: () => _selectTab(2),
              ),
              InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: () => _selectTab(3),
                child: Container(
                  width: 52,
                  height: 50,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isProfileActive
                        ? Colors.white.withValues(alpha: 0.06)
                        : Colors.transparent,
                    boxShadow: isProfileActive
                        ? [
                            BoxShadow(
                              color: StitchColors.secondaryContainer
                                  .withValues(alpha: 0.25),
                              blurRadius: 16,
                            ),
                          ]
                        : null,
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(1.5),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isProfileActive
                                ? StitchColors.secondary
                                : Colors.transparent,
                            width: 1.5,
                          ),
                        ),
                        child: UserAvatar(
                          radius: 10,
                          imageUrl: avatarUrl,
                          displayName: user?.name,
                          fontSize: 10,
                          fallbackIcon: Icons.person_outline,
                          fallbackIconSize: 14,
                          fallbackIconColor: isProfileActive
                              ? StitchColors.secondary
                              : StitchColors.onSurfaceVariant,
                        ),
                      ),
                      const Gap(2),
                      Text(
                        'Profile',
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.fade,
                        style: TextStyle(
                          fontSize: 9.5,
                          fontWeight: FontWeight.w600,
                          color: isProfileActive
                              ? StitchColors.secondary
                              : StitchColors.onSurfaceVariant,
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
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.fade,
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

class _TabNavigatorObserver extends NavigatorObserver {
  final int tabIndex;
  final void Function(int tabIndex, bool canPop, bool isFullscreen)
      onStackChanged;
  final List<Route<dynamic>> _stack = [];

  _TabNavigatorObserver({
    required this.tabIndex,
    required this.onStackChanged,
  });

  void _notify() {
    final canPop = _stack.length > 1;
    final topRoute = _stack.isNotEmpty ? _stack.last : null;
    final isFullscreen = ShellRouteNames.isFullscreenRoute(topRoute);
    onStackChanged(tabIndex, canPop, isFullscreen);
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.add(route);
    _notify();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.remove(route);
    _notify();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _stack.remove(route);
    _notify();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final idx = oldRoute != null ? _stack.indexOf(oldRoute) : -1;
    if (idx >= 0) {
      if (newRoute != null) {
        _stack[idx] = newRoute;
      } else {
        _stack.removeAt(idx);
      }
    } else if (newRoute != null) {
      _stack.add(newRoute);
    }
    _notify();
  }
}

List<UserModel> _extractStoryUsers(PostViewModel vm, UserModel? currentUser) {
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

class _TabShellFrame extends StatelessWidget {
  final String sectionTitle;
  final ValueNotifier<List<Map<String, dynamic>>> notificationsNotifier;
  final void Function(int index, {bool popToRootIfActive}) onSelectTab;
  final VoidCallback onOpenOwnProfile;
  final void Function(int userId) onOpenProfile;
  final VoidCallback onOpenLogin;
  final VoidCallback onRefreshFeed;
  final void Function(BuildContext tabContext, UserModel user)
      onShowAccountMenu;
  final Widget primaryChild;

  const _TabShellFrame({
    required this.sectionTitle,
    required this.notificationsNotifier,
    required this.onSelectTab,
    required this.onOpenOwnProfile,
    required this.onOpenProfile,
    required this.onOpenLogin,
    required this.onRefreshFeed,
    required this.onShowAccountMenu,
    required this.primaryChild,
  });

  @override
  Widget build(BuildContext context) {
    final postViewModel = context.watch<PostViewModel>();
    final user = context.watch<LoginViewModel>().user;
    final screenWidth = MediaQuery.of(context).size.width;
    final isDesktop = screenWidth >= 960;

    return Scaffold(
      backgroundColor: StitchColors.background,
      body: Stack(
        children: [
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
          SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.only(top: 64),
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: isDesktop ? 1000 : 660,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        flex: 7,
                        child: primaryChild,
                      ),
                      if (isDesktop) ...[
                        const Gap(28),
                        SizedBox(
                          width: 320,
                          child: _buildDesktopSidebar(
                            context,
                            postViewModel,
                            user,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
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
                          maxWidth: isDesktop ? 1000 : 660,
                        ),
                        child: SizedBox(
                          height: 64,
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: screenWidth < 380 ? 12 : 20,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Flexible(
                                  child: GestureDetector(
                                    onTap: () {
                                      onSelectTab(0);
                                      onRefreshFeed();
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
                                        const Gap(8),
                                        const Flexible(
                                          child: Text(
                                            'ZieSocial',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              fontSize: 16.5,
                                              fontWeight: FontWeight.w700,
                                              color: StitchColors.onSurface,
                                              letterSpacing: -0.3,
                                            ),
                                          ),
                                        ),
                                        if (screenWidth > 480) ...[
                                          const Gap(8),
                                          Text(
                                            sectionTitle,
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w600,
                                              letterSpacing: 0.8,
                                              color: StitchColors
                                                  .onSurfaceVariant
                                                  .withValues(alpha: 0.65),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                                const Gap(6),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (screenWidth >= 440) ...[
                                      _buildHeaderIconButton(
                                        icon: Icons.person_search_outlined,
                                        tooltip: 'Cari Pengguna & Explore',
                                        dotColor:
                                            StitchColors.secondaryContainer,
                                        onTap: () => onSelectTab(1),
                                      ),
                                      const Gap(4),
                                    ],
                                    Builder(
                                      builder: (dmCtx) {
                                        final unread = dmCtx
                                            .watch<DmViewModel>()
                                            .totalUnread;
                                        return Tooltip(
                                          message: 'Pesan Langsung',
                                          child: InkWell(
                                            onTap: () {
                                              if (user == null) {
                                                onOpenLogin();
                                                return;
                                              }
                                              Navigator.push(
                                                dmCtx,
                                                MaterialPageRoute(
                                                  builder: (_) =>
                                                      const MessagesView(),
                                                ),
                                              );
                                            },
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            child: SizedBox(
                                              width: 36,
                                              height: 36,
                                              child: Stack(
                                                alignment: Alignment.center,
                                                children: [
                                                  const Icon(
                                                    Icons
                                                        .chat_bubble_outline_rounded,
                                                    size: 20,
                                                    color: StitchColors
                                                        .onSurfaceVariant,
                                                  ),
                                                  if (unread > 0)
                                                    Positioned(
                                                      top: 3,
                                                      right: 2,
                                                      child: Container(
                                                        padding:
                                                            const EdgeInsets
                                                                .symmetric(
                                                          horizontal: 4.5,
                                                          vertical: 1,
                                                        ),
                                                        decoration:
                                                            BoxDecoration(
                                                          color: StitchColors
                                                              .pinkAccent,
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(
                                                            999,
                                                          ),
                                                        ),
                                                        child: Text(
                                                          unread > 99
                                                              ? '99+'
                                                              : '$unread',
                                                          style:
                                                              const TextStyle(
                                                            color: Colors.white,
                                                            fontSize: 9,
                                                            fontWeight:
                                                                FontWeight.w800,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        );
                                      },
                                    ),
                                    if (screenWidth >= 440) ...[
                                      const Gap(4),
                                      ValueListenableBuilder<
                                          List<Map<String, dynamic>>>(
                                        valueListenable: notificationsNotifier,
                                        builder: (_, notifications, _) {
                                          return _buildHeaderIconButton(
                                            icon: Icons
                                                .notifications_none_rounded,
                                            tooltip: 'Notifikasi',
                                            dotColor: notifications.isNotEmpty
                                                ? StitchColors.primary
                                                : null,
                                            onTap: () => onSelectTab(2),
                                          );
                                        },
                                      ),
                                    ],
                                    const Gap(6),
                                    if (user != null)
                                      GestureDetector(
                                        onTap: onOpenOwnProfile,
                                        onLongPress: () =>
                                            onShowAccountMenu(context, user),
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
                                                  onShowAccountMenu(
                                                context,
                                                user,
                                              ),
                                            ),
                                          ],
                                        ),
                                      )
                                    else
                                      ElevatedButton.icon(
                                        onPressed: onOpenLogin,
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

  Widget _buildDesktopSidebar(
    BuildContext context,
    PostViewModel vm,
    UserModel? currentUser,
  ) {
    final creators = _extractStoryUsers(vm, currentUser).take(6).toList();
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        0,
        12,
        20,
        ShellLayoutMetrics.contentBottomPadding(context),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
                        onTap: onOpenOwnProfile,
                        child: UserAvatar(
                          radius: 24,
                          imageUrl: currentUser.fullAvatarUrl,
                          displayName: currentUser.name,
                        ),
                      ),
                      const Gap(12),
                      Expanded(
                        child: GestureDetector(
                          onTap: onOpenOwnProfile,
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
                        onPressed: onOpenOwnProfile,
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
                        onPressed: onOpenLogin,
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
                  children: [
                    const Expanded(
                      child: Text(
                        'Kreator ZieSocial',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: StitchColors.onSurface,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => onSelectTab(1),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        minimumSize: const Size(0, 32),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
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
                        onTap: () => onOpenProfile(uid),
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
}

class _HomeFeedTabPage extends StatelessWidget {
  final ValueNotifier<String> selectedFilterNotifier;
  final ValueNotifier<List<Map<String, dynamic>>> notificationsNotifier;
  final void Function(int index, {bool popToRootIfActive}) onSelectTab;
  final VoidCallback onOpenOwnProfile;
  final void Function(int userId) onOpenProfile;
  final VoidCallback onOpenLogin;
  final VoidCallback onCreatePost;
  final VoidCallback onCreateStory;
  final void Function(List<StoryGroupModel> groups, int initialGroupIndex)
      onOpenStoryViewer;
  final VoidCallback onRefreshFeed;
  final void Function(BuildContext tabContext, UserModel user)
      onShowAccountMenu;

  const _HomeFeedTabPage({
    required this.selectedFilterNotifier,
    required this.notificationsNotifier,
    required this.onSelectTab,
    required this.onOpenOwnProfile,
    required this.onOpenProfile,
    required this.onOpenLogin,
    required this.onCreatePost,
    required this.onCreateStory,
    required this.onOpenStoryViewer,
    required this.onRefreshFeed,
    required this.onShowAccountMenu,
  });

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
    String selectedFilter,
    int? currentUserId,
  ) {
    final all = vm.posts;
    if (selectedFilter == 'For You') {
      return all;
    }
    if (selectedFilter == 'Following') {
      return all
          .where((p) =>
              (p.author?.isFollowed ?? false) ||
              (currentUserId != null && p.author?.id == currentUserId))
          .toList();
    }
    if (selectedFilter == 'Saved') {
      return all.where((p) => vm.isBookmarked(p.id)).toList();
    }
    if (selectedFilter.startsWith('#')) {
      final tagLower = selectedFilter.toLowerCase();
      return all
          .where((p) => p.caption.toLowerCase().contains(tagLower))
          .toList();
    }
    return all;
  }

  @override
  Widget build(BuildContext context) {
    final postViewModel = context.watch<PostViewModel>();
    final storyViewModel = context.watch<StoryViewModel>();
    final memoryViewModel = context.watch<MemoryViewModel>();
    final user = context.watch<LoginViewModel>().user;
    final currentUserId = user != null ? int.tryParse(user.id) : null;

    return _TabShellFrame(
      sectionTitle: 'HOME FEED',
      notificationsNotifier: notificationsNotifier,
      onSelectTab: onSelectTab,
      onOpenOwnProfile: onOpenOwnProfile,
      onOpenProfile: onOpenProfile,
      onOpenLogin: onOpenLogin,
      onRefreshFeed: onRefreshFeed,
      onShowAccountMenu: onShowAccountMenu,
      primaryChild: RefreshIndicator(
        color: StitchColors.secondaryContainer,
        backgroundColor: StitchColors.surfaceContainerHigh,
        onRefresh: () async {
          await Future.wait([
            postViewModel.refresh(currentUserId: currentUserId),
            storyViewModel.fetchActiveStories(currentUserId: currentUserId),
            if (currentUserId != null && currentUserId > 0)
              memoryViewModel.fetchTodayMemories(userId: currentUserId),
          ]);
        },
        child: ValueListenableBuilder<String>(
          valueListenable: selectedFilterNotifier,
          builder: (context, selectedFilter, _) {
            return _buildHomeFeedBody(
              context,
              postViewModel,
              storyViewModel,
              memoryViewModel,
              user,
              currentUserId,
              selectedFilter,
            );
          },
        ),
      ),
    );
  }

  Widget _buildHomeFeedBody(
    BuildContext context,
    PostViewModel viewModel,
    StoryViewModel storyViewModel,
    MemoryViewModel memoryViewModel,
    UserModel? currentUser,
    int? currentUserId,
    String selectedFilter,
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
          padding: EdgeInsets.fromLTRB(
            24,
            24,
            24,
            ShellLayoutMetrics.contentBottomPadding(context),
          ),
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
    final filteredPosts =
        _getFilteredPosts(viewModel, selectedFilter, currentUserId);
    final ownStoryGroup = storyViewModel.ownStoryGroup(currentUserId);
    final otherStoryGroups = storyViewModel.otherStoryGroups(currentUserId);
    final viewerGroups = <StoryGroupModel>[
      ?ownStoryGroup,
      ...otherStoryGroups,
    ];

    return ListView(
      key: const PageStorageKey<String>('home_feed_scroll'),
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(
        top: 8,
        bottom: ShellLayoutMetrics.contentBottomPadding(context),
      ),
      children: [
        SizedBox(
          height: 44,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: categories.length,
            separatorBuilder: (_, _) => const Gap(8),
            itemBuilder: (context, index) {
              final category = categories[index];
              final isSelected = selectedFilter == category;
              return Center(
                child: Material(
                  color: isSelected
                      ? StitchColors.secondaryContainer
                      : StitchColors.surfaceContainerHigh
                          .withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(999),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(999),
                    onTap: () => selectedFilterNotifier.value = category,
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
        if (currentUserId != null &&
            currentUserId > 0 &&
            memoryViewModel.shouldShowHomeCard) ...[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: MemoryCard(
              items: memoryViewModel.allItems,
              onDismiss: () => memoryViewModel.dismissForToday(currentUserId),
              onShared: onRefreshFeed,
            ),
          ),
          const Gap(14),
        ],
        SizedBox(
          height: 98,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: 1 + otherStoryGroups.length,
            separatorBuilder: (_, _) => const Gap(16),
            itemBuilder: (context, index) {
              if (index == 0) {
                return _buildYourStoryItem(
                  currentUser,
                  ownStoryGroup,
                  viewerGroups,
                );
              }
              final group = otherStoryGroups[index - 1];
              final groupIdx =
                  (ownStoryGroup != null ? 1 : 0) + (index - 1);
              return _buildStoryGroupItem(group, viewerGroups, groupIdx);
            },
          ),
        ),
        const Gap(16),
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
                        selectedFilter == 'For You'
                            ? 'Belum Ada Postingan'
                            : 'Tidak ada postingan pada filter "$selectedFilter"',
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
                        onPressed: selectedFilter == 'For You'
                            ? onCreatePost
                            : () => selectedFilterNotifier.value = 'For You',
                        style: ElevatedButton.styleFrom(
                          backgroundColor: StitchColors.secondaryContainer,
                          foregroundColor: StitchColors.onSecondaryContainer,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                        icon: Icon(selectedFilter == 'For You'
                            ? Icons.add
                            : Icons.clear_all),
                        label: Text(
                          selectedFilter == 'For You'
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
                        onPostUpdated: onRefreshFeed,
                      ),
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
                              onTap: () {
                                viewModel.refresh(
                                  currentUserId: currentUserId,
                                );
                                storyViewModel.fetchActiveStories(
                                  currentUserId: currentUserId,
                                );
                              },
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

  Widget _buildYourStoryItem(
    UserModel? currentUser,
    StoryGroupModel? ownStoryGroup,
    List<StoryGroupModel> viewerGroups,
  ) {
    final avatarUrl = currentUser?.fullAvatarUrl ?? '';
    final hasActiveStory = ownStoryGroup != null && ownStoryGroup.stories.isNotEmpty;

    return GestureDetector(
      onTap: () {
        if (hasActiveStory) {
          onOpenStoryViewer(viewerGroups, 0);
        } else {
          onCreateStory();
        }
      },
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
                    gradient:
                        hasActiveStory ? StitchColors.storyRingGradient : null,
                    color: hasActiveStory
                        ? null
                        : StitchColors.surfaceContainerHighest
                            .withValues(alpha: 0.8),
                    boxShadow: hasActiveStory
                        ? [
                            BoxShadow(
                              color: StitchColors.secondaryContainer
                                  .withValues(alpha: 0.35),
                              blurRadius: 12,
                            ),
                          ]
                        : null,
                  ),
                  child: Container(
                    padding: EdgeInsets.all(hasActiveStory ? 2 : 0),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: hasActiveStory
                          ? StitchColors.surface
                          : Colors.transparent,
                    ),
                    child: UserAvatar(
                      radius: hasActiveStory ? 29 : 31,
                      backgroundColor: StitchColors.surfaceContainerLow,
                      imageUrl: avatarUrl,
                      displayName: currentUser?.name,
                      fallbackText: '+',
                      fontSize: 20,
                    ),
                  ),
                ),
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: GestureDetector(
                    onTap: onCreateStory,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: StitchColors.fabGradient,
                        border: Border.all(
                          color: StitchColors.surface,
                          width: 1.5,
                        ),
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
                        size: 14,
                        color: StitchColors.onPrimaryContainer,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const Gap(6),
            const Text(
              'Cerita Anda',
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

  Widget _buildStoryGroupItem(
    StoryGroupModel group,
    List<StoryGroupModel> viewerGroups,
    int groupIndex,
  ) {
    final storyUser = group.user;
    final avatarUrl = storyUser.fullAvatarUrl;
    final hasUnviewed = group.hasUnviewed;

    return GestureDetector(
      onTap: () => onOpenStoryViewer(viewerGroups, groupIndex),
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
                gradient: hasUnviewed ? StitchColors.storyRingGradient : null,
                color: hasUnviewed
                    ? null
                    : StitchColors.outlineVariant.withValues(alpha: 0.75),
                boxShadow: hasUnviewed
                    ? [
                        BoxShadow(
                          color: StitchColors.secondaryContainer
                              .withValues(alpha: 0.35),
                          blurRadius: 12,
                        ),
                      ]
                    : null,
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
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
                color: hasUnviewed
                    ? StitchColors.onSurface
                    : StitchColors.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExploreTabPage extends StatefulWidget {
  final ValueNotifier<List<Map<String, dynamic>>> notificationsNotifier;
  final void Function(int index, {bool popToRootIfActive}) onSelectTab;
  final VoidCallback onOpenOwnProfile;
  final void Function(int userId) onOpenProfile;
  final VoidCallback onOpenLogin;
  final VoidCallback onRefreshFeed;
  final void Function(BuildContext tabContext, UserModel user)
      onShowAccountMenu;

  const _ExploreTabPage({
    required this.notificationsNotifier,
    required this.onSelectTab,
    required this.onOpenOwnProfile,
    required this.onOpenProfile,
    required this.onOpenLogin,
    required this.onRefreshFeed,
    required this.onShowAccountMenu,
  });

  @override
  State<_ExploreTabPage> createState() => _ExploreTabPageState();
}

class _ExploreTabPageState extends State<_ExploreTabPage> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final vm = context.watch<PostViewModel>();
    final user = context.watch<LoginViewModel>().user;
    final currentUserId = user != null ? int.tryParse(user.id) : null;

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

    return _TabShellFrame(
      sectionTitle: 'EXPLORE',
      notificationsNotifier: widget.notificationsNotifier,
      onSelectTab: widget.onSelectTab,
      onOpenOwnProfile: widget.onOpenOwnProfile,
      onOpenProfile: widget.onOpenProfile,
      onOpenLogin: widget.onOpenLogin,
      onRefreshFeed: widget.onRefreshFeed,
      onShowAccountMenu: widget.onShowAccountMenu,
      primaryChild: ListView(
        key: const PageStorageKey<String>('explore_scroll'),
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          ShellLayoutMetrics.contentBottomPadding(context),
        ),
        children: [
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
                      hintText:
                          'Cari pengguna (@username, nama) atau caption...',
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
                  onTap: () => widget.onOpenProfile(uid),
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
              onPostUpdated: widget.onRefreshFeed,
            ),
        ],
      ),
    );
  }
}

class _AlertsTabPage extends StatelessWidget {
  final ValueNotifier<List<Map<String, dynamic>>> notificationsNotifier;
  final ValueNotifier<bool> isLoadingNotifier;
  final void Function(int index, {bool popToRootIfActive}) onSelectTab;
  final VoidCallback onOpenOwnProfile;
  final void Function(int userId) onOpenProfile;
  final VoidCallback onOpenLogin;
  final VoidCallback onRefreshFeed;
  final Future<void> Function(int userId) onRefreshNotifications;
  final void Function(BuildContext tabContext, UserModel user)
      onShowAccountMenu;

  const _AlertsTabPage({
    required this.notificationsNotifier,
    required this.isLoadingNotifier,
    required this.onSelectTab,
    required this.onOpenOwnProfile,
    required this.onOpenProfile,
    required this.onOpenLogin,
    required this.onRefreshFeed,
    required this.onRefreshNotifications,
    required this.onShowAccountMenu,
  });

  @override
  Widget build(BuildContext context) {
    final user = context.watch<LoginViewModel>().user;
    final currentUserId = user != null ? int.tryParse(user.id) : null;

    return _TabShellFrame(
      sectionTitle: 'ALERTS',
      notificationsNotifier: notificationsNotifier,
      onSelectTab: onSelectTab,
      onOpenOwnProfile: onOpenOwnProfile,
      onOpenProfile: onOpenProfile,
      onOpenLogin: onOpenLogin,
      onRefreshFeed: onRefreshFeed,
      onShowAccountMenu: onShowAccountMenu,
      primaryChild: ValueListenableBuilder<bool>(
        valueListenable: isLoadingNotifier,
        builder: (context, isLoading, _) {
          return ValueListenableBuilder<List<Map<String, dynamic>>>(
            valueListenable: notificationsNotifier,
            builder: (context, notifications, _) {
              return _buildBody(
                context,
                user,
                currentUserId,
                notifications,
                isLoading,
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    UserModel? user,
    int? currentUserId,
    List<Map<String, dynamic>> notifications,
    bool isLoading,
  ) {
    if (user == null || currentUserId == null) {
      return Center(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            24,
            24,
            24,
            ShellLayoutMetrics.contentBottomPadding(context),
          ),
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
                onPressed: onOpenLogin,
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

    if (isLoading && notifications.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(
          color: StitchColors.secondaryContainer,
        ),
      );
    }

    return RefreshIndicator(
      color: StitchColors.secondaryContainer,
      backgroundColor: StitchColors.surfaceContainerHigh,
      onRefresh: () => onRefreshNotifications(currentUserId),
      child: ListView(
        key: const PageStorageKey<String>('alerts_scroll'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(
          20,
          12,
          20,
          ShellLayoutMetrics.contentBottomPadding(context),
        ),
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
                onPressed: () => onRefreshNotifications(currentUserId),
                icon: const Icon(
                  Icons.refresh,
                  color: StitchColors.secondaryContainer,
                ),
              ),
            ],
          ),
          const Gap(8),
          if (notifications.isEmpty)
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
            ...notifications.map((item) {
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
              final sourceType = item['source_type']?.toString() ?? '';
              final canReshare = item['can_reshare'] == true;
              final storyId =
                  int.tryParse(item['story_id']?.toString() ?? '') ?? 0;
              final storyMediaUrl = item['story_media_url']?.toString() ?? '';
              final storyMediaType =
                  item['story_media_type']?.toString() ?? 'image';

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
              } else if (type == 'mention') {
                badgeIcon = Icons.alternate_email_rounded;
                badgeColor = StitchColors.secondary;
                final sourceLabel = switch (sourceType) {
                  'post' => 'postingan',
                  'comment' => 'komentar',
                  'story' => 'story',
                  'bio' => 'bio profil',
                  _ => 'konten',
                };
                actionLabel = detail.isNotEmpty && sourceType != 'bio'
                    ? 'menyebut kamu di $sourceLabel: "$detail"'
                    : 'menyebut kamu di $sourceLabel';
              } else if (type == 'story_reshare') {
                badgeIcon = Icons.repeat_rounded;
                badgeColor = StitchColors.secondaryContainer;
                actionLabel = 'membagikan ulang story kamu';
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
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ListTile(
                      onTap: () {
                        if (actorId > 0) {
                          onOpenProfile(actorId);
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
                    if (type == 'mention' &&
                        sourceType == 'story' &&
                        canReshare &&
                        storyId > 0)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: ElevatedButton.icon(
                            onPressed: () async {
                              final ok = await StoryReshareSheet.show(
                                context,
                                storyId: storyId,
                                sourceUsername: actorUsername,
                                mediaUrl: storyMediaUrl,
                                mediaType: storyMediaType,
                                initialCaption: detail,
                              );
                              if (ok) {
                                await onRefreshNotifications(currentUserId);
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: StitchColors.secondaryContainer,
                              foregroundColor:
                                  StitchColors.onSecondaryContainer,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              minimumSize: const Size(0, 36),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(Icons.repeat_rounded, size: 16),
                            label: const Text(
                              'Tambahkan ke story Anda',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _ProfileTabPage extends StatelessWidget {
  final ValueNotifier<int> refreshSignalNotifier;
  final VoidCallback onOpenLogin;

  const _ProfileTabPage({
    required this.refreshSignalNotifier,
    required this.onOpenLogin,
  });

  @override
  Widget build(BuildContext context) {
    final user = context.watch<LoginViewModel>().user;
    final userId = user != null ? int.tryParse(user.id) : null;

    if (user == null || userId == null || userId <= 0) {
      return Scaffold(
        backgroundColor: StitchColors.background,
        appBar: AppBar(
          backgroundColor: StitchColors.surfaceContainerLow,
          foregroundColor: StitchColors.onSurface,
          elevation: 0,
          title: const Text(
            'Profil',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
          ),
        ),
        body: Center(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              24,
              24,
              24,
              ShellLayoutMetrics.contentBottomPadding(context),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.person_outline_rounded,
                  size: 60,
                  color: StitchColors.secondaryContainer,
                ),
                const Gap(12),
                const Text(
                  'Login untuk melihat Profil Anda',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: StitchColors.onSurface,
                  ),
                ),
                const Gap(8),
                const Text(
                  'Kelola postingan, arsip, foto profil, dan informasi akun Anda di sini.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: StitchColors.onSurfaceVariant),
                ),
                const Gap(18),
                ElevatedButton(
                  onPressed: onOpenLogin,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: StitchColors.secondaryContainer,
                    foregroundColor: StitchColors.onSecondaryContainer,
                  ),
                  child: const Text('Login Sekarang'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return ValueListenableBuilder<int>(
      valueListenable: refreshSignalNotifier,
      builder: (_, refreshSignal, _) {
        return ProfileView(
          key: ValueKey<String>('profile_tab_$userId'),
          userId: userId,
          refreshSignal: refreshSignal,
        );
      },
    );
  }
}
