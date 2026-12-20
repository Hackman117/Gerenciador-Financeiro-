import 'package:drift/native.dart';
import 'package:finamind/data/database.dart';
import 'package:finamind/data/providers.dart';
import 'package:finamind/features/shopping/shopping_list_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  test('lista persiste itens, quantidade, marcação e exclusão', () async {
    await db.saveShoppingItem(name: 'Arroz', quantity: '2 kg');
    final item = (await db.getShoppingItems()).single;
    expect(item.name, 'Arroz');
    expect(item.quantity, '2 kg');
    expect(item.checked, isFalse);

    await db.setShoppingItemChecked(item.id, true);
    expect((await db.getShoppingItems()).single.checked, isTrue);
    await db.deleteShoppingItem(item.id);
    expect(await db.getShoppingItems(), isEmpty);
  });

  test('recusa nome vazio e quantidade vazia', () async {
    await expectLater(db.saveShoppingItem(name: '  '), throwsArgumentError);
    await expectLater(
      db.saveShoppingItem(name: 'Leite', quantity: ' '),
      throwsArgumentError,
    );
    expect(await db.getShoppingItems(), isEmpty);
  });

  testWidgets('adiciona item e marca como comprado na lista', (tester) async {
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(home: ShoppingListScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('shopping_name')), 'Banana');
    await tester.enterText(find.byKey(const ValueKey('shopping_quantity')), '6');
    await tester.tap(find.byKey(const ValueKey('shopping_add')));
    await tester.pumpAndSettle();
    expect(find.text('Banana'), findsOneWidget);
    final item = (await db.getShoppingItems()).single;
    await tester.tap(find.byKey(ValueKey('shopping_check_${item.id}')));
    await tester.pumpAndSettle();
    expect((await db.getShoppingItems()).single.checked, isTrue);
    expect(tester.takeException(), isNull);
  });
}
