import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:finamind/data/database.dart';
import 'package:finamind/data/sync.dart' show syncTables;
import 'package:flutter_test/flutter_test.dart';

import 'helpers/seed.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() async => db.close());

  test(
    'cria fontes nomeadas reutilizáveis e impede nomes ativos duplicados',
    () async {
      final salary = await db.createIncomeSource('  Salário  ');
      await db.createIncomeSource('Bolsa Família');

      expect(salary.name, 'Salário');
      expect((await db.watchFundingSources().first).map((row) => row.name), [
        'Bolsa Família',
        'Salário',
      ]);
      await expectLater(
        db.createIncomeSource('salário'),
        throwsA(isA<ArgumentError>()),
      );
    },
  );

  test(
    'vincula vários recebimentos à mesma fonte e agrega valor recebido',
    () async {
      final accountId = await seedAccount(db);
      final salary = await db.createIncomeSource('Salário');
      await db.saveTransactionWithFundingAllocations(
        TransactionsCompanion.insert(
          id: 'salario-dezembro',
          accountId: accountId,
          type: kIncome,
          amount: 500000,
          date: DateTime(2026, 12, 5),
          description: const Value('Pagamento mensal'),
          incomeSourceId: Value(salary.id),
        ),
        id: 'salario-dezembro',
      );
      await db.saveTransactionWithFundingAllocations(
        TransactionsCompanion.insert(
          id: 'salario-novembro',
          accountId: accountId,
          type: kIncome,
          amount: 500000,
          date: DateTime(2026, 11, 5),
          description: const Value('Pagamento mensal'),
          incomeSourceId: Value(salary.id),
        ),
        id: 'salario-novembro',
      );
      await db.saveTransactionWithFundingAllocations(
        TransactionsCompanion.insert(
          id: 'aluguel',
          accountId: accountId,
          type: kExpense,
          amount: 1250,
          date: DateTime(2026, 12, 10),
        ),
        id: 'aluguel',
        allocations: const [
          FundingAllocationInput(
            incomeTransactionId: 'salario-dezembro',
            amount: 1250,
          ),
        ],
      );

      final summaries = await db.incomeSourceSummary(
        from: DateTime(2026, 11),
        to: DateTime(2026, 12, 31, 23, 59, 59),
      );
      expect(summaries, [
        (
          sourceId: salary.id,
          label: 'Salário',
          received: 1000000,
          attributed: 1250,
        ),
      ]);
      expect(
        (await db.watchTransactions().first)
            .where((tx) => tx.type == kIncome)
            .every((tx) => tx.incomeSourceId == salary.id),
        isTrue,
      );

      final syncRow = (await db.rowsForSync(
        'transactions',
      ))['salario-dezembro'];
      expect(syncRow?['income_source_id'], salary.id);
      expect(
        syncTables.indexOf('income_sources'),
        lessThan(syncTables.indexOf('transactions')),
      );
    },
  );

  test(
    'não permite fonte em despesa nem referência a fonte inexistente',
    () async {
      final accountId = await seedAccount(db);
      final source = await db.createIncomeSource('Bolsa Família');

      await expectLater(
        db.saveTransactionWithFundingAllocations(
          TransactionsCompanion.insert(
            id: 'gasto-invalido',
            accountId: accountId,
            type: kExpense,
            amount: 1000,
            date: DateTime(2026, 12, 20),
            incomeSourceId: Value(source.id),
          ),
          id: 'gasto-invalido',
        ),
        throwsA(isA<ArgumentError>()),
      );
      await expectLater(
        db.saveTransactionWithFundingAllocations(
          TransactionsCompanion.insert(
            id: 'receita-invalida',
            accountId: accountId,
            type: kIncome,
            amount: 1000,
            date: DateTime(2026, 12, 20),
            incomeSourceId: const Value('missing'),
          ),
          id: 'receita-invalida',
        ),
        throwsA(isA<ArgumentError>()),
      );
      expect(await db.watchTransactions().first, isEmpty);
    },
  );

  test(
    'não exclui fonte usada e permite remover fonte sem recebimentos',
    () async {
      final accountId = await seedAccount(db);
      final benefit = await db.createIncomeSource('Benefício');
      final unused = await db.createIncomeSource('Temporária');
      await db.saveTransactionWithFundingAllocations(
        TransactionsCompanion.insert(
          id: 'beneficio',
          accountId: accountId,
          type: kIncome,
          amount: 60000,
          date: DateTime(2026, 12, 5),
          incomeSourceId: Value(benefit.id),
        ),
        id: 'beneficio',
      );

      await expectLater(
        db.softDelete('income_sources', benefit.id),
        throwsArgumentError,
      );
      await db.softDelete('income_sources', unused.id);
      expect((await db.watchFundingSources().first).map((row) => row.id), [
        benefit.id,
      ]);
    },
  );
}
