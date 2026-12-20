import 'package:drift/native.dart';
import 'package:finamind/data/database.dart';
import 'package:finamind/data/demo_data.dart';
import 'package:finamind/data/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/seed.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase primary;
  late AppDatabase demo;
  late ProviderContainer container;

  setUp(() {
    primary = AppDatabase.forTesting(NativeDatabase.memory());
    demo = AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [
        primaryDatabaseProvider.overrideWithValue(primary),
        demoDatabaseProvider.overrideWithValue(demo),
      ],
    );
  });

  tearDown(() async {
    container.dispose();
    await primary.close();
    await demo.close();
  });

  test(
    'alternar para demonstração mantém o perfil financeiro intacto',
    () async {
      await seedAccount(primary, id: 'real', name: 'Minha conta');

      expect(container.read(databaseProvider), same(primary));
      await DemoData.load(demo);
      container.read(activeDatabaseProvider.notifier).state = demo;

      expect(container.read(databaseProvider), same(demo));
      expect((await primary.getAccounts()).single.name, 'Minha conta');
      expect(await DemoData.isLoaded(demo), isTrue);

      container.read(activeDatabaseProvider.notifier).state = null;
      expect(container.read(databaseProvider), same(primary));
      expect((await primary.getAccounts()).single.name, 'Minha conta');
    },
  );

  test('restaura modo demonstração após reiniciar somente quando foi selecionado', () async {
    await DemoData.load(demo);

    expect(await restoreActiveDatabase(primary, demo), isNull);

    await primary.setSetting(activeDatabaseSelectionKey, 'demo');
    expect(await restoreActiveDatabase(primary, demo), same(demo));

    await primary.setSetting(activeDatabaseSelectionKey, 'real');
    expect(await restoreActiveDatabase(primary, demo), isNull);
  });
}
