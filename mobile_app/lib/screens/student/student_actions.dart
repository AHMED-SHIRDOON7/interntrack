import 'package:flutter/material.dart';

import '../../models/models.dart';
import '../../services/repository.dart';
import '../../utils/ui.dart';
import 'internship_detail_screen.dart';

/// Shared student actions used by several screens.
class StudentActions {
  StudentActions._();

  /// Saves / un-saves. Returns the new isSaved value, or null on error.
  static Future<bool?> toggleSave(BuildContext context, Internship i) async {
    final ok = await runAction(context, () => i.isSaved ? Repo.unsave(i.id) : Repo.save(i.id));
    return ok ? !i.isSaved : null;
  }

  /// Opens the detail page (Hero from [heroPrefix]). Returns true when something changed.
  static Future<bool> openDetail(BuildContext context, Internship i, {String heroPrefix = 'list'}) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => InternshipDetailScreen(initial: i, heroTag: '$heroPrefix-internship-${i.id}')),
    );
    return changed ?? false;
  }
}
