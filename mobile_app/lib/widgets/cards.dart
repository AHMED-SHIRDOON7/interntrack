import 'package:flutter/material.dart';

import '../models/models.dart';
import '../theme/app_theme.dart';
import '../utils/ui.dart';
import 'common.dart';
import 'media.dart';

/// Rounded square with the category icon: icon tinted with the category colour,
/// background = the same colour at 12%. The ONLY place category colours are used.
/// [heroTag] makes it fly to the internship detail header.
class CategoryIconBox extends StatelessWidget {
  final String icon;
  final String color;
  final double size;
  final Object? heroTag;
  const CategoryIconBox({super.key, required this.icon, required this.color, this.size = 48, this.heroTag});

  @override
  Widget build(BuildContext context) {
    final c = categoryColor(color);
    final box = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: categoryTint(context, c), borderRadius: BorderRadius.circular(size * 0.3)),
      child: Icon(categoryIcon(icon), color: c, size: size * 0.52),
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
                decoration: BoxDecoration(color: categoryTint(context, c), borderRadius: BorderRadius.circular(16)),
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
                            color: cs.surface,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: cs.outlineVariant),
                          ),
                          child: Text('${category.openInternships}',
                              textScaler: TextScaler.noScaling,
                              style: TextStyle(color: cs.onSurfaceVariant, fontSize: 10, fontWeight: FontWeight.w700)),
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
    final days = i.daysLeft;
    final urgent = days != null && days >= 0 && days <= 7;
    return Bouncy(
      child: Card(
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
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
                                color: i.isSaved ? cs.primary : cs.onSurfaceVariant,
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
                          Pill(i.categoryName),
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

/// Card in the "Featured" carousel (plain card, category colour only on the icon).
class FeaturedCard extends StatelessWidget {
  final Internship internship;
  final VoidCallback onTap;
  const FeaturedCard({super.key, required this.internship, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final i = internship;
    return Bouncy(
      child: Card(
        margin: EdgeInsets.zero,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CategoryIconBox(icon: i.categoryIcon, color: i.categoryColor, size: 42, heroTag: 'featured-internship-${i.id}'),
                    const Spacer(),
                    const Pill('Featured', icon: Icons.star_rounded),
                  ],
                ),
                const Spacer(),
                Text(i.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, height: 1.2)),
                const SizedBox(height: 4),
                Text(i.companyName,
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: cs.onSurfaceVariant, fontSize: 12.5)),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Flexible(child: IconText(Icons.place_outlined, i.location)),
                    const SizedBox(width: 12),
                    Flexible(child: IconText(Icons.schedule_rounded, deadlineText(i.daysLeft))),
                  ],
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
