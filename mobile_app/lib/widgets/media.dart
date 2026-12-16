import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import 'skeleton.dart';

/// Image source → provider: http(s) URL (cached) or a local file (demo mode). null when nothing to show.
ImageProvider? mediaImageProvider(String? src) {
  if (src == null || src.isEmpty) return null;
  if (src.startsWith('http://') || src.startsWith('https://')) return CachedNetworkImageProvider(src);
  try {
    final f = File(src);
    if (f.existsSync()) return FileImage(f);
  } catch (_) {}
  return null;
}

/// Image from the API (URL) or a local path, with a shimmer while loading and
/// [fallback] (or a neutral icon) when it is missing or fails to load.
class AppImage extends StatelessWidget {
  final String? src;
  final BoxFit fit;
  final double? width, height;
  final Widget? fallback;
  final BorderRadius? radius;

  const AppImage(this.src, {super.key, this.fit = BoxFit.cover, this.width, this.height, this.fallback, this.radius});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final error = fallback ??
        Container(
          width: width,
          height: height,
          color: cs.surfaceContainerHighest,
          alignment: Alignment.center,
          child: Icon(Icons.broken_image_outlined, color: cs.onSurfaceVariant),
        );
    final s = src;
    Widget child;
    if (s == null || s.isEmpty) {
      child = fallback ?? error;
    } else if (s.startsWith('http://') || s.startsWith('https://')) {
      child = CachedNetworkImage(
        imageUrl: s,
        fit: fit,
        width: width,
        height: height,
        fadeInDuration: const Duration(milliseconds: 250),
        placeholder: (_, __) => Shimmer(child: Container(width: width, height: height, color: cs.surfaceContainerHighest)),
        errorWidget: (_, __, ___) => error,
      );
    } else {
      final f = File(s);
      child = f.existsSync()
          ? Image.file(f, fit: fit, width: width, height: height, errorBuilder: (_, __, ___) => error)
          : error;
    }
    if (radius != null) child = ClipRRect(borderRadius: radius!, child: child);
    return child;
  }
}

/// Full-screen zoomable image viewer.
Future<void> showImageViewer(BuildContext context, String src, {String? title}) {
  return Navigator.push(
    context,
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: title == null ? null : Text(title),
        ),
        body: Center(
          child: InteractiveViewer(
            maxScale: 5,
            child: AppImage(src, fit: BoxFit.contain, fallback: const Icon(Icons.broken_image_outlined, color: Colors.white54, size: 64)),
          ),
        ),
      ),
    ),
  );
}

/// Brand gradient used when there is no cover photo.
const coverFallbackGradient = LinearGradient(
  begin: Alignment.topLeft,
  end: Alignment.bottomRight,
  colors: [AppColors.primary, AppColors.primaryDark, Color(0xFF0B2E6B)],
);
