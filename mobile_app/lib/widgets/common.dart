import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../theme/app_theme.dart';
import '../utils/ui.dart';
import 'pressable.dart';
import 'skeleton.dart';

export 'app_avatar.dart';
export 'pressable.dart';
export 'skeleton.dart';

// =============================================================
//  STATUS CHIP  (brand tone + icon, readable without colour)
// =============================================================
class StatusChip extends StatelessWidget {
  final String status;
  final bool small;
  const StatusChip(this.status, {super.key, this.small = false});

  @override
  Widget build(BuildContext context) {
    final fg = statusColor(context, status);
    final neutral = statusTone(status) == StatusTone.neutral;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final bg = neutral ? Colors.transparent : fg.withValues(alpha: dark ? 0.16 : 0.12);
    final border = neutral ? Theme.of(context).colorScheme.outline : Colors.transparent;
    final fs = small ? 10.5 : 11.5;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: EdgeInsets.symmetric(horizontal: small ? 8 : 10, vertical: small ? 3 : 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(statusIcon(status), size: fs + 3, color: fg),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              statusLabel(status),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: fg, fontWeight: FontWeight.w700, fontSize: fs, height: 1.2),
            ),
          ),
        ],
      ),
    );
  }
}

/// Small rounded tag. Neutral by default; [color] = a status / attention tone (amber, success),
/// [onGradient] = white on the solid header.
class Pill extends StatelessWidget {
  final String text;
  final IconData? icon;
  final bool onGradient;
  final Color? color;
  const Pill(this.text, {super.key, this.icon, this.onGradient = false, this.color});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final fg = onGradient ? AppColors.white : (color ?? cs.onSurfaceVariant);
    final bg = onGradient
        ? AppColors.white.withValues(alpha: 0.18)
        : color != null
            ? categoryTint(context, color!)
            : cs.surfaceContainer;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
        border: onGradient ? Border.all(color: AppColors.white.withValues(alpha: 0.35)) : null,
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[Icon(icon, size: 14, color: fg), const SizedBox(width: 4)],
        Flexible(
          child: Text(text,
              maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: fg, fontSize: 11.5, fontWeight: FontWeight.w600)),
        ),
      ]),
    );
  }
}

/// Blue verified badge (every coordinator).
class VerifiedBadge extends StatelessWidget {
  final double size;
  const VerifiedBadge({super.key, this.size = 16});

  @override
  Widget build(BuildContext context) => Tooltip(
        message: 'Verified coordinator',
        child: Icon(Icons.verified_rounded, size: size, color: Theme.of(context).colorScheme.primary),
      );
}

/// Small icon + text (meta information on cards).
class IconText extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color? color;
  const IconText(this.icon, this.text, {super.key, this.color});

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.onSurfaceVariant;
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 15, color: c),
      const SizedBox(width: 4),
      Flexible(
        child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, color: c)),
      ),
    ]);
  }
}

// =============================================================
//  HEADER CARD  (the ONLY solid primary-blue block: top header / greeting)
// =============================================================
class HeaderCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final List<String> lines;
  final Widget? leading;
  final Widget? trailing;
  final Widget? bottom;
  final EdgeInsets margin;
  const HeaderCard({
    super.key,
    required this.title,
    this.subtitle,
    this.lines = const [],
    this.leading,
    this.trailing,
    this.bottom,
    this.margin = const EdgeInsets.only(bottom: AppSpace.m),
  });

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final soft = t.onHeader.withValues(alpha: 0.85);
    return Container(
      margin: margin,
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpace.m + 4),
      decoration: BoxDecoration(color: t.header, borderRadius: BorderRadius.circular(AppRadius.card)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: AppSpace.s)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (subtitle != null)
                      Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: soft, fontSize: 12.5)),
                    Text(title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: t.onHeader, fontSize: 19, fontWeight: FontWeight.w700, height: 1.25)),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: AppSpace.s), trailing!],
            ],
          ),
          if (lines.isNotEmpty) const SizedBox(height: AppSpace.xs),
          for (final l in lines)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(l, style: TextStyle(color: soft, fontSize: 13)),
            ),
          if (bottom != null) ...[const SizedBox(height: AppSpace.s), bottom!],
        ],
      ),
    );
  }
}

/// Small rounded square with an icon on a 12% tint of [color] (default primary).
class IconBadge extends StatelessWidget {
  final IconData icon;
  final Color? color;
  final double size;
  const IconBadge(this.icon, {super.key, this.color, this.size = 36});

  @override
  Widget build(BuildContext context) {
    final c = color ?? Theme.of(context).colorScheme.primary;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: categoryTint(context, c), borderRadius: BorderRadius.circular(size * 0.3)),
      child: Icon(icon, color: c, size: size * 0.52),
    );
  }
}

// =============================================================
//  ANIMATED COUNTER + STAT CARD
// =============================================================
class AnimatedCounter extends StatelessWidget {
  final num value;
  final TextStyle? style;
  final String suffix;
  final int decimals;
  const AnimatedCounter(this.value, {super.key, this.style, this.suffix = '', this.decimals = 0});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: const Duration(milliseconds: 1100),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => Text('${v.toStringAsFixed(decimals)}$suffix', maxLines: 1, style: style),
    );
  }
}

/// Small equal stat card: blue icon, big number, short label. No arrows, no colour per card.
/// [attention] = the number needs action → amber.
class StatCard extends StatelessWidget {
  final String label;
  final num value;
  final IconData icon;
  final String suffix;
  final bool attention;
  final VoidCallback? onTap;
  const StatCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.suffix = '',
    this.attention = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Bouncy(
      enabled: onTap != null,
      child: Card(
        margin: EdgeInsets.zero,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.s + 2),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: cs.primary, size: 22),
                const SizedBox(height: AppSpace.xs),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: AnimatedCounter(value,
                      suffix: suffix,
                      style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: attention && value > 0 ? context.tokens.pending : cs.onSurface,
                          height: 1.1)),
                ),
                const SizedBox(height: 2),
                Text(label,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: cs.onSurfaceVariant, fontWeight: FontWeight.w500)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// =============================================================
//  NEEDS ATTENTION  (amber counts, only items with count > 0)
// =============================================================
class AttentionItem {
  final int count;
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  const AttentionItem(this.count, this.label, this.icon, {this.onTap});
}

/// "Needs attention" card: one row per item with count > 0 (amber number, tap → the list).
/// When nothing needs action it shows one small "All caught up" line.
class NeedsAttention extends StatelessWidget {
  final List<AttentionItem> items;
  final String doneMessage;
  const NeedsAttention(this.items, {super.key, this.doneMessage = 'All caught up'});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final shown = items.where((i) => i.count > 0).toList();
    if (shown.isEmpty) {
      return Padding(
        padding: const EdgeInsets.only(bottom: AppSpace.m, left: 4),
        child: Row(children: [
          Icon(Icons.check_circle_outline_rounded, size: 18, color: context.tokens.success),
          const SizedBox(width: AppSpace.xs),
          Expanded(child: Text(doneMessage, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13))),
        ]),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader('Needs attention'),
        Card(
          margin: const EdgeInsets.only(bottom: AppSpace.m),
          child: Column(children: [
            for (var k = 0; k < shown.length; k++) ...[
              if (k > 0) const Divider(indent: AppSpace.m, endIndent: AppSpace.m, height: 1),
              InkWell(
                onTap: shown[k].onTap,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.m, vertical: AppSpace.s),
                  child: Row(children: [
                    Icon(shown[k].icon, size: 20, color: cs.onSurfaceVariant),
                    const SizedBox(width: AppSpace.s),
                    Expanded(
                      child: Text(shown[k].label,
                          maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14)),
                    ),
                    const SizedBox(width: AppSpace.xs),
                    CountBadge(shown[k].count),
                    if (shown[k].onTap != null) Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
                  ]),
                ),
              ),
            ],
          ]),
        ),
      ],
    );
  }
}

/// Amber pill with a number (needs action / unread).
class CountBadge extends StatelessWidget {
  final int count;
  const CountBadge(this.count, {super.key});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Container(
      constraints: const BoxConstraints(minWidth: 26),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: cs.secondary, borderRadius: BorderRadius.circular(AppRadius.pill)),
      child: Text('$count',
          textAlign: TextAlign.center,
          textScaler: TextScaler.noScaling,
          style: TextStyle(color: cs.onSecondary, fontWeight: FontWeight.w700, fontSize: 12.5)),
    );
  }
}

/// Simple list card for "Manage" sections: icon + label + chevron.
class LinkList extends StatelessWidget {
  final List<(IconData, String, VoidCallback)> links;
  const LinkList(this.links, {super.key});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Column(children: [
        for (var k = 0; k < links.length; k++) ...[
          if (k > 0) const Divider(indent: AppSpace.m, endIndent: AppSpace.m, height: 1),
          ListTile(
            leading: Icon(links[k].$1),
            title: Text(links[k].$2, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5)),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: links[k].$3,
          ),
        ],
      ]),
    );
  }
}

/// Two-column grid; rows size to their content (no overflow with large text).
class StatGrid extends StatelessWidget {
  final List<Widget> cards;
  const StatGrid(this.cards, {super.key});

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < cards.length; i += 2) {
      rows.add(Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: cards[i].staggered(i)),
              const SizedBox(width: 12),
              Expanded(child: i + 1 < cards.length ? cards[i + 1].staggered(i + 1) : const SizedBox()),
            ],
          ),
        ),
      ));
    }
    return Column(children: rows);
  }
}

// =============================================================
//  PROGRESS RING / BAR (animated)
// =============================================================
class ProgressRing extends StatelessWidget {
  final int percent;
  final double size;
  final double stroke;
  final String? caption;
  final bool onGradient;
  final Color? color;
  const ProgressRing({
    super.key,
    required this.percent,
    this.size = 96,
    this.stroke = 10,
    this.caption,
    this.onGradient = false,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final track = onGradient ? AppColors.white.withValues(alpha: 0.25) : cs.surfaceContainerHighest;
    final value = color ?? (onGradient ? AppColors.white : cs.primary);
    final textColor = onGradient ? AppColors.white : cs.onSurface;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: percent.clamp(0, 100) / 100),
      duration: const Duration(milliseconds: 1200),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => SizedBox(
        width: size,
        height: size,
        child: CustomPaint(
          painter: _RingPainter(v, track, value, stroke),
          child: Center(
            child: Padding(
              padding: EdgeInsets.all(stroke + 2),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${(v * 100).round()}%',
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(fontSize: size * 0.24, fontWeight: FontWeight.w700, color: textColor)),
                    if (caption != null)
                      Text(caption!,
                          textScaler: TextScaler.noScaling,
                          style: TextStyle(fontSize: size * 0.11, color: textColor.withValues(alpha: 0.75))),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  final double value;
  final Color track;
  final Color color;
  final double stroke;
  _RingPainter(this.value, this.track, this.color, this.stroke);

  @override
  void paint(Canvas canvas, Size size) {
    final r = (Offset.zero & size).deflate(stroke / 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(r, 0, math.pi * 2, false, p..color = track);
    if (value > 0) canvas.drawArc(r, -math.pi / 2, math.pi * 2 * value, false, p..color = color);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value || old.color != color || old.track != track;
}

class ProgressBar extends StatelessWidget {
  final int percent;
  final double height;
  final Color? color;
  const ProgressBar(this.percent, {super.key, this.height = 8, this.color});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: percent.clamp(0, 100) / 100),
      duration: const Duration(milliseconds: 1000),
      curve: Curves.easeOutCubic,
      builder: (_, v, __) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: LinearProgressIndicator(value: v, minHeight: height, color: color),
      ),
    );
  }
}

// =============================================================
//  STATES: empty / error / loading
// =============================================================
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  final String? title;
  final Widget? action;

  /// true = not scrollable (use inside another scroll view)
  final bool inline;
  const EmptyState({
    super.key,
    this.icon = Icons.inbox_outlined,
    required this.message,
    this.title,
    this.action,
    this.inline = false,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final children = [
      Center(
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(color: cs.primary.withValues(alpha: 0.08), shape: BoxShape.circle),
          child: Icon(icon, size: 50, color: cs.primary),
        ).animate().scale(begin: const Offset(0.6, 0.6), duration: 500.ms, curve: Curves.elasticOut).fadeIn(),
      ),
      const SizedBox(height: 18),
      if (title != null)
        Text(title!, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      if (title != null) const SizedBox(height: 6),
      Text(message, textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 13.5, height: 1.45)),
      if (action != null) ...[const SizedBox(height: 18), Center(child: action!)],
    ];
    if (inline) {
      return Padding(padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16), child: Column(children: children));
    }
    return LayoutBuilder(
      builder: (context, c) => ListView(
        physics: const AlwaysScrollableScrollPhysics(), // RefreshIndicator still works
        padding: const EdgeInsets.all(32),
        children: [SizedBox(height: c.maxHeight.isFinite ? c.maxHeight * 0.1 : 40), ...children],
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;
  const ErrorState({super.key, required this.message, required this.onRetry});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(32),
      children: [
        const SizedBox(height: 50),
        Center(
          child: Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(color: cs.error.withValues(alpha: 0.08), shape: BoxShape.circle),
            child: Icon(Icons.cloud_off_rounded, size: 50, color: cs.error),
          ).animate().shake(hz: 3, duration: 500.ms),
        ),
        const SizedBox(height: 18),
        Text('Something went wrong',
            textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        const SizedBox(height: 6),
        Text(message, textAlign: TextAlign.center, style: TextStyle(color: cs.onSurfaceVariant)),
        const SizedBox(height: 18),
        Center(
          child: FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Try again'),
          ),
        ),
      ],
    );
  }
}

/// Shows skeleton / error (with retry) / data for a Future.
class FutureView<T> extends StatelessWidget {
  final Future<T> future;
  final Widget Function(T data) builder;
  final VoidCallback onRetry;
  final Widget? loading;

  /// When the builder returns its own Scaffold, set this so loading/error
  /// states also get a Scaffold with an AppBar (back button).
  final String? scaffoldTitle;
  const FutureView({
    super.key,
    required this.future,
    required this.builder,
    required this.onRetry,
    this.loading,
    this.scaffoldTitle,
  });

  Widget _wrap(Widget w) => scaffoldTitle == null ? w : Scaffold(appBar: AppBar(title: Text(scaffoldTitle!)), body: w);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: future,
      builder: (context, snap) {
        final Widget child;
        final refreshing = snap.connectionState != ConnectionState.done && snap.hasData && !snap.hasError;
        if (snap.connectionState == ConnectionState.done && !snap.hasError || refreshing) {
          // Data (also while re-fetching: the old data stays on screen — no skeleton flash — with a
          // thin progress bar; same widget tree both times, so the scroll position is kept).
          final data = builder(snap.data as T);
          child = KeyedSubtree(
            key: const ValueKey('data'),
            child: scaffoldTitle != null
                ? data
                : Stack(fit: StackFit.passthrough, children: [
                    data,
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: refreshing ? const LinearProgressIndicator(minHeight: 2) : const SizedBox.shrink(),
                    ),
                  ]),
          );
        } else if (snap.connectionState != ConnectionState.done) {
          child = KeyedSubtree(key: const ValueKey('loading'), child: _wrap(loading ?? const ListSkeleton()));
        } else {
          child = KeyedSubtree(
              key: const ValueKey('error'), child: _wrap(ErrorState(message: snap.error.toString(), onRetry: onRetry)));
        }
        return AnimatedSwitcher(duration: const Duration(milliseconds: 300), child: child);
      },
    );
  }
}

// =============================================================
//  LAYOUT HELPERS
// =============================================================
class InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String? value;
  final Color? color;
  const InfoRow(this.icon, this.label, this.value, {super.key, this.color});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final accent = color ?? cs.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 2, right: 2),
            child: Icon(icon, size: 18, color: accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 11.5)),
                const SizedBox(height: 1),
                Text(value == null || value!.isEmpty ? '-' : value!,
                    style: TextStyle(fontWeight: FontWeight.w600, color: cs.onSurface, fontSize: 13.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Section header: title (+ optional icon) and an optional "see all" action.
class SectionHeader extends StatelessWidget {
  final String text;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? trailing;
  const SectionHeader(this.text, {super.key, this.icon, this.actionLabel, this.onAction, this.trailing});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 14, bottom: 10),
      child: Row(
        children: [
          if (icon != null) ...[Icon(icon, size: 20, color: cs.primary), const SizedBox(width: 8)],
          Expanded(
            child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          ),
          if (trailing != null) trailing!,
          if (onAction != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(actionLabel ?? 'See all'),
                const Icon(Icons.chevron_right_rounded, size: 18),
              ]),
            ),
        ],
      ),
    );
  }
}

/// Card that groups form fields under a title.
class FormSection extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;
  const FormSection({super.key, required this.title, required this.icon, required this.children});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: [
              Icon(icon, size: 20, color: cs.primary),
              const SizedBox(width: 8),
              Expanded(child: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
            ]),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// Standard text field used in all forms.
class AppField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData? icon;
  final bool required;
  final bool obscure;
  final int maxLines;
  final int? maxLength;
  final TextInputType? keyboard;
  final String? Function(String?)? validator;
  final String? hint;
  final String? helper;
  final Widget? suffix;
  final TextInputAction? action;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final bool enabled;
  final Iterable<String>? autofill;
  const AppField({
    super.key,
    required this.controller,
    required this.label,
    this.icon,
    this.required = false,
    this.obscure = false,
    this.maxLines = 1,
    this.maxLength,
    this.keyboard,
    this.validator,
    this.hint,
    this.helper,
    this.suffix,
    this.action,
    this.onSubmitted,
    this.onChanged,
    this.enabled = true,
    this.autofill,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: controller,
        obscureText: obscure,
        maxLines: obscure ? 1 : maxLines,
        minLines: maxLines > 1 ? math.min(3, maxLines) : null,
        maxLength: maxLength,
        keyboardType: maxLines > 1 ? TextInputType.multiline : keyboard,
        textInputAction: action ?? (maxLines > 1 ? TextInputAction.newline : TextInputAction.next),
        onFieldSubmitted: onSubmitted,
        onChanged: onChanged,
        enabled: enabled,
        autofillHints: autofill,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        decoration: InputDecoration(
          labelText: required ? '$label *' : label,
          hintText: hint,
          helperText: helper,
          helperMaxLines: 2,
          prefixIcon: icon == null ? null : Icon(icon),
          suffixIcon: suffix,
          alignLabelWithHint: maxLines > 1,
        ),
        validator: validator ?? (required ? (v) => V.required(v, label) : null),
      ),
    );
  }
}

/// Password field with show/hide toggle.
class PasswordField extends StatefulWidget {
  final TextEditingController controller;
  final String label;
  final String? Function(String?)? validator;
  final TextInputAction? action;
  final ValueChanged<String>? onSubmitted;
  final IconData icon;
  const PasswordField({
    super.key,
    required this.controller,
    this.label = 'Password',
    this.validator,
    this.action,
    this.onSubmitted,
    this.icon = Icons.lock_outline_rounded,
  });

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _hide = true;

  @override
  Widget build(BuildContext context) {
    return AppField(
      controller: widget.controller,
      label: widget.label,
      icon: widget.icon,
      required: true,
      obscure: _hide,
      validator: widget.validator ?? V.password,
      action: widget.action,
      onSubmitted: widget.onSubmitted,
      suffix: IconButton(
        tooltip: _hide ? 'Show' : 'Hide',
        icon: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Icon(_hide ? Icons.visibility_outlined : Icons.visibility_off_outlined, key: ValueKey(_hide)),
        ),
        onPressed: () => setState(() => _hide = !_hide),
      ),
    );
  }
}

/// Full-width primary button with loading spinner + bouncy press.
class LoadingButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final bool loading;
  final VoidCallback? onPressed;
  const LoadingButton({super.key, required this.label, this.icon, this.loading = false, this.onPressed});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Bouncy(
      enabled: !loading && onPressed != null,
      child: SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: loading ? null : onPressed,
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: loading
                ? SizedBox(
                    key: const ValueKey('l'),
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: cs.primary))
                : Row(
                    key: const ValueKey('t'),
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 8)],
                      Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// Horizontal scrollable row of choice chips.
class FilterBar extends StatelessWidget {
  final List<String> values;
  final String selected;
  final String Function(String) labelOf;
  final ValueChanged<String> onSelected;
  final EdgeInsets padding;
  const FilterBar({
    super.key,
    required this.values,
    required this.selected,
    required this.labelOf,
    required this.onSelected,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 50,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: padding,
        itemCount: values.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) => ChoiceChip(
          label: Text(labelOf(values[i])),
          selected: selected == values[i],
          onSelected: (_) => onSelected(values[i]),
        ),
      ),
    );
  }
}

/// Rounded search field.
class SearchField extends StatelessWidget {
  final TextEditingController controller;
  final String hint;
  final VoidCallback onSearch;
  final Widget? trailing;
  const SearchField({super.key, required this.controller, required this.hint, required this.onSearch, this.trailing});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.pill),
      borderSide: BorderSide(color: cs.outlineVariant),
    );
    return TextField(
      controller: controller,
      textInputAction: TextInputAction.search,
      onSubmitted: (_) => onSearch(),
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: const Icon(Icons.search_rounded),
        suffixIcon: ValueListenableBuilder<TextEditingValue>(
          valueListenable: controller,
          builder: (_, v, __) => v.text.isEmpty
              ? (trailing ?? const SizedBox.shrink())
              : IconButton(
                  tooltip: 'Delete',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () {
                    controller.clear();
                    onSearch();
                  },
                ),
        ),
        contentPadding: const EdgeInsets.symmetric(vertical: 12),
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(borderSide: BorderSide(color: cs.primary, width: 2)),
      ),
    );
  }
}

/// Plain notice card; the icon is tinted primary (info) or amber ([secondary] = needs attention).
class NoticeCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final bool secondary;
  final VoidCallback? onTap;
  final Widget? action;
  const NoticeCard({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.secondary = false,
    this.onTap,
    this.action,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final accent = secondary ? cs.secondary : cs.primary;
    return Bouncy(
      enabled: onTap != null,
      child: Card(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.s + 2),
            child: Row(
              children: [
                IconBadge(icon, color: accent, size: 40),
                const SizedBox(width: AppSpace.s),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                      if (message != null) ...[
                        const SizedBox(height: 2),
                        Text(message!, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
                      ],
                      if (action != null) ...[const SizedBox(height: 8), action!],
                    ],
                  ),
                ),
                if (onTap != null) Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Banner for accounts that are still `pending` (cannot apply / post).
class PendingBanner extends StatelessWidget {
  final String role;

  /// Coordinator's note when the last request was rejected (the account stays pending).
  final String? note;
  const PendingBanner({super.key, required this.role, this.note});

  @override
  Widget build(BuildContext context) {
    final student = role == 'student';
    final rejected = note != null && note!.isNotEmpty;
    return NoticeCard(
      secondary: true,
      icon: rejected ? Icons.report_gmailerrorred_rounded : Icons.hourglass_top_rounded,
      title: rejected
          ? (student ? 'Your verification was not approved' : 'Your company was not approved')
          : (student ? 'Your account is awaiting verification' : 'Your company is awaiting approval'),
      message: rejected
          ? 'Coordinator note: $note\nUpdate your profile; the coordinator will review it again.'
          : student
              ? 'The coordinator is reviewing your details. Meanwhile you can browse and save internships, '
                  'but you cannot apply yet.'
              : 'The coordinator is reviewing your company. After approval you can post internships.',
    ).animate().fadeIn(duration: 400.ms).slideY(begin: -0.15, curve: Curves.easeOutCubic);
  }
}

/// Title row at the top of a bottom sheet.
class SheetHeader extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData icon;
  final Color? color;
  const SheetHeader({super.key, required this.title, this.subtitle, required this.icon, this.color});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final accent = color ?? cs.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: categoryTint(context, accent), borderRadius: BorderRadius.circular(14)),
            child: Icon(icon, color: accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                if (subtitle != null)
                  Text(subtitle!, maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Opens a scrollable bottom sheet that moves above the keyboard.
Future<T?> showAppSheet<T>(BuildContext context, {required WidgetBuilder builder}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.9),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: builder(ctx),
        ),
      ),
    ),
  );
}

/// Read-only tappable field that looks like an input (date pickers, etc).
class PickerField extends StatelessWidget {
  final String label;
  final String? value;
  final IconData icon;
  final VoidCallback onTap;
  final String? errorText;
  const PickerField({super.key, required this.label, required this.value, required this.icon, required this.onTap, this.errorText});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.input),
        onTap: onTap,
        child: InputDecorator(
          decoration: InputDecoration(
            labelText: label,
            prefixIcon: Icon(icon),
            suffixIcon: const Icon(Icons.arrow_drop_down_rounded),
            errorText: errorText,
          ),
          isEmpty: value == null,
          child: Text(value ?? '', maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
    );
  }
}

/// Animated success dialog (big check that pops in).
Future<void> showSuccess(BuildContext context, {required String title, required String message, String button = 'OK'}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) {
      final cs = Theme.of(ctx).colorScheme;
      return AlertDialog(
        icon: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(color: cs.primary, shape: BoxShape.circle),
          child: Icon(Icons.check_rounded, color: cs.onPrimary, size: 40),
        ).animate().scale(begin: const Offset(0.3, 0.3), duration: 600.ms, curve: Curves.elasticOut),
        title: Text(title, textAlign: TextAlign.center),
        content: Text(message, textAlign: TextAlign.center),
        actionsAlignment: MainAxisAlignment.center,
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: Text(button))],
      );
    },
  );
}
