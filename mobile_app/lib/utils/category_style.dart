import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Category icon keys (stored in categories.icon) → Material icons.
/// The coordinator's category icon picker shows exactly these keys.
const Map<String, IconData> categoryIcons = {
  'computer': Icons.computer_rounded,
  'account_balance': Icons.account_balance_rounded,
  'local_hospital': Icons.local_hospital_rounded,
  'engineering': Icons.engineering_rounded,
  'cell_tower': Icons.cell_tower_rounded,
  'volunteer_activism': Icons.volunteer_activism_rounded,
  'campaign': Icons.campaign_rounded,
  'school': Icons.school_rounded,
  'work': Icons.work_rounded,
  'design_services': Icons.design_services_rounded,
  'agriculture': Icons.agriculture_rounded,
  'gavel': Icons.gavel_rounded,
  'science': Icons.science_rounded,
  'storefront': Icons.storefront_rounded,
  'local_shipping': Icons.local_shipping_rounded,
  'hotel': Icons.hotel_rounded,
};

IconData categoryIcon(String? key) => categoryIcons[key] ?? Icons.work_rounded;

Color categoryColor(String? hex) => CategoryPalette.parse(hex);

/// Soft tinted background for a category accent, readable in light & dark mode.
Color categoryTint(BuildContext context, Color c, [double light = 0.12, double dark = 0.22]) =>
    c.withValues(alpha: Theme.of(context).brightness == Brightness.dark ? dark : light);
