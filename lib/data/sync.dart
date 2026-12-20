import 'dart:async';

import 'package:drift/drift.dart' hide Column, Table;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/theme/app_theme.dart';
import 'database.dart' hide User;
import 'demo_data.dart';
import 'providers.dart';

final supabaseServiceProvider = Provider<SupabaseService>(
  (ref) => SupabaseService(ref.watch(databaseProvider)),
);

final syncEngineProvider = Provider<SyncEngine>(
  (ref) => SyncEngine(
    db: ref.watch(databaseProvider),
    service: ref.watch(supabaseServiceProvider),
  ),
);

final syncStatusProvider = StreamProvider<SyncStatus>((ref) {
  final status = ref.watch(syncEngineProvider).status;
  return Stream<SyncStatus>.multi((controller) {
    void emitStatus() => controller.add(status.value);
    status.addListener(emitStatus);
    emitStatus();
    controller.onCancel = () => status.removeListener(emitStatus);
  });
});

/// Ordem topológica: primeiro as referências usadas pelas tabelas seguintes.
const List<String> syncTables = [
  'accounts',
  'categories',
  'subcategories',
  'income_sources',
  'transactions',
  'funding_allocations',
  'shopping_list_items',
  'recurring_rules',
  'budgets',
  'goals',
  'goal_contributions',
];

/// Converte os inteiros de data serializados pelo Drift (segundos Unix) para
/// os timestamps ISO-8601 esperados pelo PostgREST.
dynamic syncValueForRemote(String key, dynamic value) {
  const dateColumns = {
    'date',
    'created_at',
    'updated_at',
    'deleted_at',
    'start_date',
    'end_date',
    'next_due_date',
    'deadline',
  };
  if (value is int && dateColumns.contains(key)) {
    return DateTime.fromMillisecondsSinceEpoch(value * 1000)
        .toUtc()
        .toIso8601String();
  }
  return value;
}

abstract interface class SyncTransport {
  bool get isConfigured;
  String? get currentUserId;
  Stream<String?> get userChanges;
  Future<void> init();
  Future<void> signUp({required String email, required String password});
  Future<void> signIn({required String email, required String password});
  Future<void> signOut();
  Future<void> requestPasswordReset(String email);
  Future<void> pushSince(DateTime since, {required String userId});
  Future<void> pullSince(DateTime since, {required String userId});
  Future<RealtimeChannel?> openSyncChannel({
    required void Function() onChange,
    required void Function(bool connected) onConnection,
  });
  Future<void> closeSyncChannel(RealtimeChannel? channel);
}

class SupabaseService implements SyncTransport {
  final AppDatabase db;
  static bool _initialized = false;

  SupabaseService(this.db) {
    if (AppConfig.hasSupabase && !_initialized) {
      try {
        Supabase.initialize(
          url: AppConfig.supabaseUrl,
          publishableKey: AppConfig.supabaseAnonKey,
        );
        _initialized = true;
      } catch (_) {
        // O app segue local quando a configuração remota não existe.
      }
    }
  }

  SupabaseClient? get _client =>
      AppConfig.hasSupabase ? Supabase.instance.client : null;
  User? get currentUser => _client?.auth.currentUser;

  @override
  String? get currentUserId => currentUser?.id;
  @override
  bool get isConfigured => AppConfig.hasSupabase;
  @override
  Stream<String?> get userChanges =>
      _client?.auth.onAuthStateChange.map((event) => event.session?.user.id) ??
      const Stream<String?>.empty();

  @override
  Future<void> init() async {
    if (!isConfigured) return;
    try {
      await _client?.auth.getSession();
    } catch (_) {}
  }

  @override
  Future<void> signUp({required String email, required String password}) async {
    final client = _client;
    if (client == null) throw StateError('Sincronização não configurada');
    try {
      await client.auth.signUp(email: email, password: password);
      if (client.auth.currentUser == null) {
        throw StateError(
          'Conta criada, mas confirme seu e-mail antes de entrar.',
        );
      }
    } on AuthException catch (e) {
      throw StateError(_friendlyAuthError(e));
    }
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    final client = _client;
    if (client == null) throw StateError('Sincronização não configurada');
    try {
      await client.auth.signInWithPassword(email: email, password: password);
    } on AuthException catch (e) {
      throw StateError(_friendlyAuthError(e));
    }
  }

  @override
  Future<void> signOut() => _client?.auth.signOut() ?? Future.value();

  @override
  Future<void> requestPasswordReset(String email) async {
    final client = _client;
    if (client == null) throw StateError('Sincronização não configurada');
    await client.auth.resetPasswordForEmail(email);
  }

  String _friendlyAuthError(AuthException e) {
    final message = e.message.toLowerCase();
    if (kDebugMode) return e.message;
    if (message.contains('invalid login credentials')) {
      return 'E-mail ou senha inválidos.';
    }
    if (message.contains('already registered')) {
      return 'Este e-mail já está cadastrado. Faça login.';
    }
    if (message.contains('email not confirmed')) {
      return 'Confirme seu e-mail antes de entrar.';
    }
    if (message.contains('password')) {
      return 'A senha deve ter pelo menos 6 caracteres.';
    }
    return 'Não foi possível concluir. Tente novamente.';
  }

  @override
  Future<void> pushSince(DateTime since, {required String userId}) async {
    final client = _client;
    if (client == null) return;
    _ensureSession(userId);
    for (final table in syncTables) {
      _ensureSession(userId);
      if (await DemoData.isLoaded(db)) throw const SyncPausedException();
      final rows = await db.rowsForSync(table, since: since);
      if (rows.isEmpty) continue;
      final payload = rows.values
          .map(
            (row) => {
              'id': row['id'],
              'user_id': userId,
              for (final entry in row.entries)
                if (entry.key != 'id')
                  entry.key: syncValueForRemote(entry.key, entry.value),
            },
          )
          .toList();
      for (var offset = 0; offset < payload.length; offset += 500) {
        _ensureSession(userId);
        if (await DemoData.isLoaded(db)) throw const SyncPausedException();
        final chunk = payload.skip(offset).take(500).toList();
        await client.from(table).upsert(chunk, onConflict: 'id');
      }
    }
  }

  @override
  Future<void> pullSince(DateTime since, {required String userId}) async {
    final client = _client;
    if (client == null) return;
    _ensureSession(userId);
    for (final table in syncTables) {
      _ensureSession(userId);
      if (await DemoData.isLoaded(db)) throw const SyncPausedException();
      var offset = 0;
      while (true) {
        _ensureSession(userId);
        final response = await client
            .from(table)
            .select('*')
            .gt('updated_at', since.toUtc().toIso8601String())
            .order('updated_at')
            .order('id')
            .range(offset, offset + 499);
        final rows = _normalizeList(response);
        for (final row in rows) {
          _ensureSession(userId);
          if (await DemoData.isLoaded(db)) {
            throw const SyncPausedException();
          }
          await _applyRemote(table, row);
        }
        if (rows.length < 500) break;
        offset += rows.length;
      }
    }
  }

  void _ensureSession(String expectedUserId) {
    if (currentUserId != expectedUserId) throw const SyncSessionChanged();
  }

  List<Map<String, dynamic>> _normalizeList(dynamic value) {
    if (value == null) return [];
    if (value is List) return value.cast<Map<String, dynamic>>();
    if (value is Map) return [value.cast<String, dynamic>()];
    return [];
  }

  Future<void> _applyRemote(String table, Map<String, dynamic> row) async {
    final id = row['id'] as String?;
    if (id == null) return;
    final remoteUpdated = _maybeDate(row['updated_at']);
    if (remoteUpdated != null) {
      if (!await db.shouldApplyRemoteSyncRow(table, id, remoteUpdated)) return;
    }
    final deletedAt = _maybeDate(row['deleted_at']);
    if (deletedAt != null) {
      await db.softDeleteFromRemote(table, id, deletedAt);
      return;
    }
    switch (table) {
      case 'accounts':
        await db.upsertAccountFromRemote(
          AccountsCompanion(
            id: Value(id),
            name: Value(row['name'] as String? ?? 'Conta'),
            type: Value(row['type'] as String? ?? 'checking'),
            icon: Value(row['icon'] as String? ?? 'wallet'),
            color: Value(row['color'] as int? ?? AppColors.seed.toARGB32()),
            initialBalance: Value(row['initial_balance'] as int? ?? 0),
            includeInTotal: Value(row['include_in_total'] as bool? ?? true),
            isDefault: Value(row['is_default'] as bool? ?? false),
            archived: Value(row['archived'] as bool? ?? false),
            createdAt: Value(_dateOrNow(row['created_at'])),
            updatedAt: Value(_dateOrNow(row['updated_at'])),
          ),
        );
      case 'categories':
        await db.upsertCategoryFromRemote(
          CategoriesCompanion(
            id: Value(id),
            name: Value(row['name'] as String? ?? 'Categoria'),
            type: Value(row['type'] as String? ?? kExpense),
            icon: Value(row['icon'] as String? ?? 'other'),
            color: Value(row['color'] as int? ?? 0xFF64748B),
            isDefault: Value(row['is_default'] as bool? ?? false),
            status: Value(row['status'] as String? ?? 'active'),
            createdAt: Value(_dateOrNow(row['created_at'])),
            updatedAt: Value(_dateOrNow(row['updated_at'])),
          ),
        );
      case 'subcategories':
        await db.upsertSubcategoryFromRemote(
          SubcategoriesCompanion(
            id: Value(id),
            categoryId: Value(row['category_id'] as String? ?? ''),
            name: Value(row['name'] as String? ?? 'Subcategoria'),
            icon: Value(row['icon'] as String? ?? 'tag'),
            color: Value(row['color'] as int? ?? 0xFF64748B),
            status: Value(row['status'] as String? ?? 'active'),
            createdAt: Value(_dateOrNow(row['created_at'])),
            updatedAt: Value(_dateOrNow(row['updated_at'])),
          ),
        );
      case 'income_sources':
        await db.upsertIncomeSourceFromRemote(
          IncomeSourcesCompanion(
            id: Value(id),
            name: Value(row['name'] as String? ?? 'Fonte de renda'),
            createdAt: Value(_dateOrNow(row['created_at'])),
            updatedAt: Value(_dateOrNow(row['updated_at'])),
            deletedAt: Value(_maybeDate(row['deleted_at'])),
          ),
        );
      case 'transactions':
        await db.upsertTransactionFromRemote(
          TransactionsCompanion(
            id: Value(id),
            accountId: Value(row['account_id'] as String? ?? ''),
            toAccountId: Value(row['to_account_id'] as String?),
            categoryId: Value(row['category_id'] as String?),
            subcategoryId: Value(row['subcategory_id'] as String?),
            incomeSourceId: Value(row['income_source_id'] as String?),
            type: Value(row['type'] as String? ?? kExpense),
            amount: Value(row['amount'] as int? ?? 0),
            description: Value(row['description'] as String? ?? ''),
            notes: Value(row['notes'] as String? ?? ''),
            date: Value(_dateOrNow(row['date'])),
            recurringId: Value(row['recurring_id'] as String?),
            status: Value(row['status'] as String? ?? 'posted'),
            createdAt: Value(_dateOrNow(row['created_at'])),
            updatedAt: Value(_dateOrNow(row['updated_at'])),
          ),
        );
      case 'funding_allocations':
        await db.upsertFundingAllocationFromRemote(
          FundingAllocationsCompanion(
            id: Value(id),
            expenseTransactionId: Value(
              row['expense_transaction_id'] as String? ?? '',
            ),
            incomeTransactionId: Value(
              row['income_transaction_id'] as String? ?? '',
            ),
            amount: Value(row['amount'] as int? ?? 0),
            createdAt: Value(_dateOrNow(row['created_at'])),
            updatedAt: Value(_dateOrNow(row['updated_at'])),
            deletedAt: Value(_maybeDate(row['deleted_at'])),
          ),
        );
      case 'shopping_list_items':
        await db.upsertShoppingListItemFromRemote(
          ShoppingListItemsCompanion(
            id: Value(id),
            name: Value(row['name'] as String? ?? 'Item'),
            quantity: Value(row['quantity'] as String? ?? '1'),
            note: Value(row['note'] as String? ?? ''),
            checked: Value(row['checked'] as bool? ?? false),
            createdAt: Value(_dateOrNow(row['created_at'])),
            updatedAt: Value(_dateOrNow(row['updated_at'])),
            deletedAt: Value(_maybeDate(row['deleted_at'])),
          ),
        );
      case 'recurring_rules':
        await db.upsertRecurringFromRemote(
          RecurringRulesCompanion(
            id: Value(id),
            accountId: Value(row['account_id'] as String? ?? ''),
            categoryId: Value(row['category_id'] as String?),
            type: Value(row['type'] as String? ?? kExpense),
            amount: Value(row['amount'] as int? ?? 0),
            description: Value(row['description'] as String? ?? ''),
            frequency: Value(row['frequency'] as String? ?? 'monthly'),
            interval: Value(row['interval'] as int? ?? 1),
            startDate: Value(_dateOrNow(row['start_date'])),
            endDate: Value(_maybeDate(row['end_date'])),
            nextDueDate: Value(_dateOrNow(row['next_due_date'])),
            autoCreate: Value(row['auto_create'] as bool? ?? true),
            paused: Value(row['paused'] as bool? ?? false),
            createdAt: Value(_dateOrNow(row['created_at'])),
            updatedAt: Value(_dateOrNow(row['updated_at'])),
          ),
        );
      case 'budgets':
        await db.upsertBudgetFromRemote(
          BudgetsCompanion(
            id: Value(id),
            categoryId: Value(row['category_id'] as String? ?? ''),
            month: Value(row['month'] as String? ?? ''),
            limitAmount: Value(row['limit_amount'] as int? ?? 0),
            createdAt: Value(_dateOrNow(row['created_at'])),
            updatedAt: Value(_dateOrNow(row['updated_at'])),
          ),
        );
      case 'goals':
        await db.upsertGoalFromRemote(
          GoalsCompanion(
            id: Value(id),
            name: Value(row['name'] as String? ?? 'Meta'),
            goalType: Value(row['goal_type'] as String? ?? 'savings'),
            targetAmount: Value(row['target_amount'] as int? ?? 0),
            savedAmount: Value(row['saved_amount'] as int? ?? 0),
            deadline: Value(_maybeDate(row['deadline'])),
            color: Value(row['color'] as int? ?? 0xFF2563EB),
            completed: Value(row['completed'] as bool? ?? false),
            createdAt: Value(_dateOrNow(row['created_at'])),
            updatedAt: Value(_dateOrNow(row['updated_at'])),
          ),
        );
      case 'goal_contributions':
        await db.upsertContributionFromRemote(
          GoalContributionsCompanion(
            id: Value(id),
            goalId: Value(row['goal_id'] as String? ?? ''),
            amount: Value(row['amount'] as int? ?? 0),
            note: Value(row['note'] as String? ?? ''),
            date: Value(_dateOrNow(row['date'])),
            updatedAt: Value(_dateOrNow(row['updated_at'])),
          ),
        );
    }
  }

  DateTime? _maybeDate(dynamic value) =>
      value == null ? null : DateTime.tryParse(value.toString())?.toLocal();
  DateTime _dateOrNow(dynamic value) => _maybeDate(value) ?? DateTime.now();

  @override
  Future<RealtimeChannel?> openSyncChannel({
    required void Function() onChange,
    required void Function(bool connected) onConnection,
  }) async {
    final client = _client;
    final userId = currentUserId;
    if (client == null || userId == null) return null;
    final channel = client.channel(
      'user:$userId',
      opts: const RealtimeChannelConfig(private: true),
    )..onBroadcast(event: 'sync_changed', callback: (_) => onChange());
    channel.subscribe((status, _) {
      onConnection(status == RealtimeSubscribeStatus.subscribed);
    });
    return channel;
  }

  @override
  Future<void> closeSyncChannel(RealtimeChannel? channel) async {
    if (channel != null) await _client?.removeChannel(channel);
  }
}

enum SyncStatus {
  unavailable,
  signedOut,
  connecting,
  syncing,
  synced,
  paused,
  error,
}

class SyncAccountMismatch implements Exception {
  const SyncAccountMismatch();
  @override
  String toString() =>
      'Os dados locais deste dispositivo estão vinculados a outra conta. A sincronização foi bloqueada para proteger seus dados.';
}

class SyncPausedException implements Exception {
  const SyncPausedException();
}

class SyncSessionChanged implements Exception {
  const SyncSessionChanged();
}

class SyncEngine {
  SyncEngine({required this.db, required this.service});
  final AppDatabase db;
  final SyncTransport service;
  final ValueNotifier<SyncStatus> status = ValueNotifier(
    SyncStatus.unavailable,
  );

  StreamSubscription<String?>? _authSubscription;
  final List<StreamSubscription<dynamic>> _dbSubscriptions = [];
  RealtimeChannel? _channel;
  Timer? _debounce;
  Timer? _retry;
  Future<void>? _running;
  int _retryAttempt = 0;
  bool _connecting = false;
  bool _connectAgain = false;
  int _connectionGeneration = 0;
  bool _disposed = false;

  bool get isConfigured => service.isConfigured;
  bool get isLoggedIn => service.currentUserId != null;

  void start() {
    if (_disposed || _authSubscription != null) {
      return;
    }
    if (!isConfigured) {
      _setStatus(SyncStatus.unavailable);
      return;
    }
    _authSubscription = service.userChanges.listen((userId) {
      if (userId == null) {
        _connectionGeneration++;
        _closeChannel();
        _setStatus(SyncStatus.signedOut);
      } else {
        _connect();
      }
    });
    _watchLocalChanges();
    if (isLoggedIn) {
      _connect();
    } else {
      _setStatus(SyncStatus.signedOut);
    }
  }

  void _watchLocalChanges() {
    for (final table in syncTables) {
      _dbSubscriptions.add(
        db.watchSyncChanges(table).listen((_) => _schedule()),
      );
    }
  }

  Future<void> _connect() async {
    if (_disposed || !isLoggedIn) return;
    if (_connecting) {
      _connectAgain = true;
      return;
    }
    _connecting = true;
    final generation = ++_connectionGeneration;
    _retry?.cancel();
    _setStatus(SyncStatus.connecting);
    try {
      await _closeChannel();
      _channel = await service.openSyncChannel(
        onChange: () {
          if (!_disposed && generation == _connectionGeneration) _schedule();
        },
        onConnection: (connected) {
          if (_disposed || generation != _connectionGeneration) return;
          if (connected) {
            _retryAttempt = 0;
            _schedule(); // Recupera eventos perdidos durante desconexão.
          } else {
            _setStatus(SyncStatus.connecting);
            _scheduleReconnect();
          }
        },
      );
      if (generation != _connectionGeneration) {
        await _closeChannel();
        return;
      }
      await run();
    } catch (error) {
      if (error is SyncPausedException) {
        _setStatus(SyncStatus.paused);
      } else if (error is SyncSessionChanged) {
        _setStatus(SyncStatus.connecting);
      } else {
        _setStatus(SyncStatus.error);
        if (error is! SyncAccountMismatch) _scheduleReconnect();
      }
    } finally {
      _connecting = false;
      if (_connectAgain && !_disposed) {
        _connectAgain = false;
        scheduleMicrotask(_connect);
      }
    }
  }

  Future<DateTime?> lastSyncAt() async {
    final raw = await db.getSetting('last_sync_at');
    return raw == null || raw.isEmpty ? null : DateTime.tryParse(raw);
  }

  Future<void> run() async {
    if (!isConfigured) throw StateError('Sincronização não configurada.');
    if (!isLoggedIn) throw StateError('Entre com sua conta para sincronizar.');
    if (await DemoData.isLoaded(db)) {
      _setStatus(SyncStatus.paused);
      return;
    }
    final ownerId = await db.getSetting('sync_owner_user_id');
    final activeUserId = service.currentUserId!;
    if (ownerId != null && ownerId.isNotEmpty && ownerId != activeUserId) {
      _setStatus(SyncStatus.error);
      throw const SyncAccountMismatch();
    }
    if (_running != null) return _running;
    final task = _runOnce();
    _running = task;
    try {
      await task;
    } finally {
      _running = null;
    }
  }

  Future<void> _runOnce() async {
    _setStatus(SyncStatus.syncing);
    try {
      final previous = await lastSyncAt();
      final since =
          previous?.subtract(const Duration(seconds: 2)) ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true);
      // Pull primeiro na instalação: resolve as referências existentes antes do push.
      final userId = service.currentUserId;
      if (userId == null) {
        throw StateError('Entre com sua conta para sincronizar.');
      }
      if (previous == null) {
        await service.pullSince(since, userId: userId);
      }
      _ensureSameSession(userId);
      await service.pushSince(since, userId: userId);
      _ensureSameSession(userId);
      await service.pullSince(since, userId: userId);
      _ensureSameSession(userId);
      // Reenvia conflitos que o servidor recusou por timestamp antigo.
      await service.pushSince(since, userId: userId);
      _ensureSameSession(userId);
      await db.setSetting(
        'last_sync_at',
        DateTime.now().toUtc().toIso8601String(),
      );
      await db.setSetting('sync_owner_user_id', userId);
      _retryAttempt = 0;
      _setStatus(SyncStatus.synced);
    } catch (error) {
      if (error is SyncPausedException) {
        _setStatus(SyncStatus.paused);
      } else if (error is SyncSessionChanged) {
        _setStatus(SyncStatus.connecting);
      } else {
        _setStatus(SyncStatus.error);
        _scheduleReconnect();
      }
      rethrow;
    }
  }

  void _ensureSameSession(String expectedUserId) {
    if (service.currentUserId != expectedUserId) {
      throw const SyncSessionChanged();
    }
  }

  void _schedule() {
    if (_disposed || !isLoggedIn) return;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 700), () async {
      try {
        await run();
      } catch (_) {
        // O estado de erro e a nova tentativa ficam visíveis/geridos pelo engine.
      }
    });
  }

  void _scheduleReconnect() {
    if (_disposed || !isLoggedIn || _retry?.isActive == true) return;
    final seconds = 1 << _retryAttempt.clamp(0, 5);
    _retryAttempt++;
    _retry = Timer(Duration(seconds: seconds), _connect);
  }

  Future<void> _closeChannel() async {
    final channel = _channel;
    _channel = null;
    await service.closeSyncChannel(channel);
  }

  void _setStatus(SyncStatus value) {
    if (!_disposed && status.value != value) status.value = value;
  }

  Future<void> resetLocalSyncMarker() => db.setSetting('last_sync_at', '');

  Future<void> dispose() async {
    _disposed = true;
    _connectionGeneration++;
    _debounce?.cancel();
    _retry?.cancel();
    await _authSubscription?.cancel();
    for (final subscription in _dbSubscriptions) {
      await subscription.cancel();
    }
    await _closeChannel();
    status.dispose();
  }
}

final syncRuntimeProvider = Provider<void>((ref) {
  final engine = ref.watch(syncEngineProvider);
  engine.start();
  ref.onDispose(engine.dispose);
});

/// Mantém a sessão Supabase inicializada antes das telas de autenticação.
Future<void> initializeSync(AppDatabase db) async => SupabaseService(db).init();
