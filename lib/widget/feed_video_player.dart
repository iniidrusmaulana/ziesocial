import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:video_player/video_player.dart';
import 'package:visibility_detector/visibility_detector.dart';
import 'package:ziesocial/core/app_colors.dart';

class ActiveVideoCoordinator {
  ActiveVideoCoordinator._();

  static final ValueNotifier<String?> activePlayerId =
      ValueNotifier<String?>(null);

  static void claim(String id) {
    if (activePlayerId.value != id) {
      activePlayerId.value = id;
    }
  }

  static void release(String id) {
    if (activePlayerId.value == id) {
      activePlayerId.value = null;
    }
  }
}

class FeedVideoPlayer extends StatefulWidget {
  final String playerId;
  final String videoUrl;
  final bool isActiveSlide;
  final bool autoPlayOnVisible;
  final VoidCallback? onDoubleTap;
  final ValueChanged<Duration>? onDurationLoaded;

  const FeedVideoPlayer({
    super.key,
    required this.playerId,
    required this.videoUrl,
    this.isActiveSlide = true,
    this.autoPlayOnVisible = true,
    this.onDoubleTap,
    this.onDurationLoaded,
  });

  @override
  State<FeedVideoPlayer> createState() => _FeedVideoPlayerState();
}

class _FeedVideoPlayerState extends State<FeedVideoPlayer> {
  VideoPlayerController? _controller;
  bool _isInitialized = false;
  bool _hasError = false;
  bool _isMuted = true;
  bool _userPaused = false;
  bool _isVisible = false;

  @override
  void initState() {
    super.initState();
    ActiveVideoCoordinator.activePlayerId.addListener(_onCoordinatorChanged);
    _initController();
  }

  @override
  void didUpdateWidget(covariant FeedVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.videoUrl != widget.videoUrl) {
      _disposeController();
      _initController();
      return;
    }

    if (oldWidget.isActiveSlide != widget.isActiveSlide) {
      if (!widget.isActiveSlide) {
        _pausePlayback();
        ActiveVideoCoordinator.release(widget.playerId);
      } else if (_isVisible && widget.autoPlayOnVisible && !_userPaused) {
        _startPlayback();
      }
    }
  }

  Future<void> _initController() async {
    if (!mounted) return;
    setState(() {
      _isInitialized = false;
      _hasError = false;
    });

    final uri = Uri.tryParse(widget.videoUrl);
    if (uri == null || widget.videoUrl.isEmpty) {
      if (mounted) setState(() => _hasError = true);
      return;
    }

    final controller = VideoPlayerController.networkUrl(uri);
    _controller = controller;

    try {
      await controller.initialize();
      await controller.setLooping(true);
      await controller.setVolume(_isMuted ? 0.0 : 1.0);
      if (!mounted || _controller != controller) {
        await controller.dispose();
        return;
      }

      setState(() {
        _isInitialized = true;
        _hasError = false;
      });

      final dur = controller.value.duration;
      if (dur > Duration.zero) {
        widget.onDurationLoaded?.call(dur);
      }

      if (widget.isActiveSlide &&
          widget.autoPlayOnVisible &&
          _isVisible &&
          !_userPaused) {
        _startPlayback();
      }
    } catch (_) {
      if (mounted && _controller == controller) {
        setState(() {
          _hasError = true;
          _isInitialized = false;
        });
      }
    }
  }

  void _onCoordinatorChanged() {
    if (!mounted) return;
    final activeId = ActiveVideoCoordinator.activePlayerId.value;
    if (activeId != widget.playerId &&
        (_controller?.value.isPlaying ?? false)) {
      _pausePlayback();
    }
  }

  void _startPlayback() {
    final ctrl = _controller;
    if (ctrl == null || !_isInitialized || !mounted) return;
    ActiveVideoCoordinator.claim(widget.playerId);
    ctrl.play();
    if (mounted) setState(() {});
  }

  void _pausePlayback() {
    final ctrl = _controller;
    if (ctrl == null || !_isInitialized) return;
    if (ctrl.value.isPlaying) {
      ctrl.pause();
      if (mounted) setState(() {});
    }
  }

  void _togglePlayPause() {
    final ctrl = _controller;
    if (ctrl == null || !_isInitialized) return;
    if (ctrl.value.isPlaying) {
      _userPaused = true;
      _pausePlayback();
      ActiveVideoCoordinator.release(widget.playerId);
    } else {
      _userPaused = false;
      _startPlayback();
    }
  }

  void _toggleMute() {
    final ctrl = _controller;
    if (ctrl == null || !_isInitialized) return;
    setState(() {
      _isMuted = !_isMuted;
    });
    ctrl.setVolume(_isMuted ? 0.0 : 1.0);
  }

  void _disposeController() {
    ActiveVideoCoordinator.release(widget.playerId);
    final ctrl = _controller;
    _controller = null;
    ctrl?.dispose();
  }

  @override
  void dispose() {
    ActiveVideoCoordinator.activePlayerId.removeListener(_onCoordinatorChanged);
    _disposeController();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _controller;
    final isPlaying = _isInitialized && (ctrl?.value.isPlaying ?? false);

    return VisibilityDetector(
      key: Key('vis_${widget.playerId}'),
      onVisibilityChanged: (info) {
        if (!mounted) return;
        final visibleNow = info.visibleFraction >= 0.6;
        final hiddenNow = info.visibleFraction < 0.35;

        if (visibleNow && !_isVisible) {
          _isVisible = true;
          if (widget.isActiveSlide &&
              widget.autoPlayOnVisible &&
              !_userPaused &&
              _isInitialized) {
            _startPlayback();
          }
        } else if (hiddenNow && _isVisible) {
          _isVisible = false;
          _pausePlayback();
          ActiveVideoCoordinator.release(widget.playerId);
        }
      },
      child: GestureDetector(
        onTap: _isInitialized ? _togglePlayPause : null,
        onDoubleTap: widget.onDoubleTap,
        child: Container(
          width: double.infinity,
          height: 360,
          color: StitchColors.surfaceContainerLowest,
          child: Stack(
            alignment: Alignment.center,
            children: [
              if (_hasError)
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        size: 44,
                        color: StitchColors.error,
                      ),
                      const Gap(8),
                      const Text(
                        'Gagal memutar video',
                        style: TextStyle(
                          color: StitchColors.onSurface,
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                      const Gap(10),
                      ElevatedButton.icon(
                        onPressed: () {
                          _disposeController();
                          _initController();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: StitchColors.secondaryContainer,
                          foregroundColor: StitchColors.onSecondaryContainer,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 8,
                          ),
                        ),
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text('Coba Lagi'),
                      ),
                    ],
                  ),
                )
              else if (!_isInitialized || ctrl == null)
                const CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color: StitchColors.secondaryContainer,
                )
              else ...[
                SizedBox.expand(
                  child: FittedBox(
                    fit: BoxFit.cover,
                    clipBehavior: Clip.hardEdge,
                    child: SizedBox(
                      width: ctrl.value.size.width > 0
                          ? ctrl.value.size.width
                          : 360,
                      height: ctrl.value.size.height > 0
                          ? ctrl.value.size.height
                          : 360,
                      child: VideoPlayer(ctrl),
                    ),
                  ),
                ),
                if (!isPlaying)
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.black.withValues(alpha: 0.6),
                    ),
                    child: const Icon(
                      Icons.play_arrow_rounded,
                      size: 36,
                      color: Colors.white,
                    ),
                  ),
                Positioned(
                  bottom: 12,
                  right: 12,
                  child: GestureDetector(
                    onTap: _toggleMute,
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.black.withValues(alpha: 0.65),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.18),
                        ),
                      ),
                      child: Icon(
                        _isMuted
                            ? Icons.volume_off_rounded
                            : Icons.volume_up_rounded,
                        size: 18,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
