import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:provider/provider.dart';
import 'package:ziesocial/core/app_colors.dart';
import 'package:ziesocial/core/shell_navigation.dart';
import 'package:ziesocial/model/dm_model.dart';
import 'package:ziesocial/view/dm_chat_view.dart';
import 'package:ziesocial/viewmodel/dm_viewmodel.dart';
import 'package:ziesocial/viewmodel/login_viewmodel.dart';
import 'package:ziesocial/widget/mention_suggestion_box.dart';
import 'package:ziesocial/widget/user_avatar.dart';

class MessagesView extends StatefulWidget {
  final DmConversationModel? initialConversation;

  const MessagesView({super.key, this.initialConversation});

  @override
  State<MessagesView> createState() => _MessagesViewState();
}

class _MessagesViewState extends State<MessagesView> {
  DmConversationModel? _selectedConversation;
  Timer? _listPollTimer;

  int get _currentUserId {
    final u = context.read<LoginViewModel>().user;
    return u != null ? (int.tryParse(u.id) ?? 0) : 0;
  }

  @override
  void initState() {
    super.initState();
    _selectedConversation = widget.initialConversation;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final uid = _currentUserId;
      if (uid > 0) {
        context.read<DmViewModel>().fetchConversations(uid);
        _listPollTimer = Timer.periodic(const Duration(seconds: 10), (_) {
          if (mounted) {
            context.read<DmViewModel>().fetchConversations(uid, silent: true);
          }
        });
      }
    });
  }

  @override
  void dispose() {
    _listPollTimer?.cancel();
    super.dispose();
  }

  Future<void> _openNewMessagePicker() async {
    final uid = _currentUserId;
    if (uid <= 0) return;

    final picked = await MentionSuggestionBox.showUserPicker(
      context,
      currentUserId: uid,
      title: 'Pesan Baru',
    );
    if (picked == null || !mounted) return;

    final dmVM = context.read<DmViewModel>();
    final conv = await dmVM.startConversation(
      userId: uid,
      otherUserId: picked.id,
    );
    if (!mounted) return;
    if (conv == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: StitchColors.errorContainer,
          content: Text(
            dmVM.errorMessage ?? 'Gagal membuka percakapan.',
            style: const TextStyle(color: StitchColors.error),
          ),
        ),
      );
      return;
    }

    await _openConversation(conv);
  }

  Future<void> _openConversation(DmConversationModel conv) async {
    final isDesktop = MediaQuery.of(context).size.width >= 600;
    if (isDesktop) {
      setState(() => _selectedConversation = conv);
    } else {
      await Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute(
          settings: const RouteSettings(name: ShellRouteNames.dmChat),
          builder: (_) => DmChatView(conversation: conv),
        ),
      );
      if (mounted && _currentUserId > 0) {
        context
            .read<DmViewModel>()
            .fetchConversations(_currentUserId, silent: true);
      }
    }
  }

  String _formatShortTime(String raw) {
    final dt = DateTime.tryParse(raw);
    if (dt == null) return '';
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Baru';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m';
    if (diff.inHours < 24) return '${diff.inHours}j';
    return '${diff.inDays}h';
  }

  @override
  Widget build(BuildContext context) {
    final dmVM = context.watch<DmViewModel>();
    final isDesktop = MediaQuery.of(context).size.width >= 600;
    final uid = _currentUserId;

    return Scaffold(
      backgroundColor: StitchColors.background,
      appBar: AppBar(
        backgroundColor: StitchColors.surfaceContainerLow,
        foregroundColor: StitchColors.onSurface,
        elevation: 0,
        title: const Text(
          'Pesan Langsung',
          style: TextStyle(fontWeight: FontWeight.w700, fontSize: 18),
        ),
        actions: [
          IconButton(
            tooltip: 'Pesan Baru',
            icon: const Icon(
              Icons.edit_square,
              color: StitchColors.secondaryContainer,
            ),
            onPressed: _openNewMessagePicker,
          ),
        ],
      ),
      body: SafeArea(
        bottom: false,
        child: isDesktop
            ? Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1000),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 340,
                        child: Container(
                          decoration: BoxDecoration(
                            border: Border(
                              right: BorderSide(
                                color: StitchColors.outlineVariant
                                    .withValues(alpha: 0.25),
                              ),
                            ),
                          ),
                          child: _buildConversationList(dmVM, uid, isDesktop),
                        ),
                      ),
                      Expanded(
                        child: _selectedConversation != null
                            ? DmChatView(
                                key: ValueKey<int>(_selectedConversation!.id),
                                conversation: _selectedConversation!,
                                embedded: true,
                                onActivity: () {
                                  if (uid > 0) {
                                    dmVM.fetchConversations(uid, silent: true);
                                  }
                                },
                              )
                            : const Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      Icons.forum_outlined,
                                      size: 54,
                                      color: StitchColors.onSurfaceVariant,
                                    ),
                                    Gap(12),
                                    Text(
                                      'Pilih percakapan atau mulai pesan baru',
                                      style: TextStyle(
                                        color: StitchColors.onSurfaceVariant,
                                        fontSize: 14,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                      ),
                    ],
                  ),
                ),
              )
            : _buildConversationList(dmVM, uid, isDesktop),
      ),
    );
  }

  Widget _buildConversationList(DmViewModel dmVM, int uid, bool isDesktop) {
    if (dmVM.isLoadingConversations && dmVM.conversations.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(
          color: StitchColors.secondaryContainer,
        ),
      );
    }

    if (dmVM.errorMessage != null && dmVM.conversations.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                dmVM.errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: StitchColors.error),
              ),
              const Gap(12),
              ElevatedButton(
                onPressed: () => dmVM.fetchConversations(uid),
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    if (dmVM.conversations.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.chat_bubble_outline_rounded,
                size: 52,
                color: StitchColors.secondaryContainer,
              ),
              const Gap(12),
              const Text(
                'Belum ada percakapan',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: StitchColors.onSurface,
                ),
              ),
              const Gap(6),
              const Text(
                'Mulai obrolan pribadi dengan teman Anda sekarang.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: StitchColors.onSurfaceVariant,
                ),
              ),
              const Gap(16),
              ElevatedButton.icon(
                onPressed: _openNewMessagePicker,
                style: ElevatedButton.styleFrom(
                  backgroundColor: StitchColors.secondaryContainer,
                  foregroundColor: StitchColors.onSecondaryContainer,
                ),
                icon: const Icon(Icons.edit_square, size: 17),
                label: const Text('Pesan Baru'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: StitchColors.secondaryContainer,
      backgroundColor: StitchColors.surfaceContainerHigh,
      onRefresh: () => dmVM.fetchConversations(uid),
      child: ListView.separated(
        padding: EdgeInsets.fromLTRB(
          10,
          10,
          10,
          isDesktop ? 24 : ShellLayoutMetrics.contentBottomPadding(context),
        ),
        itemCount: dmVM.conversations.length,
        separatorBuilder: (_, _) => const Gap(4),
        itemBuilder: (_, idx) {
          final conv = dmVM.conversations[idx];
          final other = conv.otherUser;
          final isSelected = isDesktop && _selectedConversation?.id == conv.id;
          final preview = conv.lastMessage?.body.isNotEmpty == true
              ? conv.lastMessage!.body
              : 'Belum ada pesan';

          return Material(
            color: isSelected
                ? StitchColors.surfaceContainerHigh
                : Colors.transparent,
            borderRadius: BorderRadius.circular(14),
            child: ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
              onTap: () => _openConversation(conv),
              leading: UserAvatar(
                radius: 22,
                imageUrl: other.fullAvatarUrl,
                displayName:
                    other.name.isNotEmpty ? other.name : other.username,
                fontSize: 14,
              ),
              title: Text(
                other.name.isNotEmpty ? other.name : '@${other.username}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight:
                      conv.unreadCount > 0 ? FontWeight.w800 : FontWeight.w600,
                  color: StitchColors.onSurface,
                ),
              ),
              subtitle: Text(
                preview,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight:
                      conv.unreadCount > 0 ? FontWeight.w600 : FontWeight.normal,
                  color: conv.unreadCount > 0
                      ? StitchColors.onSurface
                      : StitchColors.onSurfaceVariant,
                ),
              ),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    _formatShortTime(conv.lastMessageAt),
                    style: const TextStyle(
                      fontSize: 11,
                      color: StitchColors.onSurfaceVariant,
                    ),
                  ),
                  if (conv.unreadCount > 0) ...[
                    const Gap(4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: StitchColors.secondaryContainer,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        conv.unreadCount > 99 ? '99+' : '${conv.unreadCount}',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: StitchColors.onSecondaryContainer,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
