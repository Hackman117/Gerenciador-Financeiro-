import 'dart:typed_data';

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

  TransactionsCompanion expense(String accountId) =>
      TransactionsCompanion.insert(
        id: 'expense',
        accountId: accountId,
        type: kExpense,
        amount: 1250,
        date: DateTime(2026, 12, 20),
        description: const Value('Compra com recibo'),
      );

  test(
    'anexo local acompanha gravação, substituição e remoção da despesa',
    () async {
      final accountId = await seedAccount(db);
      final original = ReceiptAttachmentInput(
        imageBytes: Uint8List.fromList([1, 2, 3]),
        mimeType: 'image/jpeg',
      );

      await db.saveTransactionWithFundingAllocations(
        expense(accountId),
        id: 'expense',
        receiptAttachment: original,
      );

      var attachment = await db.watchReceiptAttachment('expense').first;
      expect(attachment?.imageBytes, original.imageBytes);
      expect(attachment?.mimeType, 'image/jpeg');

      final replacement = ReceiptAttachmentInput(
        imageBytes: Uint8List.fromList([9, 8]),
        mimeType: 'image/png',
      );
      await db.saveTransactionWithFundingAllocations(
        expense(accountId),
        id: 'expense',
        receiptAttachment: replacement,
      );
      attachment = await db.watchReceiptAttachment('expense').first;
      expect(attachment?.imageBytes, replacement.imageBytes);
      expect(attachment?.mimeType, 'image/png');

      await db.saveTransactionWithFundingAllocations(
        expense(accountId),
        id: 'expense',
        removeReceiptAttachment: true,
      );
      expect(await db.watchReceiptAttachment('expense').first, isNull);
      expect(await db.watchTransactions(type: kExpense).first, hasLength(1));
    },
  );

  test('imagem vazia ou maior que 8 MB rejeita a transação inteira', () async {
    final accountId = await seedAccount(db);
    for (final bytes in [
      Uint8List(0),
      Uint8List(maxReceiptAttachmentBytes + 1),
    ]) {
      await expectLater(
        db.saveTransactionWithFundingAllocations(
          expense(accountId),
          id: 'expense',
          receiptAttachment: ReceiptAttachmentInput(
            imageBytes: bytes,
            mimeType: 'image/jpeg',
          ),
        ),
        throwsArgumentError,
      );
      expect(await db.watchTransactions(type: kExpense).first, isEmpty);
      expect(await db.watchReceiptAttachment('expense').first, isNull);
    }
  });

  test('lixeira mantém o recibo até a exclusão permanente', () async {
    final accountId = await seedAccount(db);
    await db.saveTransactionWithFundingAllocations(
      expense(accountId),
      id: 'expense',
      receiptAttachment: ReceiptAttachmentInput(
        imageBytes: Uint8List.fromList([4, 5, 6]),
        mimeType: 'image/png',
      ),
    );

    await db.softDelete('transactions', 'expense');
    expect(await db.watchReceiptAttachment('expense').first, isNotNull);
    await db.restoreRow('transactions', 'expense');
    expect(await db.watchReceiptAttachment('expense').first, isNotNull);

    await db.purgeRow('transactions', 'expense');
    expect(await db.watchReceiptAttachment('expense').first, isNull);
  });

  test(
    'tabela local de anexos não integra a lista de tabelas sincronizadas',
    () async {
      final rows = await db
          .customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table' AND name = 'receipt_attachments'",
          )
          .get();
      expect(rows, hasLength(1));
      expect(syncTables, isNot(contains('receipt_attachments')));
    },
  );
}
