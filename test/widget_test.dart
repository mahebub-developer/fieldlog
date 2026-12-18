import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fieldlog/form.dart';
import 'package:fieldlog/sync.dart';
import 'package:fieldlog/store.dart';

void main() {
  test(
    'failure stays pending, later rows proceed and a fresh queue retries',
    () async {
      final rows = <Visit>[
        {'id': 1},
        {'id': 2},
      ];
      final sent = <int>[];
      bool failing = true;
      SyncQueue build() => SyncQueue(() async => rows.toList(), (v) async {
        final id = v['id'] as int;
        sent.add(id);
        if (failing && id == 1) throw Exception('offline');
      }, (id) async => rows.removeWhere((v) => v['id'] == id));
      await build().flush();
      expect(rows.single['id'], 1);
      failing = false;
      await build().flush();
      await build().flush();
      expect(sent, [1, 2, 1]);
      expect(rows, isEmpty);
    },
  );
  test('overlapping triggers do not send the same visit twice', () async {
    final rows = <Visit>[
      {'id': 1},
    ];
    int calls = 0;
    final queue = SyncQueue(() async => rows.toList(), (v) async {
      calls++;
    }, (id) async => rows.clear());
    await Future.wait([queue.flush(), queue.flush()]);
    expect(calls, 1);
  });
  testWidgets('validation and storage failure preserve the draft', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: VisitForm(
          save: (s, o, n) async {
            throw Exception('full');
          },
        ),
      ),
    );
    await tester.tap(find.text('Save visit'));
    await tester.pump();
    expect(find.textContaining('Enter a shop'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Maple Market');
    await tester.tap(find.text('Follow up'));
    await tester.pump();
    await tester.tap(find.text('Save visit'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not save'), findsOneWidget);
    expect(find.text('Maple Market'), findsOneWidget);
  });
}
