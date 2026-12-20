import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:finamind/data/database.dart';
import 'package:finamind/data/providers.dart';
import 'package:finamind/data/receipt_image_picker.dart';
import 'package:finamind/data/receipt_ocr.dart';
import 'package:finamind/features/dashboard/dashboard_screen.dart';
import 'package:finamind/features/editors/transaction_editor.dart';
import 'package:finamind/features/shell/app_shell.dart';
import 'package:finamind/features/transactions/transactions_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'helpers/seed.dart';

/// Teste dos BOTOES: cada atalho precisa navegar de verdade para a tela certa.
/// Regressao: botoes que usavam Navigator.pushNamed nao navegavam nada
/// (o app usa go_router), entao o toque falhava em silencio.
void main() {
  initializeDateFormatting();

  /// Cinto de segurança: nada pode pendurar 10 minutos se um teste travar.
  void testBtn(String description, Future<void> Function(WidgetTester) body) =>
      testWidgets(
        description,
        body,
        timeout: const Timeout(Duration(seconds: 120)),
      );

  late AppDatabase db;
  late ProviderContainer container;
  late _FakeReceiptImagePicker receiptPicker;
  late _FakeReceiptOcrService receiptOcr;
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    receiptPicker = _FakeReceiptImagePicker();
    receiptOcr = _FakeReceiptOcrService();
    db =
        await binding.runAsync(
          () async => AppDatabase.forTesting(NativeDatabase.memory()),
        ) ??
        AppDatabase.forTesting(NativeDatabase.memory());
    container = ProviderContainer(
      overrides: [
        databaseProvider.overrideWithValue(db),
        receiptImagePickerProvider.overrideWithValue(receiptPicker),
        receiptOcrServiceProvider.overrideWithValue(receiptOcr),
        receiptOcrSupportedProvider.overrideWith((ref) => receiptOcr.supported),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await binding.runAsync(db.close);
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
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// Monta as mesmas rotas do app para os botoes navegarem de verdade.
  /// A janela e alta o bastante para o ListView construir os botoes do rodape
  /// do editor ('Adicionar'/'Salvar alterações') sem precisar rolar.
  Future<void> pumpRouted(
    WidgetTester tester,
    Widget home, {
    Size viewportSize = const Size(1200, 1600),
  }) async {
    tester.view.physicalSize = viewportSize;
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      routes: [
        GoRoute(path: '/', builder: (_, _) => home),
        GoRoute(
          path: '/nova-transacao',
          builder: (_, state) => TransactionEditorScreen(
            initialType: state.uri.queryParameters['tipo'],
          ),
        ),
        GoRoute(
          path: '/nova-transacao/:id',
          builder: (_, state) =>
              TransactionEditorScreen(txId: state.pathParameters['id']),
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
  }

  Future<void> scrollUntilVisible(WidgetTester tester, Finder finder) async {
    for (var i = 0; i < 26 && !finder.evaluate().isNotEmpty; i++) {
      if (find.byType(Scrollable).evaluate().isEmpty) {
        await flushAsync(tester);
        if (find.byType(Scrollable).evaluate().isEmpty) break;
      }
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -220));
      await settle(tester, 4);
    }
    await flushAsync(tester);
  }

  /// Conta, categoria e um lancamento no mes corrente para as telas terem dados.
  Future<void> seedBasics() async {
    final now = DateTime.now();
    final acc = await seedAccount(
      db,
      id: 'a',
      name: 'Carteira',
      initialBalance: 150000,
    );
    final food = await seedCategory(db, 'Mercado');
    await seedTx(
      db,
      accountId: acc,
      type: kExpense,
      amount: 8990,
      categoryId: food,
      description: 'Compra do mes',
      date: DateTime(now.year, now.month, 2, 10),
    );
  }

  testBtn('FAB do shell abre o editor de nova transacao', (tester) async {
    await seedBasics();
    await pumpRouted(tester, const AppShell());

    await tester.tap(find.byTooltip('Nova transação'));
    await flushAsync(tester);

    expect(find.text('Nova transação'), findsOneWidget);
    expect(find.text('Valor'), findsOneWidget);
    expect(find.text('Adicionar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testBtn('shell desktop apresenta a marca FinaMind no menu', (tester) async {
    await seedBasics();
    await pumpRouted(tester, const AppShell());

    expect(find.bySemanticsLabel('Logotipo FinaMind'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testBtn('drawer móvel apresenta a marca FinaMind', (tester) async {
    await seedBasics();
    await pumpRouted(
      tester,
      const AppShell(),
      viewportSize: const Size(480, 800),
    );
    expect(find.byKey(const ValueKey('finamind-mark-mobile')), findsOneWidget);
    expect(find.text('FinaMind'), findsOneWidget);

    await tester.tap(find.byTooltip('Abrir navegação'));
    await flushAsync(tester);

    expect(find.text('FinaMind'), findsWidgets);
    expect(find.text('Lista de compras'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testBtn('na aba Transacoes o FAB ainda abre o editor', (tester) async {
    await seedBasics();
    await pumpRouted(tester, const AppShell());

    container.read(shellTabProvider.notifier).state = 1;
    await flushAsync(tester);
    await tester.tap(find.byTooltip('Nova transação'));
    await flushAsync(tester);

    expect(find.text('Nova transação'), findsOneWidget);
    expect(find.text('Adicionar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testBtn('toque numa transacao da lista abre o editor preenchido', (
    tester,
  ) async {
    await seedBasics();
    await pumpRouted(tester, const TransactionsScreen());

    expect(find.text('Compra do mes'), findsOneWidget);
    await tester.tap(find.text('Compra do mes'));
    await flushAsync(tester);

    expect(find.text('Editar transação'), findsOneWidget);
    expect(find.text('Salvar alterações'), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Compra do mes'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testBtn('toque numa movimentacao recente do panorama abre o editor', (
    tester,
  ) async {
    await seedBasics();
    await pumpRouted(tester, const DashboardScreen());

    await scrollUntilVisible(tester, find.text('Compra do mes'));
    await tester.tap(find.text('Compra do mes'));
    await flushAsync(tester);

    expect(find.text('Editar transação'), findsOneWidget);
    expect(find.text('Salvar alterações'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testBtn('atalhos Gasto e Transferir abrem o editor no tipo certo', (
    tester,
  ) async {
    await seedBasics();
    await pumpRouted(tester, const DashboardScreen());

    await tester.tap(find.text('Gasto'));
    await flushAsync(tester);
    expect(find.text('Categoria'), findsOneWidget);
    expect(find.text('Adicionar'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await pumpRouted(tester, const DashboardScreen());
    await tester.tap(find.text('Transferir'));
    await flushAsync(tester);
    expect(find.text('Conta de destino'), findsOneWidget);
    expect(find.text('Adicionar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testBtn('editor permite repartir um gasto entre receitas registradas', (
    tester,
  ) async {
    final accountId = await seedAccount(db, id: 'origin-account');
    await seedCategory(db, 'Mercado');
    await seedCategory(db, 'Benefícios', type: kIncome);
    await seedTx(
      db,
      id: 'bolsa-familia',
      accountId: accountId,
      type: kIncome,
      amount: 10000,
      description: 'Bolsa Família',
    );
    await pumpRouted(tester, const TransactionEditorScreen());
    await flushAsync(tester);

    expect(find.text('De onde veio o dinheiro? (opcional)'), findsOneWidget);
    await tester.tap(find.text('Categoria'));
    await flushAsync(tester);
    await tester.tap(find.text('Mercado').last);
    await flushAsync(tester);

    final expenseField = find.byWidgetPredicate(
      (widget) =>
          widget is TextField && widget.decoration?.labelText == 'Valor',
    );
    await tester.enterText(expenseField, '4000');
    await tester.tap(find.text('Receita de origem'));
    await flushAsync(tester);
    await tester.tap(find.textContaining('Bolsa Família').last);
    await tester.enterText(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.labelText == 'Parte paga por esta receita',
      ),
      '4000',
    );
    await tester.tap(find.text('Adicionar origem'));
    await flushAsync(tester);

    expect(find.text('Bolsa Família'), findsWidgets);
    expect(find.textContaining('Atribuído'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testBtn('editor cria fonte e a associa ao recebimento', (tester) async {
    await seedBasics();
    await seedCategory(db, 'Salário', type: kIncome);
    await pumpRouted(tester, const AppShell());
    await tester.tap(find.text('Receita').first);
    await flushAsync(tester);

    await tester.tap(find.text('Criar fonte de renda'));
    await flushAsync(tester);
    await tester.enterText(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.labelText == 'Nome da fonte',
      ),
      'Bolsa Família',
    );
    await tester.tap(find.text('Criar').last);
    await flushAsync(tester);

    await tester.tap(find.text('Categoria (receita)'));
    await flushAsync(tester);
    await tester.tap(find.text('Salário').last);
    final amountField = find.byWidgetPredicate(
      (widget) =>
          widget is TextField && widget.decoration?.labelText == 'Valor',
    );
    await tester.enterText(amountField, '600');
    await tester.tap(find.text('Adicionar'));
    await flushAsync(tester);

    final transactions = await tester.runAsync(
      () => db.watchTransactions(type: kIncome).first,
    );
    expect(transactions, hasLength(1));
    expect(transactions!.single.incomeSourceId, isNotNull);
    final sources = await tester.runAsync(() => db.watchFundingSources().first);
    expect(sources!.single.name, 'Bolsa Família');
    expect(tester.takeException(), isNull);
  });

  testBtn('editor sugere campos do texto do recibo para revisão', (
    tester,
  ) async {
    await seedBasics();
    await seedCategory(db, 'Alimentação', type: kExpense);
    await pumpRouted(tester, const AppShell());
    await tester.tap(find.byTooltip('Nova transação'));
    await flushAsync(tester);

    await tester.tap(find.text('Importar texto do recibo'));
    await flushAsync(tester);
    await tester.enterText(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.labelText == 'Texto do recibo',
      ),
      'PADARIA CENTRAL\nData: 19/12/2026\nTOTAL R\$ 12,50',
    );
    await tester.tap(find.text('Preencher campos'));
    await flushAsync(tester);

    final description = tester.widget<TextField>(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField && widget.decoration?.labelText == 'Descrição',
      ),
    );
    final amount = tester.widget<TextField>(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField && widget.decoration?.labelText == 'Valor',
      ),
    );
    final notes = tester.widget<TextField>(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.labelText == 'Observações (opcional)',
      ),
    );
    expect(description.controller!.text, 'PADARIA CENTRAL');
    expect(amount.controller!.text, '12,50');
    expect(notes.controller!.text, isEmpty);
    expect(find.text('19 de dezembro de 2026'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testBtn('editor anexa foto local ao salvar a despesa', (tester) async {
    await seedBasics();
    await pumpRouted(tester, const AppShell());
    await tester.tap(find.byTooltip('Nova transação'));
    await flushAsync(tester);

    await tester.tap(find.text('Anexar foto do recibo'));
    await flushAsync(tester);
    await tester.tap(find.text('Escolher foto'));
    await flushAsync(tester);
    expect(find.text('Trocar foto do recibo'), findsOneWidget);

    await tester.enterText(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField && widget.decoration?.labelText == 'Valor',
      ),
      '12,50',
    );
    await tester.tap(find.text('Categoria').last);
    await flushAsync(tester);
    await tester.tap(find.text('Mercado').last);
    await scrollUntilVisible(tester, find.text('Adicionar'));
    await tester.tap(find.text('Adicionar'));
    await flushAsync(tester);

    final expenses = await tester.runAsync(
      () => db.watchTransactions(type: kExpense).first,
    );
    final saved = expenses!.singleWhere((tx) => tx.amount == 1250);
    final attachment = await tester.runAsync(
      () => db.watchReceiptAttachment(saved.id).first,
    );
    expect(attachment?.imageBytes, receiptPicker.image.bytes);
    expect(attachment?.mimeType, receiptPicker.image.mimeType);
    expect(tester.takeException(), isNull);
  });

  testBtn('editor mostra mensagem quando o seletor de foto falha', (
    tester,
  ) async {
    await seedBasics();
    receiptPicker.error = StateError('falha de teste');
    await pumpRouted(tester, const AppShell());
    await tester.tap(find.byTooltip('Nova transação'));
    await flushAsync(tester);

    await tester.tap(find.text('Anexar foto do recibo'));
    await flushAsync(tester);
    await tester.tap(find.text('Escolher foto'));
    await flushAsync(tester);

    expect(
      find.text('Não foi possível selecionar a foto. Tente novamente.'),
      findsOneWidget,
    );
    expect(find.text('Trocar foto do recibo'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testBtn('editor salva texto do recibo nas observações só com opção marcada', (
    tester,
  ) async {
    await seedBasics();
    await seedCategory(db, 'Alimentação', type: kExpense);
    await pumpRouted(
      tester,
      const TransactionEditorScreen(initialType: 'despesa'),
    );

    await tester.tap(find.text('Importar texto do recibo'));
    await flushAsync(tester);
    const receiptText = 'PADARIA CENTRAL\nTOTAL R\$ 12,50';
    await tester.enterText(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.labelText == 'Texto do recibo',
      ),
      receiptText,
    );
    await tester.tap(find.text('Salvar texto integral nas observações'));
    await tester.tap(find.text('Preencher campos'));
    await flushAsync(tester);

    final notes = tester.widget<TextField>(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.labelText == 'Observações (opcional)',
      ),
    );
    expect(notes.controller!.text, contains(receiptText));
    expect(tester.takeException(), isNull);
  });

  testBtn('OCR da foto sugere campos e exige revisão antes de salvar', (
    tester,
  ) async {
    await seedBasics();
    final transactionsBeforeOcr = await tester.runAsync(
      () => db.watchTransactions(type: kExpense).first,
    );
    receiptOcr.supported = true;
    receiptOcr.text = 'MERCADO DO BAIRRO\n20/12/2026\nTOTAL R\$ 31,90';
    await pumpRouted(
      tester,
      const TransactionEditorScreen(initialType: 'despesa'),
    );

    await tester.tap(find.text('Anexar foto do recibo'));
    await flushAsync(tester);
    await tester.tap(find.text('Escolher foto'));
    await flushAsync(tester);
    await tester.tap(find.text('Ler texto da foto'));
    await flushAsync(tester);

    expect(find.text('Texto do recibo'), findsNWidgets(2));
    final reviewedText = tester.widget<TextField>(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.labelText == 'Texto do recibo',
      ),
    );
    expect(reviewedText.controller!.text, receiptOcr.text);
    await tester.tap(find.text('Preencher campos'));
    await flushAsync(tester);

    final description = tester.widget<TextField>(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField && widget.decoration?.labelText == 'Descrição',
      ),
    );
    final amount = tester.widget<TextField>(
      find.byWidgetPredicate(
        (widget) =>
            widget is TextField && widget.decoration?.labelText == 'Valor',
      ),
    );
    expect(description.controller!.text, 'MERCADO DO BAIRRO');
    expect(amount.controller!.text, '31,90');
    final savedTransactions = await tester.runAsync(
      () => db.watchTransactions(type: kExpense).first,
    );
    expect(savedTransactions, hasLength(transactionsBeforeOcr!.length));
    expect(receiptOcr.receivedBytes, receiptPicker.image.bytes);
    expect(tester.takeException(), isNull);
  });

  testBtn('atalho Nova meta troca para a aba Metas', (tester) async {
    await seedBasics();
    await pumpRouted(tester, const AppShell());
    expect(container.read(shellTabProvider), 0);
    expect(find.byTooltip('Nova transação'), findsOneWidget);

    await tester.tap(find.text('Nova meta'));
    await flushAsync(tester);

    expect(container.read(shellTabProvider), 3);
    expect(find.byTooltip('Nova transação'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testBtn('tela de Transacoes nao tem FAB proprio (evita botao duplicado)', (
    tester,
  ) async {
    await seedBasics();
    await pumpRouted(tester, const TransactionsScreen());

    expect(find.byType(FloatingActionButton), findsNothing);
    expect(tester.takeException(), isNull);
  });
}

class _FakeReceiptImagePicker implements ReceiptImagePicker {
  Object? error;

  final image = PickedReceiptImage(
    bytes: Uint8List.fromList([1, 2, 3]),
    mimeType: 'image/jpeg',
  );

  @override
  Future<PickedReceiptImage?> pick(ReceiptImageSource source) async {
    if (error case final error?) throw error;
    return image;
  }
}

class _FakeReceiptOcrService implements ReceiptOcrService {
  bool supported = false;
  Object? error;
  String text = '';
  Uint8List? receivedBytes;

  @override
  Future<String> recognize(Uint8List imageBytes) async {
    receivedBytes = imageBytes;
    if (error case final error?) throw error;
    return text;
  }
}
