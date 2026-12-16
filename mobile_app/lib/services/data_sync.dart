import 'package:flutter/widgets.dart';

/// App-wide "data changed" signal.
///
/// [ApiService] calls [changed] after EVERY successful write (POST / PUT / DELETE / upload,
/// except /auth/*). Every screen that shows server data mixes in [AutoRefresh], so it re-fetches
/// on its own — the screen that did the action, the list / dashboard underneath it (updated
/// before the user goes back), the bell badge and the notification counts.
class DataSync extends ChangeNotifier {
  DataSync._();
  static final DataSync instance = DataSync._();

  int _revision = 0;
  int get revision => _revision;

  void changed() {
    _revision++;
    notifyListeners();
  }
}

/// The one refresh pattern used by every data screen:
/// - implement [reloadData]: create a NEW future, assign it inside `setState(() { ... })`
///   (block body: an arrow `=> _future = f` returns a Future and setState rejects it), await it;
/// - call [refresh] from pull-to-refresh, retry buttons, filters and after actions;
/// - after any successful write anywhere in the app the screen refreshes by itself
///   (skipped when the screen already refreshed itself right after its own action).
mixin AutoRefresh<W extends StatefulWidget> on State<W> {
  /// Re-fetch from the server (never cached).
  Future<void> reloadData();

  int _generation = 0;

  /// Re-fetch now (pull-to-refresh / retry / filters / after an action).
  Future<void> refresh() {
    _generation++;
    return reloadData();
  }

  void _onDataChanged() {
    final g = _generation;
    // Give the screen that made the change the chance to refresh itself first (no double fetch).
    Future.delayed(const Duration(milliseconds: 250), () {
      if (mounted && g == _generation) refresh();
    });
  }

  @override
  void initState() {
    super.initState();
    DataSync.instance.addListener(_onDataChanged);
  }

  @override
  void dispose() {
    DataSync.instance.removeListener(_onDataChanged);
    super.dispose();
  }
}
