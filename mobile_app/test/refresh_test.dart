// Regression tests for the app-wide refresh pattern (FutureView + AutoRefresh + DataSync):
// after an action the current screen and the screens underneath must show the new server data.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:internship_tracker/services/data_sync.dart';
import 'package:internship_tracker/widgets/common.dart';

int serverItems = 1; // fake server state

class _ListPage extends StatefulWidget {
  const _ListPage();
  @override
  State<_ListPage> createState() => _ListPageState();
}

class _ListPageState extends State<_ListPage> with AutoRefresh {
  late Future<List<String>> _future = _fetch();
  int fetches = 0;

  Future<List<String>> _fetch() {
    fetches++;
    return Future.delayed(const Duration(milliseconds: 120), () => [for (var i = 0; i < serverItems; i++) 'item$i']);
  }

  @override
  Future<void> reloadData() async {
    final f = _fetch();
    setState(() {
      _future = f;
    });
    await f;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        floatingActionButton: FloatingActionButton(onPressed: () {
          serverItems++; // the "create" action succeeded …
          refresh(); // … and the screen refreshes itself
        }),
        body: RefreshIndicator(
          onRefresh: refresh,
          child: FutureView<List<String>>(
            future: _future,
            onRetry: refresh,
            builder: (l) => ListView(children: [for (final s in l) ListTile(title: Text(s))]),
          ),
        ),
      );
}

Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 10; i++) {
    await t.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  setUp(() => serverItems = 1);

  testWidgets('own action: the screen shows the new data without navigation', (t) async {
    await t.pumpWidget(const MaterialApp(home: _ListPage()));
    await settle(t);
    expect(find.text('item0'), findsOneWidget);
    await t.tap(find.byType(FloatingActionButton));
    await settle(t);
    expect(find.text('item1'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('a write anywhere (DataSync) refreshes the screens underneath once', (t) async {
    await t.pumpWidget(const MaterialApp(home: _ListPage()));
    await settle(t);
    final state = t.state<_ListPageState>(find.byType(_ListPage));
    final before = state.fetches;
    serverItems = 3; // e.g. approved on a detail screen pushed on top
    DataSync.instance.changed();
    await settle(t);
    expect(find.text('item2'), findsOneWidget);
    expect(state.fetches, before + 1);
  });

  testWidgets('own refresh right after the write is not doubled by DataSync', (t) async {
    await t.pumpWidget(const MaterialApp(home: _ListPage()));
    await settle(t);
    final state = t.state<_ListPageState>(find.byType(_ListPage));
    final before = state.fetches;
    serverItems = 2;
    DataSync.instance.changed();
    state.refresh();
    await settle(t);
    expect(find.text('item1'), findsOneWidget);
    expect(state.fetches, before + 1);
  });
}
