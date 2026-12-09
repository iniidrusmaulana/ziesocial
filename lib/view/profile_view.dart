import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gap/gap.dart';
import 'package:provider/provider.dart';
import 'package:ziesocial/card/post_card.dart';
import 'package:ziesocial/core/app_colors.dart';
import 'package:ziesocial/core/constants.dart';
import 'package:ziesocial/core/network.dart';
import 'package:ziesocial/core/shell_navigation.dart';
import 'package:ziesocial/model/post_model.dart';
import 'package:ziesocial/model/profile_model.dart';
import 'package:ziesocial/model/user_model.dart';
import 'package:ziesocial/view/archive_view.dart';
import 'package:ziesocial/view/edit_profile_view.dart';
import 'package:ziesocial/view/login_view.dart';
import 'package:ziesocial/view/story_viewer_view.dart';
import 'package:ziesocial/viewmodel/login_viewmodel.dart';
import 'package:ziesocial/viewmodel/post_viewmodel.dart';
import 'package:ziesocial/viewmodel/story_viewmodel.dart';
import 'package:ziesocial/widget/user_avatar.dart';

class ProfileView extends StatefulWidget {
  final int userId;
  final int refreshSignal;

  const ProfileView({
    super.key,
    required this.userId,
    this.refreshSignal = 0,
  });

  @override
  State<ProfileView> createState() => _ProfileViewState();
}

class _ProfileViewState extends State<ProfileView> {
  bool _isGridView = true;
  ProfileModel? _localProfile;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _fetchProfileData();
  }

  @override
  void didUpdateWidget(covariant ProfileView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId) {
      setState(() {
        _localProfile = null;
        _errorMessage = null;
      });
      _fetchProfileData();
    } else if (oldWidget.refreshSignal != widget.refreshSignal) {
      _fetchProfileData();
    }
  }

  Future<void> _fetchProfileData() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    final currentUser = context.read<LoginViewModel>().user;
    final currentUserId =
        currentUser != null ? int.tryParse(currentUser.id) : null;

    try {
      final apiClient = ApiClient();
      String url = '${ApiConstants.userProfile}?user_id=${widget.userId}';
      if (currentUserId != null && currentUserId > 0) {
        url = '$url&current_user_id=$currentUserId';
      }

      final response = await apiClient.get(url);
      final rawUser = response['user'];
      if (rawUser is! Map) {
        throw Exception('Respons profil dari server tidak lengkap.');
      }

      final profile = ProfileModel.fromJson(response);
      if (profile.user.id.isEmpty ||
          profile.user.username.trim().isEmpty ||
          profile.user.name.trim().isEmpty) {
        throw Exception('Data profil dari server tidak lengkap.');
      }

      if (mounted) {
        setState(() {
          _localProfile = profile;
          _isLoading = false;
        });

        if (currentUserId != null && currentUserId == widget.userId) {
          context.read<LoginViewModel>().updateUser(profile.user);
          context.read<PostViewModel>().updateAuthorInPosts(profile.user);
        }
      }
    } catch (e) {
      final message = e.toString().replaceFirst('Exception: ', '');
      if (mounted) {
        setState(() {
          _errorMessage = message;
          _isLoading = false;
        });
        if (_localProfile != null) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              backgroundColor: StitchColors.errorContainer,
              content: Text(
                message,
                style: const TextStyle(color: StitchColors.error),
              ),
            ),
          );
        }
      }
    }
  }

  Future<void> _goToLogin() async {
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        settings: const RouteSettings(name: ShellRouteNames.login),
        builder: (_) => const LoginView(),
      ),
    );
    if (mounted) _fetchProfileData();
  }

  Future<void> _handleFollowToggle() async {
    final currentUser = context.read<LoginViewModel>().user;
    if (currentUser == null) {
      await _goToLogin();
      return;
    }

    final followerId = int.tryParse(currentUser.id) ?? 0;
    if (followerId <= 0 || _localProfile == null) return;

    final origIsFollowing = _localProfile!.isFollowing;
    final origCount = _localProfile!.followersCount;

    // Optimistic UI update
    setState(() {
      _localProfile = _localProfile!.copyWith(
        isFollowing: !origIsFollowing,
        followersCount: !origIsFollowing ? origCount + 1 : (origCount - 1).clamp(0, 999999),
      );
    });

    try {
      final apiClient = ApiClient();
      final res = await apiClient.post(
        ApiConstants.toggleFollow,
        body: {
          'follower_id': followerId,
          'following_id': widget.userId,
        },
      );

      if (mounted) {
        setState(() {
          _localProfile = _localProfile!.copyWith(
            isFollowing: res['is_following'] == true,
            followersCount: int.tryParse(res['followers_count']?.toString() ?? '') ?? _localProfile!.followersCount,
          );
        });
      }
    } catch (e) {
      // Revert jika gagal
      if (mounted) {
        setState(() {
          _localProfile = _localProfile!.copyWith(
            isFollowing: origIsFollowing,
            followersCount: origCount,
          );
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: StitchColors.errorContainer,
            content: Text(
              e.toString().replaceFirst('Exception: ', ''),
              style: const TextStyle(color: StitchColors.error),
            ),
          ),
        );
      }
    }
  }

  Future<void> _openEditProfile() async {
    final loggedIn = context.read<LoginViewModel>().user;
    if (loggedIn == null) {
      await _goToLogin();
      return;
    }

    // Gunakan data terkini dari _localProfile jika ada
    final userToEdit = (_localProfile != null)
        ? _localProfile!.user.copyWith(
            email: _localProfile!.user.email.isNotEmpty
                ? _localProfile!.user.email
                : loggedIn.email,
          )
        : loggedIn;

    final updatedProfile = await Navigator.push<ProfileModel>(
      context,
      MaterialPageRoute(
        builder: (_) => EditProfileView(user: userToEdit),
      ),
    );

    if (updatedProfile != null && mounted) {
      setState(() {
        _localProfile = updatedProfile;
      });
      await _fetchProfileData();
    }
  }

  Future<void> _openArchive() async {
    final loggedIn = context.read<LoginViewModel>().user;
    if (loggedIn == null) {
      await _goToLogin();
      return;
    }
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ArchiveView()),
    );
    if (mounted) {
      final uid = int.tryParse(loggedIn.id);
      await _fetchProfileData();
      if (mounted) {
        context.read<PostViewModel>().fetchPosts(currentUserId: uid);
        context.read<StoryViewModel>().fetchActiveStories(currentUserId: uid);
      }
    }
  }

  void _handlePostArchivedLocally(int postId) {
    if (!mounted || _localProfile == null) return;
    final remaining =
        _localProfile!.posts.where((p) => p.id != postId).toList();
    final removedCount = _localProfile!.posts.length - remaining.length;
    setState(() {
      _localProfile = _localProfile!.copyWith(
        posts: remaining,
        postsCount: (_localProfile!.postsCount - removedCount).clamp(0, 999999),
      );
    });
  }

  Future<void> _openUserActiveStories() async {
    final currentUser = context.read<LoginViewModel>().user;
    final currentUserId =
        currentUser != null ? int.tryParse(currentUser.id) : null;
    final storyVM = context.read<StoryViewModel>();

    final group = await storyVM.fetchUserActiveStories(
      userId: widget.userId,
      currentUserId: currentUserId,
    );

    if (!mounted || group == null || group.stories.isEmpty) {
      if (mounted) {
        await _fetchProfileData();
      }
      return;
    }

    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute(
        settings: const RouteSettings(name: ShellRouteNames.storyViewer),
        builder: (_) => StoryViewerView(
          groups: [group],
          initialGroupIndex: 0,
        ),
      ),
    );

    if (mounted) {
      await Future.wait([
        _fetchProfileData(),
        storyVM.fetchActiveStories(currentUserId: currentUserId),
      ]);
    }
  }

  void _shareProfile(String username, String name) {
    final shareText = 'Lihat profil @$username ($name) di ZieSocial!';
    Clipboard.setData(ClipboardData(text: shareText));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: StitchColors.surfaceContainerHigh,
        duration: Duration(seconds: 2),
        content: Text(
          'Tautan profil disalin ke clipboard!',
          style: TextStyle(color: StitchColors.onSurface),
        ),
      ),
    );
  }

  void _showPostDetailModal(PostModel post) {
    showModalBottomSheet(
      context: context,
      useRootNavigator: false,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.85,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          builder: (sheetCtx, controller) {
            return Container(
              decoration: const BoxDecoration(
                color: StitchColors.surfaceContainer,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Column(
                children: [
                  Container(
                    margin: const EdgeInsets.symmetric(vertical: 10),
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: StitchColors.outlineVariant,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  Expanded(
                    child: ListView(
                      controller: controller,
                      padding: EdgeInsets.fromLTRB(
                        16,
                        8,
                        16,
                        ShellLayoutMetrics.modalBottomPadding(sheetCtx),
                      ),
                      children: [
                        PostCard(
                          post: post,
                          onPostArchived: (postId) {
                            if (ctx.mounted && Navigator.canPop(ctx)) {
                              Navigator.pop(ctx);
                            }
                            _handlePostArchivedLocally(postId);
                          },
                          onPostUpdated: () {
                            if (ctx.mounted && Navigator.canPop(ctx)) {
                              Navigator.pop(ctx);
                            }
                            _fetchProfileData();
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = context.watch<LoginViewModel>().user;
    final currentUserId =
        currentUser != null ? int.tryParse(currentUser.id) ?? 0 : 0;
    final isMe = currentUserId > 0 && currentUserId == widget.userId;

    final profile = _localProfile;
    final headerUser = (profile != null)
        ? ((isMe && currentUser != null && currentUser.id == profile.user.id)
            ? currentUser
            : profile.user)
        : null;

    return Scaffold(
      backgroundColor: StitchColors.background,
      appBar: AppBar(
        backgroundColor: StitchColors.surfaceContainerLow,
        foregroundColor: StitchColors.onSurface,
        elevation: 0,
        title: Text(
          headerUser != null ? '@${headerUser.username}' : 'Profil Pengguna',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 17),
        ),
        actions: [
          if (isMe)
            IconButton(
              tooltip: 'Arsip',
              icon: const Icon(Icons.archive_outlined, size: 20),
              onPressed: _openArchive,
            ),
          if (headerUser != null)
            IconButton(
              tooltip: 'Bagikan Profil',
              icon: const Icon(Icons.share_outlined, size: 20),
              onPressed: () => _shareProfile(
                headerUser.username,
                headerUser.name,
              ),
            ),
          if (isMe)
            IconButton(
              tooltip: 'Edit Profil',
              icon: const Icon(Icons.edit_outlined, size: 20),
              onPressed: _openEditProfile,
            ),
          const Gap(4),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: _buildBody(profile, headerUser, isMe),
      ),
    );
  }

  Widget _buildBody(ProfileModel? profile, UserModel? displayedUser, bool isMe) {
    // 1. Loading state awal jika belum ada data
    if (_isLoading && profile == null) {
      return const Center(
        child: CircularProgressIndicator(
          color: StitchColors.secondaryContainer,
        ),
      );
    }

    // 2. Error state jika gagal memuat
    if (_errorMessage != null && profile == null) {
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
                'Gagal Memuat Profil',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: StitchColors.onSurface,
                ),
              ),
              const Gap(8),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: StitchColors.onSurfaceVariant),
              ),
              const Gap(20),
              ElevatedButton.icon(
                onPressed: _fetchProfileData,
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

    // 3. Fallback jika data kosong
    if (profile == null) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.person_off_outlined,
              size: 54,
              color: StitchColors.outline,
            ),
            const Gap(12),
            const Text(
              'Pengguna Tidak Ditemukan',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: StitchColors.onSurface,
              ),
            ),
            const Gap(16),
            ElevatedButton(
              onPressed: _fetchProfileData,
              child: const Text('Muat Ulang'),
            ),
          ],
        ),
      );
    }

    final user = displayedUser ?? profile.user;
    final avatarUrl = user.fullAvatarUrl;
    final storyVM = context.watch<StoryViewModel>();
    final cachedGroup = storyVM.groupForUser(widget.userId);
    final hasActiveStory =
        profile.hasActiveStory || (cachedGroup != null && cachedGroup.stories.isNotEmpty);
    final hasUnseenStory = hasActiveStory
        ? (cachedGroup != null ? cachedGroup.hasUnviewed : profile.hasUnseenStory)
        : false;

    return RefreshIndicator(
      color: StitchColors.secondaryContainer,
      backgroundColor: StitchColors.surfaceContainerHigh,
      onRefresh: () async => _fetchProfileData(),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: CustomScrollView(
            key: PageStorageKey<String>('profile_scroll_${widget.userId}'),
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              // ===== HEADER IDENTITAS PENGGUNA =====
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
                  child: Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(
                      color: StitchColors.surfaceContainer.withValues(alpha: 0.85),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(
                        color: StitchColors.outlineVariant.withValues(alpha: 0.3),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.35),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        // Avatar Profil dengan indikator Story aktif
                        Stack(
                          alignment: Alignment.center,
                          children: [
                            GestureDetector(
                              onTap: hasActiveStory
                                  ? _openUserActiveStories
                                  : null,
                              child: Container(
                                width: 104,
                                height: 104,
                                padding: EdgeInsets.all(hasActiveStory ? 3 : 0),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  gradient: hasActiveStory && hasUnseenStory
                                      ? StitchColors.storyRingGradient
                                      : null,
                                  color: hasActiveStory && !hasUnseenStory
                                      ? StitchColors.outlineVariant
                                          .withValues(alpha: 0.85)
                                      : null,
                                  boxShadow: hasActiveStory && hasUnseenStory
                                      ? [
                                          BoxShadow(
                                            color: StitchColors
                                                .secondaryContainer
                                                .withValues(alpha: 0.35),
                                            blurRadius: 20,
                                          ),
                                        ]
                                      : null,
                                ),
                                child: Container(
                                  padding:
                                      EdgeInsets.all(hasActiveStory ? 3 : 0),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: hasActiveStory
                                        ? StitchColors.surface
                                        : Colors.transparent,
                                  ),
                                  child: UserAvatar(
                                    radius: hasActiveStory ? 46 : 50,
                                    imageUrl: avatarUrl,
                                    displayName: user.name,
                                    fontSize: 36,
                                  ),
                                ),
                              ),
                            ),
                            if (isMe)
                              Positioned(
                                bottom: 2,
                                right: 2,
                                child: GestureDetector(
                                  onTap: _openEditProfile,
                                  child: Container(
                                    padding: const EdgeInsets.all(7),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: StitchColors.fabGradient,
                                      border: Border.all(
                                        color: StitchColors.surface,
                                        width: 2.5,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.edit,
                                      size: 14,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                          ],
                        ),

                        const Gap(14),

                        // Nama Lengkap + Verified Badge
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Flexible(
                              child: Text(
                                user.name,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 20,
                                  color: StitchColors.onSurface,
                                  letterSpacing: -0.3,
                                ),
                              ),
                            ),
                            const Gap(6),
                            const Icon(
                              Icons.verified,
                              size: 17,
                              color: StitchColors.secondaryContainer,
                            ),
                          ],
                        ),
                        const Gap(3),

                        // Username (@username)
                        Text(
                          '@${user.username}',
                          style: const TextStyle(
                            fontSize: 14,
                            color: StitchColors.secondary,
                            fontWeight: FontWeight.w500,
                          ),
                        ),

                        // Bio Pengguna
                        if (user.bio.isNotEmpty) ...[
                          const Gap(10),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Text(
                              user.bio,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 13.5,
                                height: 1.4,
                                color: StitchColors.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],

                        const Gap(20),

                        // Statistik Sejajar (Postingan, Pengikut, Mengikuti)
                        Container(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          decoration: BoxDecoration(
                            color: StitchColors.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: StitchColors.outlineVariant
                                  .withValues(alpha: 0.25),
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: _buildStatColumn(
                                  'Postingan',
                                  profile.postsCount,
                                ),
                              ),
                              _buildStatDivider(),
                              Expanded(
                                child: _buildStatColumn(
                                  'Followers',
                                  profile.followersCount,
                                ),
                              ),
                              _buildStatDivider(),
                              Expanded(
                                child: _buildStatColumn(
                                  'Following',
                                  profile.followingCount,
                                ),
                              ),
                            ],
                          ),
                        ),

                        const Gap(18),

                        // Tombol Aksi: Edit Profile & Bagikan / Follow
                        if (isMe)
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    flex: 6,
                                    child: ElevatedButton.icon(
                                      onPressed: _openEditProfile,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                            StitchColors.secondaryContainer,
                                        foregroundColor:
                                            StitchColors.onSecondaryContainer,
                                        elevation: 0,
                                        minimumSize: const Size.fromHeight(46),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                      ),
                                      icon: const Icon(Icons.edit_outlined,
                                          size: 18),
                                      label: const Text(
                                        'Edit Profil',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const Gap(10),
                                  Expanded(
                                    flex: 5,
                                    child: OutlinedButton.icon(
                                      onPressed: () => _shareProfile(
                                        user.username,
                                        user.name,
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: StitchColors.onSurface,
                                        side: const BorderSide(
                                          color: StitchColors.outlineVariant,
                                        ),
                                        minimumSize: const Size.fromHeight(46),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(14),
                                        ),
                                      ),
                                      icon: const Icon(Icons.share_outlined,
                                          size: 17),
                                      label: const Text(
                                        'Bagikan',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const Gap(10),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: _openArchive,
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: StitchColors.onSurface,
                                    backgroundColor: StitchColors
                                        .surfaceContainerLow
                                        .withValues(alpha: 0.7),
                                    side: BorderSide(
                                      color: StitchColors.outlineVariant
                                          .withValues(alpha: 0.5),
                                    ),
                                    minimumSize: const Size.fromHeight(44),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  icon: const Icon(
                                    Icons.archive_outlined,
                                    size: 18,
                                    color: StitchColors.secondaryContainer,
                                  ),
                                  label: const Text(
                                    'Arsip Story & Postingan',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13.5,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          )
                        else
                          Row(
                            children: [
                              Expanded(
                                flex: 6,
                                child: ElevatedButton.icon(
                                  onPressed: _handleFollowToggle,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: profile.isFollowing
                                        ? StitchColors.surfaceContainerHigh
                                        : StitchColors.secondaryContainer,
                                    foregroundColor: profile.isFollowing
                                        ? StitchColors.onSurface
                                        : StitchColors.onSecondaryContainer,
                                    elevation: 0,
                                    minimumSize: const Size.fromHeight(46),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  icon: Icon(
                                    profile.isFollowing
                                        ? Icons.person_remove_outlined
                                        : Icons.person_add_alt_1,
                                    size: 18,
                                  ),
                                  label: Text(
                                    profile.isFollowing ? 'Unfollow' : 'Follow',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                              ),
                              const Gap(10),
                              Expanded(
                                flex: 5,
                                child: OutlinedButton.icon(
                                  onPressed: () => _shareProfile(
                                    user.username,
                                    user.name,
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: StitchColors.onSurface,
                                    side: const BorderSide(
                                      color: StitchColors.outlineVariant,
                                    ),
                                    minimumSize: const Size.fromHeight(46),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                  ),
                                  icon: const Icon(Icons.share_outlined, size: 17),
                                  label: const Text(
                                    'Bagikan',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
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

              // Bar Toggle Tampilan Grid / Feed List
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.photo_library_outlined,
                            size: 18,
                            color: StitchColors.secondaryContainer,
                          ),
                          const Gap(8),
                          Text(
                            'Postingan (${profile.posts.length})',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: StitchColors.onSurface,
                            ),
                          ),
                        ],
                      ),
                      Container(
                        decoration: BoxDecoration(
                          color: StitchColors.surfaceContainerHigh
                              .withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: Icon(
                                Icons.grid_view_rounded,
                                size: 19,
                                color: _isGridView
                                    ? StitchColors.secondaryContainer
                                    : StitchColors.onSurfaceVariant,
                              ),
                              visualDensity: VisualDensity.compact,
                              tooltip: 'Tampilan Grid',
                              onPressed: () => setState(() => _isGridView = true),
                            ),
                            IconButton(
                              icon: Icon(
                                Icons.view_agenda_outlined,
                                size: 19,
                                color: !_isGridView
                                    ? StitchColors.secondaryContainer
                                    : StitchColors.onSurfaceVariant,
                              ),
                              visualDensity: VisualDensity.compact,
                              tooltip: 'Tampilan Feed',
                              onPressed: () => setState(() => _isGridView = false),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // ===== GRID ATAU FEED POSTINGAN =====
              if (profile.posts.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(
                      20,
                      36,
                      20,
                      ShellLayoutMetrics.contentBottomPadding(context),
                    ),
                    child: Container(
                      padding: const EdgeInsets.all(32),
                      decoration: BoxDecoration(
                        color: StitchColors.surfaceContainerLow
                            .withValues(alpha: 0.5),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: StitchColors.outlineVariant
                              .withValues(alpha: 0.25),
                        ),
                      ),
                      child: Column(
                        children: [
                          const Icon(
                            Icons.camera_alt_outlined,
                            size: 52,
                            color: StitchColors.outline,
                          ),
                          const Gap(12),
                          const Text(
                            'Belum Ada Postingan',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: StitchColors.onSurface,
                            ),
                          ),
                          const Gap(6),
                          Text(
                            isMe
                                ? 'Mulai bagikan momen atau karya Anda dengan membuat postingan pertama.'
                                : 'Pengguna ini belum membagikan postingan apa pun.',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 13,
                              color: StitchColors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              else if (_isGridView)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    18,
                    0,
                    18,
                    ShellLayoutMetrics.contentBottomPadding(context),
                  ),
                  sliver: SliverGrid(
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      crossAxisSpacing: 8,
                      mainAxisSpacing: 8,
                      childAspectRatio: 1.0,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final post = profile.posts[index];
                        final imgUrl = post.fullImageUrl;
                        return GestureDetector(
                          onTap: () => _showPostDetailModal(post),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              color: StitchColors.surfaceContainerLowest,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  if (imgUrl.isNotEmpty)
                                    Image.network(
                                      imgUrl,
                                      fit: BoxFit.cover,
                                      webHtmlElementStrategy:
                                          WebHtmlElementStrategy.fallback,
                                      loadingBuilder:
                                          (context, child, progress) {
                                        if (progress == null) return child;
                                        return const Center(
                                          child: SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: StitchColors
                                                  .secondaryContainer,
                                            ),
                                          ),
                                        );
                                      },
                                      errorBuilder: (_, _, _) => const Icon(
                                        Icons.broken_image_outlined,
                                        size: 28,
                                        color: StitchColors.outline,
                                      ),
                                    )
                                  else
                                    Center(
                                      child: Padding(
                                        padding: const EdgeInsets.all(8.0),
                                        child: Text(
                                          post.caption,
                                          maxLines: 3,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color:
                                                StitchColors.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    ),
                                  if (post.likeCount > 0)
                                    Positioned(
                                      bottom: 6,
                                      left: 6,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 6,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.black
                                              .withValues(alpha: 0.65),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            const Icon(
                                              Icons.favorite,
                                              size: 11,
                                              color: StitchColors.pinkAccent,
                                            ),
                                            const Gap(3),
                                            Text(
                                              '${post.likeCount}',
                                              style: const TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                                color: Colors.white,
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
                      },
                      childCount: profile.posts.length,
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(
                    18,
                    0,
                    18,
                    ShellLayoutMetrics.contentBottomPadding(context),
                  ),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final post = profile.posts[index];
                        return PostCard(
                          post: post,
                          onPostArchived: _handlePostArchivedLocally,
                          onPostUpdated: _fetchProfileData,
                        );
                      },
                      childCount: profile.posts.length,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatDivider() {
    return Container(
      width: 1,
      height: 32,
      color: StitchColors.outlineVariant.withValues(alpha: 0.4),
    );
  }

  Widget _buildStatColumn(String label, int count) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '$count',
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 18,
            color: StitchColors.onSurface,
          ),
        ),
        const Gap(2),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            color: StitchColors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
