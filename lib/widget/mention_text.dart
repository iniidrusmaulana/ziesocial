import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:ziesocial/core/app_colors.dart';
import 'package:ziesocial/view/profile_view.dart';

class MentionText extends StatefulWidget {
  final String text;
  final TextStyle? style;
  final TextStyle? mentionStyle;
  final TextAlign textAlign;
  final int? maxLines;
  final TextOverflow overflow;
  final String? prefixText;
  final TextStyle? prefixStyle;
  final void Function(String username)? onMentionTap;

  const MentionText({
    super.key,
    required this.text,
    this.style,
    this.mentionStyle,
    this.textAlign = TextAlign.start,
    this.maxLines,
    this.overflow = TextOverflow.clip,
    this.prefixText,
    this.prefixStyle,
    this.onMentionTap,
  });

  @override
  State<MentionText> createState() => _MentionTextState();
}

class _MentionTextState extends State<MentionText> {
  static final RegExp _mentionRegex = RegExp(r'@([a-zA-Z0-9._]{2,30})');
  final List<TapGestureRecognizer> _recognizers = [];

  @override
  void dispose() {
    _clearRecognizers();
    super.dispose();
  }

  void _clearRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  void _openUsernameProfile(String username) {
    if (widget.onMentionTap != null) {
      widget.onMentionTap!(username);
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProfileView(username: username),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    _clearRecognizers();
    final baseStyle = widget.style ??
        const TextStyle(
          fontSize: 13.5,
          color: StitchColors.onSurface,
          height: 1.4,
        );
    final mStyle = widget.mentionStyle ??
        baseStyle.copyWith(
          color: StitchColors.secondary,
          fontWeight: FontWeight.w600,
        );

    final spans = <InlineSpan>[];
    if (widget.prefixText != null && widget.prefixText!.isNotEmpty) {
      spans.add(
        TextSpan(
          text: widget.prefixText,
          style: widget.prefixStyle ?? baseStyle,
        ),
      );
    }

    int lastEnd = 0;
    for (final match in _mentionRegex.allMatches(widget.text)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(text: widget.text.substring(lastEnd, match.start)));
      }
      final fullToken = match.group(0)!;
      final uname = match.group(1)!.replaceAll(RegExp(r'\.+$'), '');
      final recognizer = TapGestureRecognizer()
        ..onTap = () => _openUsernameProfile(uname);
      _recognizers.add(recognizer);

      spans.add(
        TextSpan(
          text: fullToken,
          style: mStyle,
          recognizer: recognizer,
        ),
      );
      lastEnd = match.end;
    }

    if (lastEnd < widget.text.length) {
      spans.add(TextSpan(text: widget.text.substring(lastEnd)));
    }

    return RichText(
      textAlign: widget.textAlign,
      maxLines: widget.maxLines,
      overflow: widget.overflow,
      text: TextSpan(style: baseStyle, children: spans),
    );
  }
}
