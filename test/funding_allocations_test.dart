import 'package:drift/native.dart';
import 'package:finamind/data/database.dart';
import 'package:flutter_test/flutter_test.dart';

import 'helpers/seed.dart';

void main() {
  late AppDatabase db;

  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() async => db.close());

  Future<String> account() => seedAccount(db);

  Future<String> income(String accountId, int amount, String id) async {
    await seedTx(
      db,
      id: id,
      accountId: accountId,
      type: kIncome,
      amount: amount,
      description: id,
    );
    return id;
  }

  TransactionsCompanion expense(String accountId, int amount) =>
      TransactionsCompanion.insert(
        id: 'expense',
        accountId: accountId,
        type: kExpense,
        amount: amount,
        date: DateTime(2026, 12, 20),
      );

  test('divide um gasto entre duas receitas quando a soma fecha em centavos', () async {
    final accountId = await account();
    await income(accountId, 4000, 'bolsa');
    await income(accountId, 6000, 'salario');

    await db.saveTransactionWithFundingAllocations(
      expense(accountId, 7000),
      id: 'expense',
      allocations: const [
        FundingAllocationInput(incomeTransactionId: 'bolsa', amount: 2500),
        FundingAllocationInput(incomeTransactionId: 'salario', amount: 4500),
      ],
    );

    final rows = await db.watchFundingAllocations('expense').first;
    expect(rows.map((row) => row.amount).toSet(), {2500, 4500});
    expect(rows.fold<int>(0, (sum, row) => sum + row.amount), 7000);
    expect(await db.availableFundingCents('bolsa'), 1500);
    expect(await db.availableFundingCents('salario'), 1500);
    final syncRows = await db.rowsForSync('funding_allocations');
    expect(syncRows.values, hasLength(2));
    expect(syncRows.values.map((row) => row['updated_at']), everyElement(isA<int>()));
  });

  test('rejeita alocação parcial sem salvar transação nem parcela', () async {
    final accountId = await account();
    await income(accountId, 10000, 'bolsa');

    await expectLater(
      db.saveTransactionWithFundingAllocations(
        expense(accountId, 5000),
        id: 'expense',
        allocations: const [
          FundingAllocationInput(incomeTransactionId: 'bolsa', amount: 4000),
        ],
      ),
      throwsArgumentError,
    );

    expect(await db.watchTransactions(type: kExpense).first, isEmpty);
    expect(await db.watchFundingAllocations('expense').first, isEmpty);
  });

  test('não permite atribuir mais que o saldo ainda não alocado da receita', () async {
    final accountId = await account();
    await income(accountId, 10000, 'bolsa');
    await db.saveTransactionWithFundingAllocations(
      expense(accountId, 7000),
      id: 'expense-1',
      allocations: const [
        FundingAllocationInput(incomeTransactionId: 'bolsa', amount: 7000),
      ],
    );

    await expectLater(
      db.saveTransactionWithFundingAllocations(
        TransactionsCompanion.insert(
          id: 'expense-2',
          accountId: accountId,
          type: kExpense,
          amount: 4000,
          date: DateTime(2026, 12, 21),
        ),
        id: 'expense-2',
        allocations: const [
          FundingAllocationInput(incomeTransactionId: 'bolsa', amount: 4000),
        ],
      ),
      throwsArgumentError,
    );

    expect(await db.availableFundingCents('bolsa'), 3000);
    expect(await db.watchTransactions(type: kExpense).first, hasLength(1));
  });

  test('editar o gasto substitui parcelas sem contar as anteriores duas vezes', () async {
    final accountId = await account();
    await income(accountId, 10000, 'bolsa');
    await db.saveTransactionWithFundingAllocations(
      expense(accountId, 5000),
      id: 'expense',
      allocations: const [
        FundingAllocationInput(incomeTransactionId: 'bolsa', amount: 5000),
      ],
    );

    await db.saveTransactionWithFundingAllocations(
      expense(accountId, 7000),
      id: 'expense',
      allocations: const [
        FundingAllocationInput(incomeTransactionId: 'bolsa', amount: 7000),
      ],
    );

    expect((await db.watchFundingAllocations('expense').first).single.amount, 7000);
    expect(await db.availableFundingCents('bolsa'), 3000);
  });

  test('permite gasto sem origem declarada e recupera entradas disponíveis', () async {
    final accountId = await account();
    await income(accountId, 9000, 'renda');
    await db.upsertTransaction(expense(accountId, 3000), id: 'expense');

    expect(await db.watchFundingAllocations('expense').first, isEmpty);
    expect((await db.watchIncomeSources().first).map((row) => row.id), ['renda']);
    expect(await db.availableFundingCents('renda'), 9000);
  });

  test('não aceita despesa ou transferência como origem de recursos', () async {
    final accountId = await account();
    await seedTx(db, id: 'despesa', accountId: accountId, type: kExpense, amount: 5000);

    await expectLater(
      db.saveTransactionWithFundingAllocations(
        expense(accountId, 5000),
        id: 'expense',
        allocations: const [
          FundingAllocationInput(incomeTransactionId: 'despesa', amount: 5000),
        ],
      ),
      throwsArgumentError,
    );
  });

  test('não deixa excluir uma receita ainda ligada a um gasto', () async {
    final accountId = await account();
    await income(accountId, 5000, 'bolsa');
    await db.saveTransactionWithFundingAllocations(
      expense(accountId, 5000),
      id: 'expense',
      allocations: const [
        FundingAllocationInput(incomeTransactionId: 'bolsa', amount: 5000),
      ],
    );

    await expectLater(db.softDelete('transactions', 'bolsa'), throwsArgumentError);
    expect((await db.watchIncomeSources().first).single.id, 'bolsa');
  });

  test('excluir uma despesa libera a origem e restaurar mantém o vínculo', () async {
    final accountId = await account();
    await income(accountId, 5000, 'bolsa');
    await db.saveTransactionWithFundingAllocations(
      expense(accountId, 5000),
      id: 'expense',
      allocations: const [
        FundingAllocationInput(incomeTransactionId: 'bolsa', amount: 5000),
      ],
    );

    await db.softDelete('transactions', 'expense');
    expect(await db.availableFundingCents('bolsa'), 5000);
    await db.restoreRow('transactions', 'expense');
    expect(await db.availableFundingCents('bolsa'), 0);
    expect((await db.watchFundingAllocations('expense').first).single.amount, 5000);
  });

  test('relatório separa gasto por receita e gasto sem origem', () async {
    final accountId = await account();
    await income(accountId, 6000, 'bolsa');
    await income(accountId, 4000, 'salario');
    await db.saveTransactionWithFundingAllocations(
      expense(accountId, 4000),
      id: 'expense-atribuida',
      allocations: const [
        FundingAllocationInput(incomeTransactionId: 'bolsa', amount: 1500),
        FundingAllocationInput(incomeTransactionId: 'salario', amount: 2500),
      ],
    );
    await db.upsertTransaction(
      TransactionsCompanion.insert(
        id: 'expense-sem-origem',
        accountId: accountId,
        type: kExpense,
        amount: 1000,
        date: DateTime(2026, 12, 20),
      ),
      id: 'expense-sem-origem',
    );

    final breakdown = await db.fundingBreakdown(
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 31, 23, 59, 59, 999),
    );

    expect(breakdown.map((row) => (row.incomeTransactionId, row.amount)), [
      ('salario', 2500),
      ('bolsa', 1500),
    ]);
    expect(
      await db.unallocatedExpenseCents(
        from: DateTime(2026, 12, 1),
        to: DateTime(2026, 12, 31, 23, 59, 59, 999),
      ),
      1000,
    );
  });
}
