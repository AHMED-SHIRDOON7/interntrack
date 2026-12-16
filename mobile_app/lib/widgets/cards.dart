import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/ui.dart';
import 'common.dart';
import 'media.dart';

/// Rounded square with the category icon on a tinted background.
/// [heroTag] makes it fly to the internship detail header.
class CategoryIconBox extends StatelessWidget {
  final String icon;
  final String color;
  final double size;
  final Object? heroTag;
  final bool solid;
  const CategoryIconBox({super.key, required this.icon, required this.color, this.size = 48, this.heroTag, this.solid = false});

  @override
  Widget build(BuildContext context) {
    final c = categoryColor(color);
    final box = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: solid ? c : categoryTint(context, c, 0.14, 0.25),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: Icon(categoryIcon(icon), color: solid ? Colors.white : c, size: size * 0.52),
    );
    if (heroTag == null) return box;
    return Hero(tag: heroTag!, child: Material(type: MaterialType.transparency, child: box));
  }
}

/// Company logo (image) or initials on a neutral background.
class CompanyLogo extends StatelessWidget {
  final String name;
  final String? logo;
  final double size;
  const CompanyLogo({super.key, required this.name, this.logo, this.size = 44});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final initials = Text(
      initialsOf(name),
      textScaler: TextScaler.noScaling,
      style: TextStyle(fontWeight: FontWeight.w700, color: cs.primary, fontSize: size * 0.34),
    );
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(size * 0.28),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: logo == null ? initials : AppImage(logo, width: size, height: size, fallback: Center(child: initials)),
    );
  }
}

/// Category grid tile (home): coloured icon + name + count.
class CategoryTile extends StatelessWidget {
  final Category category;
  final VoidCallback onTap;
  const CategoryTile({super.key, required this.category, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final c = categoryColor(category.color);
    return Bouncy(
      scale: 0.92,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: BoxDecoration(
                  color: categoryTint(context, c, 0.14, 0.24),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Center(child: Icon(categoryIcon(category.icon), color: c, size: 27)),
                    if (category.openInternships > 0)
                      Positioned(
                        right: -4,
                        top: -4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                          decoration: BoxDecoration(
                            color: c,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: cs.surface, width: 1.5),
                          ),
                          child: Text('${category.openInternships}',
                              textScaler: TextScaler.noScaling,
                              style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.w700)),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _short(category.name),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: cs.onSurface),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// "Information Technology" → "IT", "Finance & Banking" → "Finance" (keeps grid tidy)
  static String _short(String n) {
    if (n == 'Information Technology') return 'IT';
    return n.split(RegExp(r'\s*[&/]\s*|\s+')).first;
  }
}

/// Vacancy card (lists). Hero on the category icon, save toggle, info chips.
class InternshipCard extends StatelessWidget {
  final Internship internship;
  final VoidCallback onTap;
  final VoidCallback? onToggleSave;
  final bool showMyStatus;
  final String heroPrefix;

  /// Shown top-right instead of the save button (e.g. the company's ⋮ menu).
  final Widget? trailing;

  /// Extra chips (e.g. status / featured on the company's list).
  final List<Widget> extraChips;
  const InternshipCard({
    super.key,
    required this.internship,
    required this.onTap,
    this.onToggleSave,
    this.showMyStatus = true,
    this.heroPrefix = 'list',
    this.trailing,
    this.extraChips = const [],
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final i = internship;
    final c = categoryColor(i.categoryColor);
    final days = i.daysLeft;
    final urgent = days != null && days >= 0 && days <= 7;
    return Bouncy(
      child: Card(
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              // category accent strip
              Positioned(left: 0, top: 0, bottom: 0, child: Container(width: 4, color: c)),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CategoryIconBox(icon: i.categoryIcon, color: i.categoryColor, heroTag: '$heroPrefix-internship-${i.id}'),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(i.title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, height: 1.25)),
                              const SizedBox(height: 2),
                              Text(i.companyName,
                                  maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
                            ],
                          ),
                        ),
                        if (onToggleSave != null)
                          IconButton(
                            tooltip: i.isSaved ? 'Remove from saved' : 'Save',
                            visualDensity: VisualDensity.compact,
                            onPressed: onToggleSave,
                            icon: AnimatedSwitcher(
                              duration: const Duration(milliseconds: 250),
                              transitionBuilder: (w, a) => ScaleTransition(scale: a, child: w),
                              child: Icon(
                                i.isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
                                key: ValueKey(i.isSaved),
                                color: i.isSaved ? cs.secondary : cs.onSurfaceVariant,
                              ),
                            ),
                          ),
                        if (trailing != null) trailing!,
                      ],
                    ),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          Pill(i.categoryName, color: c),
                          Pill(i.location, icon: Icons.place_outlined),
                          Pill(workTypeLabel(i.workType), icon: workTypeIcon(i.workType)),
                          if (showMyStatus && i.myApplicationStatus != null) StatusChip(i.myApplicationStatus!, small: true),
                          ...extraChips,
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: IconText(
                              Icons.schedule_rounded,
                              i.isOpen ? deadlineText(days) : statusLabel(i.status),
                              color: (i.isExpired || !i.isOpen) ? cs.error : (urgent ? cs.secondary : null),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(child: IconText(Icons.group_outlined, '${i.applicants} ${i.applicants == 1 ? 'applicant' : 'applicants'}')),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Big card in the "Featured" carousel (category colour gradient).
class FeaturedCard extends StatelessWidget {
  final Internship internship;
  final VoidCallback onTap;
  const FeaturedCard({super.key, required this.internship, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final i = internship;
    final c = categoryColor(i.categoryColor);
    final dark = Color.alphaBlend(Colors.black.withValues(alpha: 0.35), c);
    return Bouncy(
      child: Material(
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [c, dark]),
          ),
          child: InkWell(
            onTap: onTap,
            child: Stack(
              children: [
                Positioned(
                  right: -24,
                  bottom: -24,
                  child: Icon(categoryIcon(i.categoryIcon), size: 130, color: Colors.white.withValues(alpha: 0.12)),
                ),
                Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Hero(
                            tag: 'featured-internship-${i.id}',
                            child: Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.22),
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Icon(categoryIcon(i.categoryIcon), color: Colors.white, size: 22),
                            ),
                          ),
                          const Spacer(),
                          const Pill('Featured', icon: Icons.star_rounded, onGradient: true),
                        ],
                      ),
                      const Spacer(),
                      Text(i.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.w700, height: 1.2)),
                      const SizedBox(height: 4),
                      Text(i.companyName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.88), fontSize: 12.5)),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Flexible(child: Pill(i.location, icon: Icons.place_outlined, onGradient: true)),
                          const SizedBox(width: 6),
                          Flexible(child: Pill(deadlineText(i.daysLeft), icon: Icons.schedule_rounded, onGradient: true)),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Dots page indicator (animated width).
class PageDots extends StatelessWidget {
  final int count;
  final int index;
  const PageDots({super.key, required this.count, required this.index});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var k = 0; k < count; k++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            width: k == index ? 22 : 7,
            height: 7,
            decoration: BoxDecoration(
              color: k == index ? cs.primary : cs.outline,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
          ),
      ],
    );
  }
}
