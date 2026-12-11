import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:provider/provider.dart';
import 'package:ziesocial/core/app_colors.dart';
import 'package:ziesocial/model/highlight_model.dart';
import 'package:ziesocial/model/story_model.dart';
import 'package:ziesocial/viewmodel/highlight_viewmodel.dart';

class HighlightEditorSheet {
  /// Membuat sorotan baru (pilih story dari aktif + arsip, pilih cover, isi nama maks 30 karakter)
  static Future<bool> showCreate(
    BuildContext context, {
    required int userId,
    int? preselectedStoryId,
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: StitchColors.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _CreateOrAddHighlightSheet(
        userId: userId,
        preselectedStoryId: preselectedStoryId,
      ),
    );
    return result == true;
  }

  /// Menambahkan story ke sorotan yang sudah ada atau buat sorotan baru (dari StoryViewerView)
  static Future<bool> showAddStoryPicker(
    BuildContext context, {
    required int userId,
    required StoryModel story,
  }) async {
    final vm = context.read<HighlightViewModel>();
    final existing = await vm.fetchUserHighlights(userId);
    if (!context.mounted) return false;

    final action = await showModalBottomSheet<dynamic>(
      context: context,
      backgroundColor: StitchColors.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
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
                const Text(
                  'Tambahkan ke Sorotan',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: StitchColors.onSurface,
                  ),
                ),
                const Gap(14),
                SizedBox(
                  height: 98,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      GestureDetector(
                        onTap: () => Navigator.pop(ctx, 'new'),
                        child: SizedBox(
                          width: 72,
                          child: Column(
                            children: [
                              Container(
                                width: 62,
                                height: 62,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: StitchColors.surfaceContainerHigh,
                                  border: Border.all(
                                    color: StitchColors.secondaryContainer,
                                    width: 1.5,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.add_rounded,
                                  color: StitchColors.secondaryContainer,
                                  size: 28,
                                ),
                              ),
                              const Gap(6),
                              const Text(
                                'Baru',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: StitchColors.onSurface,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const Gap(10),
                      for (final h in existing) ...[
                        GestureDetector(
                          onTap: () => Navigator.pop(ctx, h),
                          child: SizedBox(
                            width: 72,
                            child: Column(
                              children: [
                                Container(
                                  width: 62,
                                  height: 62,
                                  padding: const EdgeInsets.all(2),
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: StitchColors.outlineVariant,
                                      width: 1.5,
                                    ),
                                  ),
                                  child: ClipOval(
                                    child: h.fullCoverUrl.isNotEmpty
                                        ? Image.network(
                                            h.fullCoverUrl,
                                            fit: BoxFit.cover,
                                            webHtmlElementStrategy:
                                                WebHtmlElementStrategy.fallback,
                                            errorBuilder: (_, _, _) =>
                                                const Icon(
                                              Icons.auto_awesome,
                                              color: StitchColors
                                                  .secondaryContainer,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.auto_awesome,
                                            color:
                                                StitchColors.secondaryContainer,
                                          ),
                                  ),
                                ),
                                const Gap(6),
                                Text(
                                  h.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: StitchColors.onSurface,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const Gap(10),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!context.mounted || action == null) return false;
    if (action == 'new') {
      return showCreate(
        context,
        userId: userId,
        preselectedStoryId: story.id,
      );
    }
    if (action is HighlightModel) {
      return vm.addStoriesToHighlight(
        highlightId: action.id,
        userId: userId,
        storyIds: [story.id],
      );
    }
    return false;
  }

  /// Menambahkan story tambahan ke sorotan yang sudah ada
  static Future<bool> showAddMoreStories(
    BuildContext context, {
    required int userId,
    required HighlightModel highlight,
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: StitchColors.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _CreateOrAddHighlightSheet(
        userId: userId,
        existingHighlight: highlight,
      ),
    );
    return result == true;
  }

  /// Mengedit judul & cover sorotan
  static Future<bool> showEditMeta(
    BuildContext context, {
    required int userId,
    required HighlightModel highlight,
  }) async {
    final titleCtrl = TextEditingController(text: highlight.title);
    String selectedCover = highlight.coverUrl;
    bool saving = false;

    final result = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: StitchColors.surfaceContainer,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (sheetCtx, setSheetState) {
            final bottom = MediaQuery.of(sheetCtx).viewInsets.bottom;
            return Padding(
              padding: EdgeInsets.fromLTRB(20, 14, 20, 20 + bottom),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Container(
                        width: 40,
                        height: 4,
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: StitchColors.outlineVariant,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    const Text(
                      'Edit Sorotan',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: StitchColors.onSurface,
                      ),
                    ),
                    const Gap(14),
                    TextField(
                      controller: titleCtrl,
                      maxLength: 30,
                      enabled: !saving,
                      style: const TextStyle(color: StitchColors.onSurface),
                      decoration: InputDecoration(
                        labelText: 'Nama Sorotan',
                        labelStyle: const TextStyle(
                          color: StitchColors.onSurfaceVariant,
                        ),
                        filled: true,
                        fillColor: StitchColors.surfaceContainerLow,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    if (highlight.items.isNotEmpty) ...[
                      const Gap(10),
                      const Text(
                        'Pilih Cover',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: StitchColors.onSurfaceVariant,
                        ),
                      ),
                      const Gap(8),
                      SizedBox(
                        height: 76,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: highlight.items.length,
                          separatorBuilder: (_, _) => const Gap(8),
                          itemBuilder: (_, i) {
                            final item = highlight.items[i];
                            final isSelected = selectedCover == item.mediaUrl;
                            return GestureDetector(
                              onTap: () => setSheetState(
                                () => selectedCover = item.mediaUrl,
                              ),
                              child: Container(
                                width: 56,
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isSelected
                                        ? StitchColors.secondaryContainer
                                        : StitchColors.outlineVariant,
                                    width: isSelected ? 2.5 : 1,
                                  ),
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: item.isVideo
                                      ? const Center(
                                          child: Icon(
                                            Icons.play_circle_outline,
                                            color: Colors.white,
                                          ),
                                        )
                                      : Image.network(
                                          item.fullMediaUrl,
                                          fit: BoxFit.cover,
                                          webHtmlElementStrategy:
                                              WebHtmlElementStrategy.fallback,
                                        ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                    const Gap(16),
                    ElevatedButton(
                      onPressed: saving
                          ? null
                          : () async {
                              final t = titleCtrl.text.trim();
                              if (t.isEmpty) return;
                              setSheetState(() => saving = true);
                              final vm = context.read<HighlightViewModel>();
                              final ok = await vm.updateHighlight(
                                highlightId: highlight.id,
                                userId: userId,
                                title: t,
                                coverUrl: selectedCover,
                              );
                              if (!sheetCtx.mounted) return;
                              if (ok) {
                                Navigator.pop(sheetCtx, true);
                              } else {
                                setSheetState(() => saving = false);
                              }
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: StitchColors.secondaryContainer,
                        foregroundColor: StitchColors.onSecondaryContainer,
                        minimumSize: const Size.fromHeight(46),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      child: const Text(
                        'Simpan',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    titleCtrl.dispose();
    return result == true;
  }
}

class _CreateOrAddHighlightSheet extends StatefulWidget {
  final int userId;
  final int? preselectedStoryId;
  final HighlightModel? existingHighlight;

  const _CreateOrAddHighlightSheet({
    required this.userId,
    this.preselectedStoryId,
    this.existingHighlight,
  });

  @override
  State<_CreateOrAddHighlightSheet> createState() =>
      _CreateOrAddHighlightSheetState();
}

class _CreateOrAddHighlightSheetState
    extends State<_CreateOrAddHighlightSheet> {
  final TextEditingController _titleCtrl = TextEditingController();
  List<StoryModel> _stories = [];
  final List<int> _selectedIds = [];
  String? _selectedCoverUrl;
  bool _loading = true;
  bool _submitting = false;
  String? _error;

  bool get _isAddMode => widget.existingHighlight != null;

  @override
  void initState() {
    super.initState();
    if (widget.preselectedStoryId != null && widget.preselectedStoryId! > 0) {
      _selectedIds.add(widget.preselectedStoryId!);
    }
    _loadStories();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadStories() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await context
          .read<HighlightViewModel>()
          .fetchSelectableStories(widget.userId);
      if (!mounted) return;
      setState(() {
        _stories = list;
        if (_selectedIds.isNotEmpty) {
          final firstMatch =
              list.where((s) => s.id == _selectedIds.first).toList();
          if (firstMatch.isNotEmpty) {
            _selectedCoverUrl = firstMatch.first.mediaUrl;
          }
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  void _toggleStory(StoryModel story) {
    setState(() {
      if (_selectedIds.contains(story.id)) {
        _selectedIds.remove(story.id);
        if (_selectedCoverUrl == story.mediaUrl) {
          final remaining =
              _stories.where((s) => _selectedIds.contains(s.id)).toList();
          _selectedCoverUrl =
              remaining.isNotEmpty ? remaining.first.mediaUrl : null;
        }
      } else {
        _selectedIds.add(story.id);
        _selectedCoverUrl ??= story.mediaUrl;
      }
    });
  }

  Future<void> _submit() async {
    if (_selectedIds.isEmpty) return;
    if (!_isAddMode && _titleCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: StitchColors.errorContainer,
          content: Text(
            'Judul sorotan wajib diisi.',
            style: TextStyle(color: StitchColors.error),
          ),
        ),
      );
      return;
    }

    setState(() => _submitting = true);
    final vm = context.read<HighlightViewModel>();
    bool ok;
    if (_isAddMode) {
      ok = await vm.addStoriesToHighlight(
        highlightId: widget.existingHighlight!.id,
        userId: widget.userId,
        storyIds: _selectedIds,
      );
    } else {
      final created = await vm.createHighlight(
        userId: widget.userId,
        title: _titleCtrl.text.trim(),
        storyIds: _selectedIds,
        coverUrl: _selectedCoverUrl,
      );
      ok = created != null;
    }

    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
    } else {
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: StitchColors.errorContainer,
          content: Text(
            vm.errorMessage ?? 'Gagal menyimpan sorotan.',
            style: const TextStyle(color: StitchColors.error),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final selectedStories =
        _stories.where((s) => _selectedIds.contains(s.id)).toList();

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SizedBox(
        height: MediaQuery.of(context).size.height * 0.82,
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
                      _isAddMode
                          ? 'Tambah Story ke "${widget.existingHighlight!.title}"'
                          : 'Sorotan Baru',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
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
                    onPressed: () => Navigator.pop(context, false),
                  ),
                ],
              ),
            ),
            if (!_isAddMode)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: TextField(
                  controller: _titleCtrl,
                  maxLength: 30,
                  enabled: !_submitting,
                  style: const TextStyle(color: StitchColors.onSurface),
                  decoration: InputDecoration(
                    hintText: 'Nama sorotan (maks 30 karakter)...',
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
            if (!_isAddMode && selectedStories.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Cover Sorotan (ketuk untuk memilih)',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: StitchColors.onSurfaceVariant,
                      ),
                    ),
                    const Gap(6),
                    SizedBox(
                      height: 54,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: selectedStories.length,
                        separatorBuilder: (_, _) => const Gap(8),
                        itemBuilder: (_, idx) {
                          final st = selectedStories[idx];
                          final isCover = _selectedCoverUrl == st.mediaUrl;
                          return GestureDetector(
                            onTap: () => setState(
                              () => _selectedCoverUrl = st.mediaUrl,
                            ),
                            child: Container(
                              width: 54,
                              height: 54,
                              padding: const EdgeInsets.all(2),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: isCover
                                      ? StitchColors.secondaryContainer
                                      : StitchColors.outlineVariant,
                                  width: isCover ? 2.5 : 1,
                                ),
                              ),
                              child: ClipOval(
                                child: st.isVideo
                                    ? const Icon(
                                        Icons.play_circle_outline,
                                        color: Colors.white,
                                      )
                                    : Image.network(
                                        st.fullMediaUrl,
                                        fit: BoxFit.cover,
                                        webHtmlElementStrategy:
                                            WebHtmlElementStrategy.fallback,
                                      ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Pilih Story (Aktif & Arsip)',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: StitchColors.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    '${_selectedIds.length} dipilih',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: StitchColors.secondaryContainer,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _loading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: StitchColors.secondaryContainer,
                      ),
                    )
                  : _error != null
                      ? Center(
                          child: Text(
                            _error!,
                            style: const TextStyle(color: StitchColors.error),
                          ),
                        )
                      : _stories.isEmpty
                          ? const Center(
                              child: Text(
                                'Belum ada story untuk ditambahkan ke sorotan.',
                                style: TextStyle(
                                  color: StitchColors.onSurfaceVariant,
                                ),
                              ),
                            )
                          : GridView.builder(
                              padding: const EdgeInsets.all(14),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 3,
                                crossAxisSpacing: 8,
                                mainAxisSpacing: 8,
                                childAspectRatio: 9 / 16,
                              ),
                              itemCount: _stories.length,
                              itemBuilder: (_, idx) {
                                final s = _stories[idx];
                                final isPicked = _selectedIds.contains(s.id);
                                return GestureDetector(
                                  onTap: () => _toggleStory(s),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Stack(
                                      fit: StackFit.expand,
                                      children: [
                                        Container(
                                          color: StitchColors
                                              .surfaceContainerLowest,
                                          child: s.isVideo
                                              ? const Center(
                                                  child: Icon(
                                                    Icons
                                                        .play_circle_fill_rounded,
                                                    color: Colors.white,
                                                    size: 32,
                                                  ),
                                                )
                                              : Image.network(
                                                  s.fullMediaUrl,
                                                  fit: BoxFit.cover,
                                                  webHtmlElementStrategy:
                                                      WebHtmlElementStrategy
                                                          .fallback,
                                                ),
                                        ),
                                        if (isPicked)
                                          Container(
                                            color: StitchColors
                                                .secondaryContainer
                                                .withValues(alpha: 0.25),
                                          ),
                                        Positioned(
                                          top: 6,
                                          right: 6,
                                          child: Container(
                                            width: 24,
                                            height: 24,
                                            decoration: BoxDecoration(
                                              shape: BoxShape.circle,
                                              color: isPicked
                                                  ? StitchColors
                                                      .secondaryContainer
                                                  : Colors.black
                                                      .withValues(alpha: 0.55),
                                              border: Border.all(
                                                color: Colors.white,
                                                width: 1.5,
                                              ),
                                            ),
                                            child: isPicked
                                                ? const Icon(
                                                    Icons.check_rounded,
                                                    size: 15,
                                                    color: StitchColors
                                                        .onSecondaryContainer,
                                                  )
                                                : null,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: ElevatedButton(
                onPressed:
                    (_submitting || _selectedIds.isEmpty) ? null : _submit,
                style: ElevatedButton.styleFrom(
                  backgroundColor: StitchColors.secondaryContainer,
                  foregroundColor: StitchColors.onSecondaryContainer,
                  minimumSize: const Size.fromHeight(46),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: _submitting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: StitchColors.onSecondaryContainer,
                        ),
                      )
                    : Text(
                        _isAddMode ? 'Tambahkan' : 'Simpan Sorotan',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
