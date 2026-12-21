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
  late DemoDatabase demo;
  late ProviderContainer container;

  setUp(() {
    primary = AppDatabase.forTesting(NativeDatabase.memory());
    demo = DemoDatabase.forTesting(NativeDatabase.memory());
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

  test(
    'restaura modo demonstração após reiniciar somente quando foi selecionado',
    () async {
      await DemoData.load(demo);

      expect(await restoreActiveDatabase(primary, demo), isNull);

      await primary.setSetting(activeDatabaseSelectionKey, 'demo');
      expect(await restoreActiveDatabase(primary, demo), same(demo));

      await primary.setSetting(activeDatabaseSelectionKey, 'real');
      expect(await restoreActiveDatabase(primary, demo), isNull);
    },
  );

  test('carrega consultas independentes do Panorama em concorrência', () async {
    final concurrentDb = _ConcurrentDashboardDatabase();
    addTearDown(concurrentDb.close);

    await loadDashboardData(concurrentDb);

    expect(concurrentDb.peakConcurrentReads, greaterThan(1));
  });
}

class _ConcurrentDashboardDatabase extends AppDatabase {
  _ConcurrentDashboardDatabase() : super.forTesting(NativeDatabase.memory());

  var _activeReads = 0;
  var peakConcurrentReads = 0;

  Future<T> _read<T>(T result) async {
    _activeReads++;
    if (_activeReads > peakConcurrentReads) {
      peakConcurrentReads = _activeReads;
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
    _activeReads--;
    return result;
  }

  @override
  Future<int> totalBalance() => _read(0);

  @override
  Future<int> sumByType(
    String type, {
    required DateTime from,
    required DateTime to,
  }) => _read(0);

  @override
  Future<List<({String categoryId, int amount})>> categoryBreakdown(
    String type, {
    DateTime? from,
    DateTime? to,
  }) => _read([]);

  @override
  Future<List<Category>> getCategories() => _read([]);

  @override
  Future<List<({String month, int income, int expense})>> monthlySummary(
    int months,
  ) => _read([]);

  @override
  Stream<List<Tx>> watchTransactions({
    DateTime? from,
    DateTime? to,
    String? type,
    String? accountId,
    String? categoryId,
    String? search,
    int limit = 500,
  }) => Stream.fromFuture(_read([]));

  @override
  Future<List<Account>> getAccounts() => _read([]);

  @override
  Future<int> maxAmountByType(String type, {DateTime? from, DateTime? to}) =>
      _read(0);

  @override
  Future<({int expense, int income, int savings})> monthlyGoals() =>
      _read((expense: 0, income: 0, savings: 0));

  @override
  Stream<List<Budget>> watchBudgets(String month) =>
      Stream.fromFuture(_read([]));

  @override
  Future<List<RecurringRule>> upcomingRecurring({int days = 30}) => _read([]);

  @override
  Future<int> projectedDeltaUntil({required DateTime until}) => _read(0);

  @override
  Stream<List<Goal>> watchGoals() => Stream.fromFuture(_read([]));
}
