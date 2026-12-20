import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app.dart';
import 'app_startup_gate.dart';
import 'data/database.dart';
import 'data/providers.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final db = AppDatabase();
  runApp(
    AppStartupGate(
      initialize: () async {
        // Formatos de data pt_BR precisam estar prontos antes do primeiro painel.
        await initializeDateFormatting('pt_BR');
        await db.ensureDefaultAccount();
      },
      child: ProviderScope(
        overrides: [primaryDatabaseProvider.overrideWithValue(db)],
        child: const FinaMindApp(),
      ),
    ),
  );
}
