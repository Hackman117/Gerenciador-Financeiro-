import 'dart:async';

import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:finamind/data/database.dart';
import 'package:finamind/data/sync.dart';

import 'helpers/seed.dart';

class FakeSyncTransport implements SyncTransport {
  @override
  bool isConfigured = true;
  @override
  String? currentUserId = 'user-a';
  final calls = <String>[];
  bool failPull = false;
  bool failPush = false;
  bool changeUserAfterPush = false;
  bool changeUserAfterPull = false;

  @override
  Stream<String?> get userChanges => const Stream.empty();
  @override
  Future<void> init() async {}
  @override
  Future<void> signUp({
    required String email,
    required String password,
  }) async {}
  @override
  Future<void> signIn({
    required String email,
    required String password,
  }) async {}
  @override
  Future<void> signOut() async {}
  @override
  Future<void> requestPasswordReset(String email) async {}
  @override
  Future<void> pushSince(DateTime since, {required String userId}) async {
    calls.add('push');
    if (failPush) throw StateError('network down');
    if (changeUserAfterPush) currentUserId = 'user-b';
  }

  @override
  Future<void> pullSince(DateTime since, {required String userId}) async {
    calls.add('pull');
    if (changeUserAfterPull) currentUserId = 'user-b';
    if (failPull) throw StateError('network down');
  }

  @override
  Future<RealtimeChannel?> openSyncChannel({
    required void Function() onChange,
    required void Function(bool connected) onConnection,
  }) async => null;
  @override
  Future<void> closeSyncChannel(RealtimeChannel? channel) async {}
}

void main() {
  late AppDatabase db;
  late FakeSyncTransport transport;
  late SyncEngine engine;

  setUp(() async {
    db = AppDatabase.forTesting(NativeDatabase.memory());
    await db.customSelect('SELECT 1').get();
    transport = FakeSyncTransport();
    engine = SyncEngine(db: db, service: transport);
  });

  tearDown(() async {
    await engine.dispose();
    await db.close();
  });

  test('sync completa pull e push e salva o marcador só ao terminar', () async {
    await engine.run();

    expect(transport.calls, ['pull', 'push', 'pull', 'push']);
    expect(await db.getSetting('last_sync_at'), isNotEmpty);
    expect(await db.getSetting('sync_owner_user_id'), 'user-a');
    expect(engine.status.value, SyncStatus.synced);
  });

  test('sem configuração Supabase mantém dados locais e não chama a rede', () async {
    transport.isConfigured = false;
    await seedAccount(db, id: 'offline-account', name: 'Conta offline');

    engine.start();

    expect(engine.status.value, SyncStatus.unavailable);
    await expectLater(engine.run(), throwsA(isA<StateError>()));
    expect(transport.calls, isEmpty);
    expect(await db.getSetting('last_sync_at'), isNull);
    expect((await db.getAccounts()).single.name, 'Conta offline');
  });

  test(
    'falha parcial preserva marcador anterior e permite tentar de novo',
    () async {
      await db.setSetting('last_sync_at', '2026-12-01T12:00:00.000Z');
      transport.failPull = true;

      await expectLater(engine.run(), throwsStateError);

      expect(await db.getSetting('last_sync_at'), '2026-12-01T12:00:00.000Z');
      expect(engine.status.value, SyncStatus.error);
    },
  );

  test('falha no push preserva o marcador anterior', () async {
    const previousMarker = '2026-12-01T12:00:00.000Z';
    await db.setSetting('last_sync_at', previousMarker);
    transport.failPush = true;

    await expectLater(engine.run(), throwsStateError);

    expect(transport.calls, ['push']);
    expect(await db.getSetting('last_sync_at'), previousMarker);
    expect(engine.status.value, SyncStatus.error);
  });

  test(
    'não envia os dados locais quando outro usuário está conectado',
    () async {
      await db.setSetting('sync_owner_user_id', 'user-b');

      await expectLater(engine.run(), throwsA(isA<SyncAccountMismatch>()));

      expect(transport.calls, isEmpty);
      expect(engine.status.value, SyncStatus.error);
    },
  );

  test('cancela o ciclo se a sessão muda durante o push', () async {
    await db.setSetting('last_sync_at', '2026-12-01T12:00:00.000Z');
    transport.changeUserAfterPush = true;

    await expectLater(engine.run(), throwsA(isA<SyncSessionChanged>()));

    expect(transport.calls, ['push']);
    expect(await db.getSetting('last_sync_at'), '2026-12-01T12:00:00.000Z');
  });

  test('cancela o ciclo se a sessão expira ou muda durante o pull', () async {
    const previousMarker = '2026-12-01T12:00:00.000Z';
    await db.setSetting('last_sync_at', previousMarker);
    transport.changeUserAfterPull = true;

    await expectLater(engine.run(), throwsA(isA<SyncSessionChanged>()));

    expect(transport.calls, ['push', 'pull']);
    expect(await db.getSetting('last_sync_at'), previousMarker);
  });

  test('pausa no modo demonstração e não envia registros de exemplo', () async {
    await db.setSetting('demo_active', 'true');

    await engine.run();

    expect(transport.calls, isEmpty);
    expect(await db.getSetting('last_sync_at'), isNull);
    expect(engine.status.value, SyncStatus.paused);
  });

  test(
    'mudanças em tabelas locais disparam a observação sem carregar lançamentos',
    () async {
      final secondChange = Completer<void>();
      var changesSeen = 0;
      final subscription = db.watchSyncChanges('accounts').listen((_) {
        changesSeen++;
        if (changesSeen == 2) secondChange.complete();
      });
      await Future<void>.delayed(const Duration(milliseconds: 20));

      await seedAccount(db, id: 'observed-account');
      await secondChange.future.timeout(const Duration(seconds: 2));
      await subscription.cancel();

      expect(changesSeen, 2);
    },
  );

  test(
    'reconcilia categoria padrão local sem perder a referência do lançamento',
    () async {
      await db.ensureDefaultAccount();
      final local = (await db.getCategories()).firstWhere(
        (c) => c.name == 'Alimentação',
      );
      await seedTx(
        db,
        accountId: (await db.defaultAccount())!.id,
        categoryId: local.id,
        type: kExpense,
        amount: 2500,
        id: 'food-tx',
      );

      await db.upsertCategoryFromRemote(
        CategoriesCompanion(
          id: const Value('remote-food-category'),
          name: const Value('Alimentação'),
          type: const Value(kExpense),
          isDefault: const Value(true),
          updatedAt: Value(DateTime.now().add(const Duration(seconds: 1))),
        ),
      );

      expect(
        (await db.getCategories())
            .where((c) => c.name == 'Alimentação')
            .single
            .id,
        'remote-food-category',
      );
      expect(
        (await db.watchTransactions().first).single.categoryId,
        'remote-food-category',
      );
    },
  );

  test(
    'substitui conta padrão vazia, mas preserva uma conta com lançamentos',
    () async {
      await db.ensureDefaultAccount();
      final oldAccount = (await db.defaultAccount())!;
      await db.upsertAccountFromRemote(
        AccountsCompanion(
          id: const Value('remote-wallet'),
          name: const Value('Carteira'),
          isDefault: const Value(true),
          updatedAt: Value(DateTime.now().add(const Duration(seconds: 1))),
        ),
      );
      expect((await db.getAccounts()).map((a) => a.id), ['remote-wallet']);

      await seedAccount(db, id: oldAccount.id, isDefault: true);
      await seedTx(
        db,
        accountId: oldAccount.id,
        type: kExpense,
        amount: 100,
        id: 'kept-tx',
      );
      await db.upsertAccountFromRemote(
        AccountsCompanion(
          id: const Value('another-remote-wallet'),
          name: const Value('Carteira'),
          isDefault: const Value(true),
          updatedAt: Value(DateTime.now().add(const Duration(seconds: 2))),
        ),
      );
      expect(
        await db.getAccounts().then(
          (rows) => rows.any((a) => a.id == oldAccount.id),
        ),
        isTrue,
      );
      expect(
        await db.getAccounts().then(
          (rows) => rows.any((a) => a.id == 'another-remote-wallet'),
        ),
        isTrue,
      );
    },
  );

  test(
    'empate de updated_at aceita a decisão determinística do servidor',
    () async {
      final at = DateTime.utc(2026, 12, 19, 12);
      await seedAccount(db, id: 'same-time', name: 'Local');
      await (db.update(db.accounts)..where((row) => row.id.equals('same-time')))
          .write(AccountsCompanion(updatedAt: Value(at)));

      expect(
        (await db.syncUpdatedAt('accounts', 'same-time'))!.isAtSameMomentAs(at),
        isTrue,
      );
      expect(
        await db.shouldApplyRemoteSyncRow('accounts', 'same-time', at),
        isTrue,
      );
      expect(
        await db.shouldApplyRemoteSyncRow(
          'accounts',
          'same-time',
          at.subtract(const Duration(milliseconds: 1)),
        ),
        isFalse,
      );
    },
  );

  test('serializa datas Drift em segundos Unix como ISO-8601 de Postgres', () {
    final seconds =
        DateTime.utc(2026, 12, 19, 12).millisecondsSinceEpoch ~/ 1000;

    expect(
      syncValueForRemote('updated_at', seconds),
      '2026-12-19T12:00:00.000Z',
    );
    expect(syncValueForRemote('amount', 1234), 1234);
  });
}
