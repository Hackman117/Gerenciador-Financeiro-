import 'package:drift/drift.dart';

import 'database.dart';

part 'transactions_dao.g.dart';

/// Drift access for the core transaction list and writes.
///
/// The database facade keeps its existing methods while callers migrate
/// gradually to this domain DAO.
@DriftAccessor(tables: [Transactions])
class TransactionsDao extends DatabaseAccessor<AppDatabase>
    with _$TransactionsDaoMixin {
  TransactionsDao(super.attachedDatabase);

  Stream<List<Tx>> watchTransactions({
    DateTime? from,
    DateTime? to,
    String? type,
    String? accountId,
    String? categoryId,
    String? search,
    int limit = 500,
  }) {
    var query = select(transactions)..where((t) => t.deletedAt.isNull());
    if (from != null) query.where((t) => t.date.isBiggerOrEqualValue(from));
    if (to != null) query.where((t) => t.date.isSmallerOrEqualValue(to));
    if (type != null) query.where((t) => t.type.equals(type));
    if (accountId != null) query.where((t) => t.accountId.equals(accountId));
    if (categoryId != null) query.where((t) => t.categoryId.equals(categoryId));
    final term = search?.trim();
    if (term != null && term.isNotEmpty) {
      final like = '%$term%';
      query.where((t) => t.description.like(like) | t.notes.like(like));
    }
    query.orderBy([
      (t) => OrderingTerm.desc(t.date),
      (t) => OrderingTerm.desc(t.createdAt),
    ]);
    query.limit(limit);
    return query.watch();
  }

  Future<void> upsertTransaction(
    TransactionsCompanion data, {
    required String id,
  }) => into(transactions).insertOnConflictUpdate(
    data.copyWith(id: Value(id), updatedAt: Value(DateTime.now())),
  );
}
