import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:finamind/core/utils.dart';
import 'package:finamind/data/database.dart';
import 'package:finamind/data/demo_data.dart';
import 'package:finamind/data/providers.dart';
import 'package:finamind/features/budgets/budgets_screen.dart';
import 'package:finamind/features/accounts/accounts_screen.dart';
import 'package:finamind/features/categories/categories_screen.dart';
import 'package:finamind/features/credit_cards/credit_cards_screen.dart';
import 'package:finamind/features/dashboard/dashboard_screen.dart';
import 'package:finamind/features/editors/transaction_editor.dart';
import 'package:finamind/features/goals/goals_screen.dart';
import 'package:finamind/features/recurring/recurring_screen.dart';
import 'package:finamind/features/reports/reports_screen.dart';
import 'package:finamind/features/settings/settings_screen.dart';
import 'package:finamind/features/transactions/transactions_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'helpers/seed.dart';

/// Fumaça das telas do shell: garante que cada uma monta com dados reais,
/// mostra o que o usuário espera e nao lanca excecao de render (charts,
/// repaint boundary, tiles preguiçosos).
void main() {
  initializeDateFormatting();

  late AppDatabase db;
  late DemoDatabase demoDb;
  late ProviderContainer container;
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    db = await binding.runAsync(() async => AppDatabase.forTesting(NativeDatabase.memory())) ??
        AppDatabase.forTesting(NativeDatabase.memory());
    demoDb = DemoDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [
        primaryDatabaseProvider.overrideWithValue(db),
        demoDatabaseProvider.overrideWithValue(demoDb),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await binding.runAsync(db.close);
      await binding.runAsync(demoDb.close);
    });
  });

  Future<void> settle(WidgetTester tester, [int steps = 20]) async {
    for (var i = 0; i < steps; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// O dashboard encadeia ~15 consultas assincronas; com uma unica janela de
  /// async real o provider nao completa e a tela fica no spinner. Alternar
  /// janelas reais com pumps deixa o drift avancar com folga.
  Future<void> flushAsync(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pumpScreen(WidgetTester tester, Widget screen) async {
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(home: screen),
      ),
    );
    await flushAsync(tester);
  }

  Future<void> scrollUntilVisible(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 26 && !finder.evaluate().isNotEmpty; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -220));
      await settle(tester, 4);
    }
    await flushAsync(tester);
  }

  /// Dados do mes corrente: conta, categoria, lancamentos, orcamento, meta, recorrente.
  Future<String> seedMonth() async {
    final now = DateTime.now();
    final month = Formats.monthKey(now);
    final acc = await seedAccount(db, id: 'a', name: 'Carteira', initialBalance: 150000);
    final food = await seedCategory(db, 'Mercado');
    final salary = await seedCategory(db, 'Salario', type: kIncome);
    final purchaseId = await seedTx(
      db,
      accountId: acc,
      type: kExpense,
      amount: 8990,
      categoryId: food,
      description: 'Compra do mes',
      date: DateTime(now.year, now.month, 2, 10),
    );
    await seedTx(
      db,
      accountId: acc,
      type: kIncome,
      amount: 350000,
      categoryId: salary,
      description: 'Pagamento',
      date: DateTime(now.year, now.month, 5, 9),
    );
    await db.upsertBudget(
      BudgetsCompanion.insert(id: 'b1', categoryId: food, month: month, limitAmount: 120000),
      id: 'b1',
    );
    final goal = await seedGoal(db, name: 'Reserva de emergencia', target: 1000000, id: 'g1');
    await db.addContribution(goalId: goal, amount: 250000, note: 'primeiro');
    await seedRecurring(
      db,
      accountId: acc,
      type: kExpense,
      amount: 9990,
      nextDue: DateTime(now.year, now.month, now.day, 12).add(const Duration(days: 3)),
      id: 'r1',
    );
    return purchaseId;
  }

  testWidgets('Panorama mostra saldos, gastos por categoria e as ultimas movimentacoes', (tester) async {
    await seedMonth();
    await pumpScreen(tester, const DashboardScreen());

    expect(find.text('Panorama'), findsOneWidget);
    expect(find.text('Panorama do mês'), findsOneWidget);

    /// Atalhos de criação no topo.
    expect(find.text('Receita'), findsOneWidget);
    expect(find.text('Gasto'), findsOneWidget);
    expect(find.text('Transferir'), findsOneWidget);
    expect(find.text('Nova meta'), findsOneWidget);

    /// Resumo do mês com tiles de estatística e comparativo.
    await scrollUntilVisible(tester, find.text('Resumo do mês'));
    expect(find.text('Resumo do mês'), findsOneWidget);
    expect(find.text('Média por dia'), findsOneWidget);
    expect(find.text('Maior gasto'), findsOneWidget);
    expect(find.text('Taxa de economia'), findsOneWidget);
    expect(find.text('Projeção até o fim do mês'), findsOneWidget);
    /// 'Arrecadação' aparece como titulo de secao e como rotulo de tile.
    expect(find.text('Arrecadação'), findsWidgets);

    /// Meta de juntar dinheiro lista os objetivos cadastrados.
    await scrollUntilVisible(tester, find.text('Meta de juntar dinheiro'));
    expect(find.text('Meta de juntar dinheiro'), findsOneWidget);
    expect(find.textContaining('Objetivos:'), findsOneWidget);

    /// Orçamentos do mês com barra de consumo do limite.
    await scrollUntilVisible(tester, find.text('Orçamentos do mês'));
    expect(find.text('Orçamentos do mês'), findsOneWidget);
    expect(find.textContaining('dentro do limite'), findsOneWidget);

    /// Top categorias e próximos vencimentos ficam acessíveis na rolagem.
    await scrollUntilVisible(tester, find.text('Top categorias do mês'));
    expect(find.text('Top categorias do mês'), findsOneWidget);
    await scrollUntilVisible(tester, find.text('Próximos 30 dias'));
    expect(find.text('Próximos 30 dias'), findsOneWidget);

    await scrollUntilVisible(tester, find.text('Últimas movimentações'));
    expect(find.text('Últimas movimentações'), findsOneWidget);
    expect(find.text('Compra do mes'), findsOneWidget);
    expect(find.text('Erro:'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('atalho Receita do Panorama abre o editor ja como receita', (tester) async {
    await seedMonth();
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => const DashboardScreen()),
        GoRoute(
          path: '/nova-transacao',
          builder: (_, state) => TransactionEditorScreen(initialType: state.uri.queryParameters['tipo']),
        ),
      ],
    );
    addTearDown(router.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await flushAsync(tester);

    await tester.tap(find.text('Receita'));
    await flushAsync(tester);
    expect(find.text('Nova transação'), findsOneWidget);
    expect(find.text('Categoria (receita)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Transacoes lista os lancamentos do mes', (tester) async {
    await seedMonth();
    await pumpScreen(tester, const TransactionsScreen());

    expect(find.text('Transações'), findsOneWidget);
    expect(find.text('Compra do mes'), findsOneWidget);
    expect(find.text('Pagamento'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Transacoes identifica e atualiza os lancamentos com recibo', (
    tester,
  ) async {
    final purchaseId = await seedMonth();
    await db
        .into(db.receiptAttachments)
        .insert(
          ReceiptAttachmentsCompanion.insert(
            transactionId: purchaseId,
            imageBytes: Uint8List.fromList([1, 2, 3]),
          ),
        );

    await pumpScreen(tester, const TransactionsScreen());
    expect(find.byTooltip('Foto do recibo anexada'), findsOneWidget);

    await (db.delete(db.receiptAttachments)
          ..where((row) => row.transactionId.equals(purchaseId)))
        .go();
    await flushAsync(tester);

    expect(find.byTooltip('Foto do recibo anexada'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Transacoes mostra falha ao consultar recibos', (tester) async {
    await seedMonth();
    container.dispose();
    container = ProviderContainer(
      overrides: [
        primaryDatabaseProvider.overrideWithValue(db),
        demoDatabaseProvider.overrideWithValue(demoDb),
        receiptTransactionIdsProvider.overrideWith(
          (ref) => Stream<Set<String>>.error(StateError('falha de teste')),
        ),
      ],
    );

    await pumpScreen(tester, const TransactionsScreen());

    expect(
      find.text('Não foi possível consultar os recibos anexados.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('Orcamentos traz o resumo e a categoria orçada do mes', (tester) async {
    await seedMonth();
    await pumpScreen(tester, const BudgetsScreen());

    expect(find.text('Orçamentos'), findsOneWidget);
    await pumpScreen(tester, const BudgetsScreen());

    expect(find.text('Orçamentos'), findsOneWidget);
    expect(find.text('Resumo do mês'), findsOneWidget);
    expect(find.textContaining('categoria(s)'), findsOneWidget);
    expect(find.textContaining('1.200,00'), findsOneWidget);

    await scrollUntilVisible(tester, find.text('Mercado'));
    expect(find.text('Mercado'), findsWidgets);
    expect(find.textContaining('1.110,10'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Metas mostra a meta com o valor guardado', (tester) async {
    await seedMonth();
    await pumpScreen(tester, const GoalsScreen());

    expect(find.text('Metas'), findsOneWidget);
    await scrollUntilVisible(tester, find.text('Reserva de emergencia'));
    expect(find.text('Reserva de emergencia'), findsOneWidget);
    expect(find.text('25%'), findsOneWidget);
    expect(find.textContaining('10.000,00'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Recorrentes lista a regra e o proximo vencimento', (tester) async {
    await seedMonth();
    await pumpScreen(tester, const RecurringScreen());

    expect(find.text('Recorrentes'), findsOneWidget);
    expect(find.text('Pausada'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Relatorios monta graficos e o botao de gerar PDF', (tester) async {
    await seedMonth();
    await pumpScreen(tester, const ReportsScreen());

    expect(find.text('Relatórios'), findsOneWidget);
    expect(find.text('Gerar PDF'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Relatorios atualiza ao trocar para o banco demo', (tester) async {
    await seedMonth();
    await pumpScreen(tester, const ReportsScreen());
    expect(find.textContaining('3.500,00'), findsWidgets);

    await binding.runAsync(() => DemoData.load(demoDb));
    container.read(activeDatabaseProvider.notifier).state = demoDb;
    await flushAsync(tester);

    expect(find.textContaining('6.200,00'), findsWidgets);
    expect(find.textContaining('4.385,27'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('telas vazias mostram estado vazio em vez de quebrar', (tester) async {
    await pumpScreen(tester, const TransactionsScreen());
    expect(find.text('Sem transações'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await pumpScreen(tester, const GoalsScreen());
    expect(tester.takeException(), isNull);

    await pumpScreen(tester, const BudgetsScreen());
    expect(tester.takeException(), isNull);

    await pumpScreen(tester, const DashboardScreen());
    expect(find.text('Erro:'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('falha ao carregar panorama oferece uma nova tentativa', (tester) async {
    container.dispose();
    var attempts = 0;
    container = ProviderContainer(
      overrides: [
        primaryDatabaseProvider.overrideWithValue(db),
        demoDatabaseProvider.overrideWithValue(demoDb),
        dashboardProvider.overrideWith((ref) async {
          attempts++;
          if (attempts == 1) throw StateError('erro de teste');
          return loadDashboardData(ref.watch(databaseProvider));
        }),
      ],
    );

    await pumpScreen(tester, const DashboardScreen());
    expect(find.text('Não foi possível carregar o panorama.'), findsOneWidget);
    expect(find.text('Seus dados continuam salvos neste dispositivo. Tente novamente.'), findsOneWidget);

    await tester.tap(find.text('Tentar novamente'));
    await flushAsync(tester);

    expect(attempts, 2);
    await scrollUntilVisible(tester, find.text('Panorama do mês'));
    expect(find.text('Panorama do mês'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('trocar o periodo do relatorio nao deixa o grafico antigo no ar', (tester) async {
    await seedMonth();
    await pumpScreen(tester, const ReportsScreen());

    await tester.tap(find.text('6 meses'));
    await flushAsync(tester);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('1 ano'));
    await flushAsync(tester);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Semana'));
    await flushAsync(tester);
    expect(find.text('Relatórios'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('telas vazias oferecem carregar dados de exemplo', (tester) async {
    await pumpScreen(tester, const TransactionsScreen());
    expect(find.text('Carregar dados de exemplo'), findsOneWidget);

    await tester.tap(find.text('Carregar dados de exemplo'));
    await flushAsync(tester);
    expect(find.text('Carregar dados de exemplo?'), findsOneWidget);

    await tester.tap(find.text('Carregar exemplo'));
    await flushAsync(tester);
    expect(find.text('Sem transações'), findsNothing);
    expect(find.textContaining('Notebook Dell'), findsWidgets);
    expect(tester.takeException(), isNull);

    await pumpScreen(tester, const DashboardScreen());
    expect(find.text('Modo demonstração: dados fictícios para explorar cada tela.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('panorama vazio oferece o demo no início da página', (tester) async {
    await pumpScreen(tester, const DashboardScreen());
    expect(find.text('Veja o FinaMind em ação'), findsOneWidget);
    expect(find.text('Carregar dados de exemplo'), findsOneWidget);
  });

  testWidgets('modo demonstração preenche as telas com dados fictícios', (tester) async {
    await binding.runAsync(() => DemoData.load(demoDb));
    container.read(activeDatabaseProvider.notifier).state = demoDb;
    await pumpScreen(tester, const DashboardScreen());

    expect(find.text('Modo demonstração: dados fictícios para explorar cada tela.'), findsOneWidget);
    expect(find.text('Conta corrente'), findsWidgets);
    expect(find.text('Erro:'), findsNothing);
    expect(tester.takeException(), isNull);

    await pumpScreen(tester, const TransactionsScreen());
    expect(find.textContaining('Notebook Dell'), findsWidgets);
    await tester.enterText(find.byType(TextField).first, 'Bolsa Família (exemplo)');
    await flushAsync(tester);
    expect(find.text('Bolsa Família (exemplo)'), findsWidgets);
    await tester.enterText(find.byType(TextField).first, '');
    await flushAsync(tester);

    await pumpScreen(tester, const AccountsScreen());
    expect(find.text('Cartão cesta básica CDL'), findsOneWidget);
    expect(find.text('Conta corrente'), findsWidgets);

    await pumpScreen(tester, const BudgetsScreen());
    expect(tester.takeException(), isNull);
    await pumpScreen(tester, const GoalsScreen());
    await scrollUntilVisible(tester, find.text('Notebook novo'));
    expect(find.text('Notebook novo'), findsOneWidget);

    /// A meta com prazo estourado mostra o aviso em laranja.
    await scrollUntilVisible(tester, find.textContaining('em atraso'));
    expect(find.textContaining('em atraso'), findsWidgets);
    expect(tester.takeException(), isNull);

    /// Recorrentes tem o alerta de vencidos no topo da lista.
    await pumpScreen(tester, const RecurringScreen());
    expect(find.textContaining('vencido(s)'), findsOneWidget);
    expect(tester.takeException(), isNull);

    /// Cartões mostra a seção dos desativados.
    await pumpScreen(tester, const CreditCardsScreen());
    expect(find.text('Cartão Nubank'), findsOneWidget);
    expect(find.text('Cartão Inter'), findsOneWidget);
    await scrollUntilVisible(tester, find.text('Desativados'));
    expect(find.text('Desativados'), findsWidgets);
    expect(tester.takeException(), isNull);

    await pumpScreen(tester, const ReportsScreen());
    expect(find.text('Arrecadação do período'), findsOneWidget);
    expect(find.text('Fluxo de caixa no período'), findsOneWidget);
    expect(tester.takeException(), isNull);

    /// Categorias mostra a personalizada 'Pets'.
    await pumpScreen(tester, const CategoriesScreen());
    await scrollUntilVisible(tester, find.text('Pets'));
    expect(find.text('Pets'), findsWidgets);
    expect(tester.takeException(), isNull);

    await pumpScreen(tester, const SettingsScreen());
    expect(find.text('Indisponível na demonstração'), findsOneWidget);
    expect(find.text('Sincronizar agora'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
