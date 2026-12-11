import 'package:flutter/material.dart';
import 'package:ziesocial/core/app_colors.dart';

class StoryVideoPlayer extends StatelessWidget {
  final String videoUrl;
  final bool isPaused;
  final bool muted;
  final bool loop;
  final ValueChanged<Duration>? onDurationLoaded;
  final VoidCallback? onEnded;

  const StoryVideoPlayer({
    super.key,
    required this.videoUrl,
    this.isPaused = false,
    this.muted = false,
    this.loop = true,
    this.onDurationLoaded,
    this.onEnded,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      color: StitchColors.surfaceContainerLowest,
      alignment: Alignment.center,
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.videocam_rounded,
            size: 48,
            color: StitchColors.secondaryContainer,
          ),
          SizedBox(height: 8),
          Text(
            'Video Story',
            style: TextStyle(
              color: StitchColors.onSurfaceVariant,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}
