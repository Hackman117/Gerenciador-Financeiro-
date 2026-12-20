import 'dart:async';

import 'package:finamind/app_startup_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('shows startup progress until initialization completes', (
    tester,
  ) async {
    final initialization = Completer<void>();
    await tester.pumpWidget(
      AppStartupGate(
        initialize: () => initialization.future,
        child: const MaterialApp(home: Text('App pronto')),
      ),
    );

    expect(find.text('Iniciando o FinaMind...'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    initialization.complete();
    await tester.pumpAndSettle();
    expect(find.text('App pronto'), findsOneWidget);
  });

  testWidgets('shows recoverable startup error and retries', (tester) async {
    var attempts = 0;
    await tester.pumpWidget(
      AppStartupGate(
        initialize: () async {
          attempts++;
          if (attempts == 1) throw StateError('database unavailable');
        },
        child: const MaterialApp(home: Text('App pronto')),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Não foi possível iniciar o FinaMind.'), findsOneWidget);
    await tester.tap(find.text('Tentar novamente'));
    await tester.pumpAndSettle();

    expect(attempts, 2);
    expect(find.text('App pronto'), findsOneWidget);
  });

  testWidgets('times out instead of leaving a blank loading page', (
    tester,
  ) async {
    await tester.pumpWidget(
      AppStartupGate(
        initialize: () => Completer<void>().future,
        timeout: const Duration(milliseconds: 100),
        child: const MaterialApp(home: Text('App pronto')),
      ),
    );
    await tester.pump(const Duration(milliseconds: 101));
    await tester.pump();

    expect(find.text('Não foi possível iniciar o FinaMind.'), findsOneWidget);
    expect(find.text('App pronto'), findsNothing);
  });
}
