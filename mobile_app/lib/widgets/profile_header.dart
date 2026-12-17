import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../theme/app_theme.dart';
import '../utils/ui.dart';
import 'common.dart';
import 'media.dart';

/// Facebook-style profile header (all 3 roles, own and public views):
/// full-width cover photo (gradient fallback) with "Change cover", a large circular
/// avatar overlapping the cover's bottom-left with a camera badge, then name,
/// subtitle and role / status badges. Back + action buttons float on the cover.
class ProfileHeader extends StatelessWidget {
  final String name;
  final String? subtitle;
  final String? photo;
  final String? coverPhoto;
  final String role;
  final String? status;

  /// Own profile: shows the camera badge and "Change cover".
  final VoidCallback? onChangePhoto;
  final VoidCallback? onChangeCover;

  /// Icon instead of initials when there is no photo (e.g. business for companies).
  final IconData? avatarIcon;

  /// Buttons shown on the cover's top-right (e.g. edit, menu).
  final List<Widget> actions;

  /// Shown right of the avatar, below the cover (e.g. "Edit profile").
  final Widget? trailing;

  /// Extra badges after role + status.
  final List<Widget> badges;

  /// Blue verified badge after the name (coordinators).
  final bool verified;

  static const double coverHeight = 190;
  static const double avatarSize = 120;

  const ProfileHeader({
    super.key,
    required this.name,
    required this.role,
    this.subtitle,
    this.photo,
    this.coverPhoto,
    this.status,
    this.onChangePhoto,
    this.onChangeCover,
    this.avatarIcon,
    this.actions = const [],
    this.trailing,
    this.badges = const [],
    this.verified = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final top = MediaQuery.paddingOf(context).top;
    final coverH = coverHeight + top;
    final canPop = Navigator.of(context).canPop();
    const ring = 5.0;

    Widget circleButton(IconData icon, String tip, VoidCallback onTap) => Material(
          color: Colors.black.withValues(alpha: 0.35),
          shape: const CircleBorder(),
          child: IconButton(tooltip: tip, onPressed: onTap, icon: Icon(icon, color: Colors.white, size: 21)),
        );

    final cover = GestureDetector(
      onTap: coverPhoto != null ? () => showImageViewer(context, coverPhoto!, title: 'Cover photo') : null,
      child: SizedBox(
        height: coverH,
        width: double.infinity,
        child: Stack(
          fit: StackFit.expand,
          children: [
            coverPhoto == null ? const _CoverFallback() : AppImage(coverPhoto, fallback: const _CoverFallback()),
            // top shade so back / action buttons stay readable on any photo
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.center,
                  colors: [Color(0x66000000), Color(0x00000000)],
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final avatar = Container(
      padding: const EdgeInsets.all(ring),
      decoration: BoxDecoration(color: cs.surface, shape: BoxShape.circle, boxShadow: softShadow(context, strength: 1.5)),
      child: AppAvatar(
        name: name,
        photo: photo,
        size: AvatarSize.xxl,
        icon: photo == null ? avatarIcon : null,
        onTap: onChangePhoto ?? (photo != null ? () => showImageViewer(context, photo!, title: name) : null),
      ),
    ).animate().scale(begin: const Offset(0.85, 0.85), duration: 450.ms, curve: Curves.easeOutBack).fadeIn();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            cover,
            // back + actions
            Positioned(
              top: top + 6,
              left: 8,
              right: 8,
              child: Row(children: [
                if (canPop) circleButton(Icons.arrow_back_rounded, 'Back', () => Navigator.maybePop(context)),
                const Spacer(),
                ...actions.map((a) => Padding(padding: const EdgeInsets.only(left: 6), child: a)),
              ]),
            ),
            if (onChangeCover != null)
              Positioned(
                right: 12,
                bottom: 12,
                child: FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.black.withValues(alpha: 0.45),
                    foregroundColor: Colors.white,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                  onPressed: onChangeCover,
                  icon: const Icon(Icons.photo_camera_outlined, size: 18),
                  label: Text(coverPhoto == null ? 'Add cover' : 'Change cover'),
                ),
              ),
            // avatar overlapping the cover's bottom-left
            Positioned(
              left: 16,
              top: coverH - avatarSize / 2 - ring,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  avatar,
                  if (onChangePhoto != null)
                    Positioned(
                      right: 6,
                      bottom: 6,
                      child: Material(
                        color: cs.secondary,
                        shape: CircleBorder(side: BorderSide(color: cs.surface, width: 3)),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: onChangePhoto,
                          child: Padding(
                            padding: const EdgeInsets.all(8),
                            child: Icon(Icons.photo_camera_rounded, size: 18, color: cs.onSecondary),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        // space for the lower half of the avatar; trailing sits right of it
        SizedBox(
          height: avatarSize / 2 + ring + 8,
          child: Row(children: [
            const SizedBox(width: 16 + avatarSize + ring * 2 + 8),
            Expanded(child: Align(alignment: Alignment.centerRight, child: trailing ?? const SizedBox.shrink())),
            const SizedBox(width: 16),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text.rich(
                TextSpan(children: [
                  TextSpan(text: name),
                  if (verified) ...[
                    const TextSpan(text: ' '),
                    const WidgetSpan(alignment: PlaceholderAlignment.middle, child: VerifiedBadge(size: 22)),
                  ],
                ]),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w700, height: 1.2),
              ),
              if (subtitle != null && subtitle!.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: cs.onSurfaceVariant)),
              ],
              const SizedBox(height: 10),
              Wrap(spacing: 6, runSpacing: 6, children: [
                Pill(roleLabel(role), icon: roleIcon(role), color: cs.primary),
                if (status != null) StatusChip(status!),
                ...badges,
              ]),
            ],
          ).animate().fadeIn(duration: 350.ms).slideY(begin: 0.1, curve: Curves.easeOutCubic),
        ),
      ],
    );
  }
}

class _CoverFallback extends StatelessWidget {
  const _CoverFallback();

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(gradient: coverFallbackGradient),
      child: Stack(children: [
        Positioned(right: -40, top: -30, child: _circle(180, 0.10)),
        Positioned(left: -30, bottom: -60, child: _circle(160, 0.08)),
        Positioned(right: 90, bottom: 20, child: _circle(60, 0.10)),
      ]),
    );
  }

  Widget _circle(double s, double a) =>
      Container(width: s, height: s, decoration: BoxDecoration(shape: BoxShape.circle, color: Colors.white.withValues(alpha: a)));
}

/// Titled card used by the profile sections.
class ProfileSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;
  final Widget? trailing;
  const ProfileSection({super.key, required this.title, required this.icon, required this.children, this.trailing});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(icon, size: 19, color: cs.primary),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
              if (trailing != null) trailing!,
            ]),
            const SizedBox(height: 8),
            ...children,
          ],
        ),
      ),
    );
  }
}
