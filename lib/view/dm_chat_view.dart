import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import 'package:ziesocial/core/app_colors.dart';
import 'package:ziesocial/model/dm_model.dart';
import 'package:ziesocial/view/profile_view.dart';
import 'package:ziesocial/viewmodel/dm_viewmodel.dart';
import 'package:ziesocial/viewmodel/login_viewmodel.dart';
import 'package:ziesocial/widget/user_avatar.dart';

class DmChatView extends StatefulWidget {
  final DmConversationModel conversation;
  final bool embedded;
  final VoidCallback? onActivity;

  const DmChatView({
    super.key,
    required this.conversation,
    this.embedded = false,
    this.onActivity,
  });

  @override
  State<DmChatView> createState() => _DmChatViewState();
}

class _DmChatViewState extends State<DmChatView> {
  static const int _maxImageBytes = 10 * 1024 * 1024;

  final TextEditingController _textCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();
  final ImagePicker _picker = ImagePicker();

  List<DmMessageModel> _messages = [];
  bool _loading = true;
  bool _loadingOlder = false;
  bool _hasMore = false;
  bool _sending = false;
  String? _error;
  Timer? _pollTimer;

  int get _currentUserId {
    final u = context.read<LoginViewModel>().user;
    return u != null ? (int.tryParse(u.id) ?? 0) : 0;
  }

  @override
  void initState() {
    super.initState();
    _initLoad();
  }

  @override
  void didUpdateWidget(covariant DmChatView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.conversation.id != widget.conversation.id) {
      _pollTimer?.cancel();
      _messages = [];
      _error = null;
      _hasMore = false;
      _initLoad();
    }
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _textCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<void> _initLoad() async {
    final uid = _currentUserId;
    if (uid <= 0) return;

    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    try {
      final dmVM = context.read<DmViewModel>();
      final res = await dmVM.fetchMessages(
        conversationId: widget.conversation.id,
        userId: uid,
      );
      if (!mounted) return;
      setState(() {
        _messages = res.messages;
        _hasMore = res.hasMore;
        _loading = false;
      });
      _scrollToBottom(jump: true);
      await dmVM.markConversationRead(
        conversationId: widget.conversation.id,
        userId: uid,
      );
      widget.onActivity?.call();
      _startPolling();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  void _startPolling() {
    _pollTimer?.cancel();
    _pollTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      _pollNewMessages();
    });
  }

  Future<void> _pollNewMessages() async {
    if (!mounted || _loading) return;
    final uid = _currentUserId;
    if (uid <= 0) return;
    final dmVM = context.read<DmViewModel>();

    try {
      final lastId = _messages.isNotEmpty ? _messages.last.id : 0;
      if (lastId > 0) {
        final res = await dmVM.fetchMessages(
          conversationId: widget.conversation.id,
          userId: uid,
          afterId: lastId,
        );
        if (!mounted) return;
        if (res.messages.isNotEmpty) {
          final existingIds = _messages.map((m) => m.id).toSet();
          final incoming =
              res.messages.where((m) => !existingIds.contains(m.id)).toList();
          if (incoming.isNotEmpty) {
            setState(() => _messages.addAll(incoming));
            _scrollToBottom();
            if (incoming.any((m) => m.senderId != uid)) {
              await dmVM.markConversationRead(
                conversationId: widget.conversation.id,
                userId: uid,
              );
            }
            widget.onActivity?.call();
          }
        }
        // Sync read/unsend status for recent messages
        final syncRes = await dmVM.fetchMessages(
          conversationId: widget.conversation.id,
          userId: uid,
          limit: 30,
        );
        if (!mounted) return;
        final byId = {for (final m in syncRes.messages) m.id: m};
        bool changed = false;
        final updated = _messages.map((m) {
          final fresh = byId[m.id];
          if (fresh != null &&
              (fresh.isRead != m.isRead || fresh.isDeleted != m.isDeleted)) {
            changed = true;
            return fresh;
          }
          return m;
        }).toList();
        if (changed) {
          setState(() => _messages = updated);
        }
      } else {
        final res = await dmVM.fetchMessages(
          conversationId: widget.conversation.id,
          userId: uid,
        );
        if (!mounted) return;
        if (res.messages.isNotEmpty) {
          setState(() => _messages = res.messages);
          _scrollToBottom();
          await dmVM.markConversationRead(
            conversationId: widget.conversation.id,
            userId: uid,
          );
          widget.onActivity?.call();
        }
      }
    } catch (_) {}
  }

  Future<void> _loadOlderMessages() async {
    if (_loadingOlder || !_hasMore || _messages.isEmpty) return;
    final uid = _currentUserId;
    if (uid <= 0) return;

    setState(() => _loadingOlder = true);
    try {
      final dmVM = context.read<DmViewModel>();
      final res = await dmVM.fetchMessages(
        conversationId: widget.conversation.id,
        userId: uid,
        beforeId: _messages.first.id,
      );
      if (!mounted) return;
      final existingIds = _messages.map((m) => m.id).toSet();
      final older =
          res.messages.where((m) => !existingIds.contains(m.id)).toList();
      setState(() {
        _messages = [...older, ..._messages];
        _hasMore = res.hasMore;
        _loadingOlder = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingOlder = false);
    }
  }

  void _scrollToBottom({bool jump = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollCtrl.hasClients) return;
      final target = _scrollCtrl.position.maxScrollExtent;
      if (jump) {
        _scrollCtrl.jumpTo(target);
      } else {
        _scrollCtrl.animateTo(
          target,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendText() async {
    final text = _textCtrl.text.trim();
    if (text.isEmpty || _sending) return;
    if (text.length > 1000) {
      _showSnack('Pesan teks maksimal 1000 karakter.', isError: true);
      return;
    }

    final uid = _currentUserId;
    if (uid <= 0) return;

    setState(() => _sending = true);
    final dmVM = context.read<DmViewModel>();
    final sent = await dmVM.sendMessage(
      conversationId: widget.conversation.id,
      senderId: uid,
      body: text,
    );
    if (!mounted) return;
    setState(() => _sending = false);

    if (sent != null) {
      _textCtrl.clear();
      if (!_messages.any((m) => m.id == sent.id)) {
        setState(() => _messages.add(sent));
      }
      _scrollToBottom();
      widget.onActivity?.call();
    } else {
      _showSnack(dmVM.errorMessage ?? 'Gagal mengirim pesan.', isError: true);
    }
  }

  Future<void> _sendImage() async {
    if (_sending) return;
    final uid = _currentUserId;
    if (uid <= 0) return;

    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (file == null || !mounted) return;

    final size = await file.length();
    if (size > _maxImageBytes) {
      _showSnack('Ukuran gambar DM maksimal 10MB.', isError: true);
      return;
    }

    final name = file.name.isNotEmpty ? file.name : 'dm.jpg';
    final ext = name.contains('.') ? name.split('.').last.toLowerCase() : '';
    if (ext.isNotEmpty &&
        ext != 'jpg' &&
        ext != 'jpeg' &&
        ext != 'png' &&
        ext != 'webp') {
      _showSnack('Format gambar harus JPG, PNG, atau WEBP.', isError: true);
      return;
    }

    final bytes = await file.readAsBytes();
    if (!mounted) return;

    setState(() => _sending = true);
    final dmVM = context.read<DmViewModel>();
    final sent = await dmVM.sendMessage(
      conversationId: widget.conversation.id,
      senderId: uid,
      body: _textCtrl.text.trim(),
      imagePath: file.path,
      imageBytes: bytes,
      imageName: name,
    );
    if (!mounted) return;
    setState(() => _sending = false);

    if (sent != null) {
      _textCtrl.clear();
      if (!_messages.any((m) => m.id == sent.id)) {
        setState(() => _messages.add(sent));
      }
      _scrollToBottom();
      widget.onActivity?.call();
    } else {
      _showSnack(dmVM.errorMessage ?? 'Gagal mengirim gambar.', isError: true);
    }
  }

  Future<void> _confirmUnsend(DmMessageModel msg) async {
    final uid = _currentUserId;
    if (uid <= 0 || msg.senderId != uid || msg.isDeleted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: StitchColors.surfaceContainerHigh,
        title: const Text(
          'Tarik Kembali Pesan',
          style: TextStyle(color: StitchColors.onSurface),
        ),
        content: const Text(
          'Pesan ini akan ditarik untuk semua peserta percakapan.',
          style: TextStyle(color: StitchColors.onSurfaceVariant),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: StitchColors.errorContainer,
              foregroundColor: StitchColors.error,
            ),
            child: const Text('Tarik Kembali'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    final dmVM = context.read<DmViewModel>();
    final ok = await dmVM.unsendMessage(messageId: msg.id, userId: uid);
    if (!mounted) return;
    if (ok) {
      setState(() {
        _messages = _messages
            .map(
              (m) => m.id == msg.id
                  ? m.copyWith(
                      isDeleted: true,
                      body: 'Pesan ditarik',
                      mediaUrl: '',
                    )
                  : m,
            )
            .toList();
      });
      widget.onActivity?.call();
    } else {
      _showSnack(dmVM.errorMessage ?? 'Gagal menarik pesan.', isError: true);
    }
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: isError
            ? StitchColors.errorContainer
            : StitchColors.surfaceContainerHigh,
        content: Text(
          msg,
          style: TextStyle(
            color: isError ? StitchColors.error : StitchColors.onSurface,
          ),
        ),
      ),
    );
  }

  String _formatTime(String raw) {
    final dt = DateTime.tryParse(raw);
    if (dt == null) return '';
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  @override
  Widget build(BuildContext context) {
    final other = widget.conversation.otherUser;
    final uid = _currentUserId;

    final chatContent = Column(
      children: [
        if (widget.embedded)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: StitchColors.surfaceContainerLow,
              border: Border(
                bottom: BorderSide(
                  color: StitchColors.outlineVariant.withValues(alpha: 0.25),
                ),
              ),
            ),
            child: _buildPeerHeader(other),
          ),
        Expanded(child: _buildMessagesBody(uid)),
        _buildInputBar(),
      ],
    );

    if (widget.embedded) {
      return Container(
        color: StitchColors.background,
        child: chatContent,
      );
    }

    return Scaffold(
      backgroundColor: StitchColors.background,
      appBar: AppBar(
        backgroundColor: StitchColors.surfaceContainerLow,
        foregroundColor: StitchColors.onSurface,
        elevation: 0,
        titleSpacing: 0,
        title: _buildPeerHeader(other),
      ),
      body: SafeArea(
        child: chatContent,
      ),
    );
  }

  Widget _buildPeerHeader(dynamic other) {
    return GestureDetector(
      onTap: () {
        if (other.id > 0) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ProfileView(userId: other.id),
            ),
          );
        }
      },
      child: Row(
        children: [
          UserAvatar(
            radius: 18,
            imageUrl: other.fullAvatarUrl,
            displayName: other.name.isNotEmpty ? other.name : other.username,
            fontSize: 13,
          ),
          const Gap(10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  other.name.isNotEmpty ? other.name : '@${other.username}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: StitchColors.onSurface,
                  ),
                ),
                Text(
                  '@${other.username}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12,
                    color: StitchColors.secondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessagesBody(int uid) {
    if (_loading && _messages.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(
          color: StitchColors.secondaryContainer,
        ),
      );
    }

    if (_error != null && _messages.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: StitchColors.error),
              ),
              const Gap(12),
              ElevatedButton(
                onPressed: _initLoad,
                child: const Text('Coba Lagi'),
              ),
            ],
          ),
        ),
      );
    }

    if (_messages.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Belum ada pesan.\nMulai percakapan dengan mengirim sapaan!',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: StitchColors.onSurfaceVariant,
              fontSize: 13.5,
            ),
          ),
        ),
      );
    }

    return ListView.builder(
      controller: _scrollCtrl,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      itemCount: _messages.length + (_hasMore ? 1 : 0),
      itemBuilder: (_, idx) {
        if (_hasMore && idx == 0) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: _loadingOlder
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: StitchColors.secondaryContainer,
                      ),
                    )
                  : TextButton(
                      onPressed: _loadOlderMessages,
                      child: const Text('Muat pesan sebelumnya'),
                    ),
            ),
          );
        }

        final msg = _messages[_hasMore ? idx - 1 : idx];
        final isMine = msg.senderId == uid;

        return Align(
          alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
          child: GestureDetector(
            onLongPress: isMine && !msg.isDeleted
                ? () => _confirmUnsend(msg)
                : null,
            child: Container(
              margin: const EdgeInsets.only(bottom: 8),
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.72,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: msg.isDeleted
                    ? StitchColors.surfaceContainerLow
                    : (isMine
                        ? StitchColors.secondaryContainer.withValues(alpha: 0.22)
                        : StitchColors.surfaceContainerHigh),
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(isMine ? 16 : 4),
                  bottomRight: Radius.circular(isMine ? 4 : 16),
                ),
                border: Border.all(
                  color: isMine && !msg.isDeleted
                      ? StitchColors.secondaryContainer.withValues(alpha: 0.45)
                      : StitchColors.outlineVariant.withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                crossAxisAlignment:
                    isMine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                children: [
                  if (msg.hasImage) ...[
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxHeight: 240,
                          maxWidth: 240,
                        ),
                        child: Image.network(
                          msg.fullMediaUrl,
                          fit: BoxFit.cover,
                          webHtmlElementStrategy:
                              WebHtmlElementStrategy.fallback,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.broken_image_outlined,
                            color: StitchColors.outline,
                          ),
                        ),
                      ),
                    ),
                    if (msg.body.isNotEmpty) const Gap(6),
                  ],
                  if (msg.body.isNotEmpty || msg.isDeleted)
                    Text(
                      msg.isDeleted ? 'Pesan ditarik' : msg.body,
                      style: TextStyle(
                        fontSize: 13.5,
                        fontStyle: msg.isDeleted
                            ? FontStyle.italic
                            : FontStyle.normal,
                        color: msg.isDeleted
                            ? StitchColors.onSurfaceVariant
                            : StitchColors.onSurface,
                        height: 1.35,
                      ),
                    ),
                  const Gap(4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _formatTime(msg.createdAt),
                        style: const TextStyle(
                          fontSize: 10,
                          color: StitchColors.onSurfaceVariant,
                        ),
                      ),
                      if (isMine && !msg.isDeleted) ...[
                        const Gap(4),
                        Icon(
                          msg.isRead
                              ? Icons.done_all_rounded
                              : Icons.done_rounded,
                          size: 13,
                          color: msg.isRead
                              ? StitchColors.secondaryContainer
                              : StitchColors.onSurfaceVariant,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildInputBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
      decoration: BoxDecoration(
        color: StitchColors.surfaceContainer,
        border: Border(
          top: BorderSide(
            color: StitchColors.outlineVariant.withValues(alpha: 0.25),
          ),
        ),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: _sending ? null : _sendImage,
            tooltip: 'Kirim Gambar',
            icon: const Icon(
              Icons.image_outlined,
              color: StitchColors.secondaryContainer,
            ),
          ),
          Expanded(
            child: TextField(
              controller: _textCtrl,
              maxLines: 4,
              minLines: 1,
              maxLength: 1000,
              enabled: !_sending,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _sendText(),
              style: const TextStyle(
                color: StitchColors.onSurface,
                fontSize: 14,
              ),
              decoration: InputDecoration(
                counterText: '',
                hintText: 'Tulis pesan...',
                hintStyle: const TextStyle(
                  color: StitchColors.onSurfaceVariant,
                  fontSize: 13.5,
                ),
                filled: true,
                fillColor: StitchColors.surfaceContainerLow,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(22),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const Gap(6),
          if (_sending)
            const Padding(
              padding: EdgeInsets.all(10),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: StitchColors.secondaryContainer,
                ),
              ),
            )
          else
            IconButton(
              onPressed: _sendText,
              tooltip: 'Kirim',
              icon: const Icon(
                Icons.send_rounded,
                color: StitchColors.secondaryContainer,
              ),
            ),
        ],
      ),
    );
  }
}
