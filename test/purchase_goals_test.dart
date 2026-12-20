import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:finamind/data/database.dart';
import 'package:finamind/data/providers.dart';
import 'package:finamind/features/goals/goals_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('meta de compra mantém tipo compra após reabrir stream', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await db.upsertGoal(
      GoalsCompanion.insert(
        id: 'buy-phone',
        name: 'Comprar celular',
        targetAmount: 150000,
        goalType: const Value('purchase'),
      ),
      id: 'buy-phone',
    );
    final goals = await db.select(db.goals).get();
    expect(goals, hasLength(1));
    final goal = goals.single;
    expect(goal.goalType, 'purchase');
    expect(goal.targetAmount, 150000);
    expect(goal.savedAmount, 0);
  });

  testWidgets('cria meta de compra pela tela de Metas', (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    Future<void> flush() async {
      for (var i = 0; i < 12; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: GoalsScreen()),
      ),
    );
    await flush();
    await tester.tap(find.byType(FloatingActionButton));
    await flush();
    await tester.tap(find.text('Compra').last);
    await flush();
    expect(find.text('O que quer comprar?'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('goal_name')), 'Geladeira');
    await tester.enterText(find.byType(TextField).last, '250000');
    await tester.tap(find.text('Criar meta'));
    await flush();

    final goals = await db.select(db.goals).get();
    expect(goals, hasLength(1));
    final goal = goals.single;
    expect(goal.goalType, 'purchase');
    expect(goal.name, 'Geladeira');
    expect(goal.targetAmount, greaterThan(0));
    expect(tester.takeException(), isNull);
  }, timeout: const Timeout(Duration(seconds: 90)));
}
