import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app.dart';
import 'app_startup_gate.dart';
import 'core/startup_timing.dart';
import 'data/database.dart';
import 'data/providers.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final db = AppDatabase();
  final demoDb = DemoDatabase();
  AppDatabase? activeDb;
  runApp(
    AppStartupGate(
      initialize: () async {
        // Formatos de data pt_BR precisam estar prontos antes do primeiro painel.
        await measureStartupStep<void>(
          'locale.pt_BR',
          () => initializeDateFormatting('pt_BR'),
          report: reportStartupMeasurement,
        );
        await measureStartupStep<void>(
          'database.primary.ensure',
          db.ensureDefaultAccount,
          report: reportStartupMeasurement,
        );
        await measureStartupStep<void>(
          'database.demo.ensure',
          demoDb.ensureDefaultAccount,
          report: reportStartupMeasurement,
        );
        activeDb = await measureStartupStep<AppDatabase?>(
          'database.profile.restore',
          () => restoreActiveDatabase(db, demoDb),
          report: reportStartupMeasurement,
        );
      },
      child: ProviderScope(
        overrides: [
          primaryDatabaseProvider.overrideWithValue(db),
          demoDatabaseProvider.overrideWithValue(demoDb),
          activeDatabaseProvider.overrideWith((ref) => activeDb),
        ],
        child: const FinaMindApp(),
      ),
    ),
  );
}
