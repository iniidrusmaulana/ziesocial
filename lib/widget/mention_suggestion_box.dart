import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:ziesocial/core/app_colors.dart';
import 'package:ziesocial/core/constants.dart';
import 'package:ziesocial/core/network.dart';
import 'package:ziesocial/widget/user_avatar.dart';

class MentionSuggestionUser {
  final int id;
  final String username;
  final String name;
  final String avatar;
  final bool isMutual;
  final bool isFollowing;

  MentionSuggestionUser({
    required this.id,
    required this.username,
    required this.name,
    required this.avatar,
    this.isMutual = false,
    this.isFollowing = false,
  });

  factory MentionSuggestionUser.fromJson(Map<String, dynamic> json) {
    return MentionSuggestionUser(
      id: int.tryParse(json['id']?.toString() ?? '') ?? 0,
      username: json['username']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      avatar: json['avatar']?.toString() ?? '',
      isMutual: json['is_mutual'] == true || json['is_mutual'] == 1,
      isFollowing: json['is_following'] == true || json['is_following'] == 1,
    );
  }

  String get fullAvatarUrl => ApiConstants.getImageUrl(avatar);
}

class MentionSuggestionBox extends StatefulWidget {
  final TextEditingController controller;
  final int? currentUserId;
  final VoidCallback? onSelected;

  const MentionSuggestionBox({
    super.key,
    required this.controller,
    this.currentUserId,
    this.onSelected,
  });

  static Future<MentionSuggestionUser?> showUserPicker(
    BuildContext context, {
    int? currentUserId,
    String title = 'Sebut Pengguna',
  }) {
    return showModalBottomSheet<MentionSuggestionUser>(
      context: context,
      isScrollControlled: true,
      backgroundColor: StitchColors.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _MentionPickerSheet(
        currentUserId: currentUserId,
        title: title,
      ),
    );
  }

  @override
  State<MentionSuggestionBox> createState() => _MentionSuggestionBoxState();
}

class _MentionSuggestionBoxState extends State<MentionSuggestionBox> {
  final ApiClient _apiClient = ApiClient();
  Timer? _debounce;
  List<MentionSuggestionUser> _suggestions = [];
  bool _isLoading = false;
  int _tokenStart = -1;
  int _tokenEnd = -1;
  String _lastQuery = '';

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTextChanged);
  }

  @override
  void didUpdateWidget(covariant MentionSuggestionBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onTextChanged);
      widget.controller.addListener(_onTextChanged);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    widget.controller.removeListener(_onTextChanged);
    super.dispose();
  }

  void _onTextChanged() {
    final value = widget.controller.value;
    final text = value.text;
    final cursor = value.selection.baseOffset;
    if (cursor < 0 || cursor > text.length) {
      _clear();
      return;
    }

    final beforeCursor = text.substring(0, cursor);
    final match = RegExp(r'(?:^|\s)@([a-zA-Z0-9._]{0,30})$').firstMatch(
      beforeCursor,
    );

    if (match == null) {
      _clear();
      return;
    }

    final query = match.group(1) ?? '';
    final atIndex = beforeCursor.lastIndexOf('@');
    _tokenStart = atIndex;
    _tokenEnd = cursor;

    if (query == _lastQuery && _suggestions.isNotEmpty) return;
    _lastQuery = query;

    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 220), () {
      _fetchSuggestions(query);
    });
  }

  void _clear() {
    if (_suggestions.isEmpty && !_isLoading && _tokenStart == -1) return;
    _debounce?.cancel();
    _tokenStart = -1;
    _tokenEnd = -1;
    _lastQuery = '';
    if (mounted) {
      setState(() {
        _suggestions = [];
        _isLoading = false;
      });
    }
  }

  Future<void> _fetchSuggestions(String query) async {
    if (!mounted) return;
    setState(() => _isLoading = true);
    try {
      final encoded = Uri.encodeQueryComponent(query);
      final uid = widget.currentUserId ?? 0;
      final res = await _apiClient.get(
        '${ApiConstants.mentionSuggest}?q=$encoded&current_user_id=$uid&limit=8',
      );
      if (!mounted || _tokenStart == -1) return;
      final list = (res['data'] is List)
          ? (res['data'] as List)
              .map(
                (e) => MentionSuggestionUser.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
          : <MentionSuggestionUser>[];
      setState(() {
        _suggestions = list;
        _isLoading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _suggestions = [];
          _isLoading = false;
        });
      }
    }
  }

  void _applySuggestion(MentionSuggestionUser user) {
    final text = widget.controller.text;
    if (_tokenStart < 0 || _tokenEnd > text.length || _tokenStart > _tokenEnd) {
      return;
    }
    final replacement = '@${user.username} ';
    final newText = text.replaceRange(_tokenStart, _tokenEnd, replacement);
    final newCursor = _tokenStart + replacement.length;
    widget.controller.value = TextEditingValue(
      text: newText,
      selection: TextSelection.collapsed(offset: newCursor),
    );
    _clear();
    widget.onSelected?.call();
  }

  @override
  Widget build(BuildContext context) {
    if (_tokenStart == -1 || (!_isLoading && _suggestions.isEmpty)) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.only(top: 6, bottom: 6),
      constraints: const BoxConstraints(maxHeight: 220),
      decoration: BoxDecoration(
        color: StitchColors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: StitchColors.outlineVariant.withValues(alpha: 0.35),
        ),
      ),
      child: _isLoading && _suggestions.isEmpty
          ? const Padding(
              padding: EdgeInsets.all(12),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: StitchColors.secondaryContainer,
                  ),
                ),
              ),
            )
          : ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(vertical: 4),
              itemCount: _suggestions.length,
              separatorBuilder: (_, _) => Divider(
                height: 1,
                color: StitchColors.outlineVariant.withValues(alpha: 0.2),
              ),
              itemBuilder: (_, idx) {
                final u = _suggestions[idx];
                return InkWell(
                  onTap: () => _applySuggestion(u),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        UserAvatar(
                          radius: 16,
                          imageUrl: u.fullAvatarUrl,
                          displayName: u.name.isNotEmpty ? u.name : u.username,
                          fontSize: 11,
                        ),
                        const Gap(10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '@${u.username}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: StitchColors.onSurface,
                                ),
                              ),
                              if (u.name.isNotEmpty)
                                Text(
                                  u.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: StitchColors.onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        if (u.isMutual)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2.5,
                            ),
                            decoration: BoxDecoration(
                              color: StitchColors.secondaryContainer
                                  .withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              'Saling mengikuti',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: StitchColors.secondaryContainer,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
  }
}

class _MentionPickerSheet extends StatefulWidget {
  final int? currentUserId;
  final String title;

  const _MentionPickerSheet({
    this.currentUserId,
    required this.title,
  });

  @override
  State<_MentionPickerSheet> createState() => _MentionPickerSheetState();
}

class _MentionPickerSheetState extends State<_MentionPickerSheet> {
  final ApiClient _apiClient = ApiClient();
  final TextEditingController _searchCtrl = TextEditingController();
  Timer? _debounce;
  List<MentionSuggestionUser> _users = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load('');
    _searchCtrl.addListener(() {
      _debounce?.cancel();
      _debounce = Timer(const Duration(milliseconds: 220), () {
        _load(_searchCtrl.text.trim());
      });
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load(String q) async {
    if (mounted) setState(() => _loading = true);
    try {
      final uid = widget.currentUserId ?? 0;
      final res = await _apiClient.get(
        '${ApiConstants.mentionSuggest}?q=${Uri.encodeQueryComponent(q)}&current_user_id=$uid&limit=8',
      );
      final list = (res['data'] is List)
          ? (res['data'] as List)
              .map(
                (e) => MentionSuggestionUser.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList()
          : <MentionSuggestionUser>[];
      if (mounted) {
        setState(() {
          _users = list;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _users = [];
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.62,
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
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      widget.title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: StitchColors.onSurface,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(
                      Icons.close_rounded,
                      color: StitchColors.onSurfaceVariant,
                    ),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: TextField(
                controller: _searchCtrl,
                autofocus: true,
                style: const TextStyle(color: StitchColors.onSurface),
                decoration: InputDecoration(
                  prefixIcon: const Icon(
                    Icons.alternate_email_rounded,
                    color: StitchColors.secondaryContainer,
                  ),
                  hintText: 'Cari username atau nama...',
                  hintStyle: const TextStyle(
                    color: StitchColors.onSurfaceVariant,
                    fontSize: 13,
                  ),
                  filled: true,
                  fillColor: StitchColors.surfaceContainerLow,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: StitchColors.secondaryContainer,
                      ),
                    )
                  : _users.isEmpty
                      ? const Center(
                          child: Text(
                            'Tidak ada pengguna ditemukan.',
                            style: TextStyle(
                              color: StitchColors.onSurfaceVariant,
                            ),
                          ),
                        )
                      : ListView.separated(
                          itemCount: _users.length,
                          separatorBuilder: (_, _) => Divider(
                            height: 1,
                            color: StitchColors.outlineVariant
                                .withValues(alpha: 0.2),
                          ),
                          itemBuilder: (_, idx) {
                            final u = _users[idx];
                            return ListTile(
                              onTap: () => Navigator.pop(context, u),
                              leading: UserAvatar(
                                radius: 20,
                                imageUrl: u.fullAvatarUrl,
                                displayName:
                                    u.name.isNotEmpty ? u.name : u.username,
                                fontSize: 13,
                              ),
                              title: Text(
                                '@${u.username}',
                                style: const TextStyle(
                                  color: StitchColors.onSurface,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                ),
                              ),
                              subtitle: u.name.isNotEmpty
                                  ? Text(
                                      u.name,
                                      style: const TextStyle(
                                        color: StitchColors.onSurfaceVariant,
                                        fontSize: 12,
                                      ),
                                    )
                                  : null,
                              trailing: u.isMutual
                                  ? Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: StitchColors.secondaryContainer
                                            .withValues(alpha: 0.18),
                                        borderRadius:
                                            BorderRadius.circular(999),
                                      ),
                                      child: const Text(
                                        'Saling mengikuti',
                                        style: TextStyle(
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w700,
                                          color:
                                              StitchColors.secondaryContainer,
                                        ),
                                      ),
                                    )
                                  : null,
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}
