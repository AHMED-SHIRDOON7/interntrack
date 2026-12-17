import 'package:flutter/material.dart';

import '../utils/ui.dart';
import 'media.dart';
import '../theme/app_theme.dart';

enum AvatarSize { s, m, l, xl, xxl }

/// Circular avatar: photo (network URL or local file path in mock mode) or initials.
/// [inverted] = white background + primary text (for use on gradients).
class AppAvatar extends StatelessWidget {
  final String name;
  final String? photo;
  final AvatarSize size;
  final bool inverted;
  final VoidCallback? onTap;
  final IconData? icon;
  final Color? color;

  const AppAvatar({
    super.key,
    required this.name,
    this.photo,
    this.size = AvatarSize.m,
    this.inverted = false,
    this.onTap,
    this.icon,
    this.color,
  });

  double get diameter => switch (size) {
        AvatarSize.s => 34,
        AvatarSize.m => 44,
        AvatarSize.l => 72,
        AvatarSize.xl => 96,
        AvatarSize.xxl => 120,
      };

  ImageProvider? get _image => mediaImageProvider(photo);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final accent = color ?? cs.primary;
    final bg = inverted ? AppColors.white : accent;
    final fg = inverted ? accent : AppColors.white;
    final d = diameter;
    final img = _image;
    final child = Container(
      width: d,
      height: d,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        shape: BoxShape.circle,

        border: inverted ? Border.all(color: AppColors.white.withValues(alpha: 0.6), width: 3) : null,
      ),
      child: icon != null
              ? Icon(icon, color: fg, size: d * 0.5)
              : FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Padding(
                    padding: EdgeInsets.all(d * 0.12),
                    child: Text(
                      initialsOf(name),
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: d * 0.36, letterSpacing: 0.5),
                    ),
                  ),
                ),
    );
    final avatar = img == null
        ? child
        : Stack(alignment: Alignment.center, children: [
            child,
            ClipOval(
              child: Image(
                image: img,
                width: inverted ? d - 6 : d,
                height: inverted ? d - 6 : d,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                frameBuilder: (_, w, frame, sync) =>
                    sync ? w : AnimatedOpacity(opacity: frame == null ? 0 : 1, duration: const Duration(milliseconds: 250), child: w),
                errorBuilder: (_, __, ___) => const SizedBox.shrink(),
              ),
            ),
          ]);
    if (onTap == null) return avatar;
    return Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(customBorder: const CircleBorder(), onTap: onTap, child: avatar),
    );
  }
}
