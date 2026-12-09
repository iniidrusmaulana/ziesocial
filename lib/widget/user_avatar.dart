import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:ziesocial/core/app_colors.dart';

class UserAvatar extends StatelessWidget {
  final String? imageUrl;
  final Uint8List? imageBytes;
  final String? displayName;
  final double radius;
  final Color? backgroundColor;
  final double? fontSize;
  final IconData? fallbackIcon;
  final double? fallbackIconSize;
  final Color? fallbackIconColor;
  final String fallbackText;

  const UserAvatar({
    super.key,
    this.imageUrl,
    this.imageBytes,
    this.displayName,
    this.radius = 20,
    this.backgroundColor,
    this.fontSize,
    this.fallbackIcon,
    this.fallbackIconSize,
    this.fallbackIconColor,
    this.fallbackText = '?',
  });

  String _initial() {
    final trimmed = (displayName ?? '').trim();
    if (trimmed.isNotEmpty) {
      return trimmed[0].toUpperCase();
    }
    return fallbackText;
  }

  Widget _buildFallback() {
    if (fallbackIcon != null && (displayName == null || displayName!.trim().isEmpty)) {
      return Center(
        child: Icon(
          fallbackIcon,
          size: fallbackIconSize ?? (radius * 1.15),
          color: fallbackIconColor ?? StitchColors.onSurfaceVariant,
        ),
      );
    }

    return Center(
      child: Text(
        _initial(),
        style: TextStyle(
          fontSize: fontSize ?? (radius * 0.72),
          fontWeight: FontWeight.bold,
          color: StitchColors.onSurface,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final double diameter = radius * 2;
    final String url = (imageUrl ?? '').trim();

    Widget content;
    if (imageBytes != null && imageBytes!.isNotEmpty) {
      content = Image.memory(
        imageBytes!,
        width: diameter,
        height: diameter,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _buildFallback(),
      );
    } else if (url.isNotEmpty) {
      content = Image.network(
        url,
        width: diameter,
        height: diameter,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, loadingProgress) {
          if (loadingProgress == null) return child;
          return _buildFallback();
        },
        errorBuilder: (_, _, _) => _buildFallback(),
      );
    } else {
      content = _buildFallback();
    }

    return Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: backgroundColor ?? StitchColors.surfaceContainerHigh,
      ),
      clipBehavior: Clip.antiAlias,
      child: content,
    );
  }
}
