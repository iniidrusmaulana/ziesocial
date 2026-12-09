import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/material.dart';

class StoryVideoPlayer extends StatefulWidget {
  final String videoUrl;
  final bool isPaused;
  final bool muted;

  const StoryVideoPlayer({
    super.key,
    required this.videoUrl,
    this.isPaused = false,
    this.muted = false,
  });

  @override
  State<StoryVideoPlayer> createState() => _StoryVideoPlayerState();
}

class _StoryVideoPlayerState extends State<StoryVideoPlayer> {
  JSObject? _videoElement;

  @override
  void didUpdateWidget(covariant StoryVideoPlayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    final el = _videoElement;
    if (el == null) return;

    if (oldWidget.videoUrl != widget.videoUrl) {
      el.setProperty('src'.toJS, widget.videoUrl.toJS);
      el.callMethod('load'.toJS);
      if (!widget.isPaused) {
        _safePlay(el);
      }
    }

    if (oldWidget.muted != widget.muted) {
      el.setProperty('muted'.toJS, widget.muted.toJS);
    }

    if (oldWidget.isPaused != widget.isPaused) {
      if (widget.isPaused) {
        el.callMethod('pause'.toJS);
      } else {
        _safePlay(el);
      }
    }
  }

  void _safePlay(JSObject el) {
    try {
      el.callMethod('play'.toJS);
    } catch (_) {}
  }

  @override
  void dispose() {
    try {
      _videoElement?.callMethod('pause'.toJS);
    } catch (_) {}
    _videoElement = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: HtmlElementView.fromTagName(
        key: ValueKey<String>(widget.videoUrl),
        tagName: 'video',
        onElementCreated: (Object element) {
          final el = element as JSObject;
          _videoElement = el;
          el.setProperty('src'.toJS, widget.videoUrl.toJS);
          el.setProperty('autoplay'.toJS, (!widget.isPaused).toJS);
          el.setProperty('loop'.toJS, true.toJS);
          el.setProperty('muted'.toJS, widget.muted.toJS);
          el.setProperty('playsInline'.toJS, true.toJS);

          final style = el.getProperty('style'.toJS) as JSObject?;
          if (style != null) {
            style.setProperty('width'.toJS, '100%'.toJS);
            style.setProperty('height'.toJS, '100%'.toJS);
            style.setProperty('objectFit'.toJS, 'cover'.toJS);
            style.setProperty('backgroundColor'.toJS, '#000'.toJS);
          }

          if (!widget.isPaused) {
            _safePlay(el);
          }
        },
      ),
    );
  }
}
