import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../data/receipt_image_picker.dart';
import '../../data/receipt_ocr.dart';
import '../../data/receipt_text_parser.dart';
import '../../ui/common.dart';

class TransactionEditorScreen extends ConsumerStatefulWidget {
  final String? txId;

  /// Tipo já selecionado ao criar: 'receita', 'despesa' (padrão) ou 'transferencia'.
  final String? initialType;

  const TransactionEditorScreen({super.key, this.txId, this.initialType});

  @override
  ConsumerState<TransactionEditorScreen> createState() =>
      _TransactionEditorScreenState();
}

class _TransactionEditorScreenState
    extends ConsumerState<TransactionEditorScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _notesController = TextEditingController();
  final _fundingAmountController = TextEditingController();
  final List<FundingAllocationInput> _fundingAllocations = [];
  Uint8List? _receiptImageBytes;
  String _receiptMimeType = 'image/*';
  bool _receiptImageChanged = false;
  bool _readingReceipt = false;

  late String _typeKey;
  String? _accountId;
  String? _toAccountId;
  String? _categoryId;
  String? _incomeSourceId;
  String? _fundingSourceId;
  DateTime _date = DateTime.now();
  bool _loadedFromDb = false;

  @override
  void initState() {
    super.initState();
    _typeKey = switch (widget.initialType) {
      'receita' => kIncome,
      'transferencia' => kTransfer,
      _ => kExpense,
    };
    _loadIfEditing();
  }

  Future<void> _loadIfEditing() async {
    if (widget.txId == null) return;
    final db = ref.read(databaseProvider);
    final tx = await (db
        .watchTransactions(limit: 2000)
        .first
        .then((list) => list.where((t) => t.id == widget.txId).firstOrNull));
    if (tx == null || !mounted) return;

    _amountController.text = '';
    MoneyField.format((tx.amount).toString(), _amountController);
    _descriptionController.text = tx.description;
    _notesController.text = tx.notes;
    _accountId = tx.accountId;
    _toAccountId = tx.toAccountId;
    _categoryId = tx.categoryId;
    _incomeSourceId = tx.incomeSourceId;
    _date = tx.date;
    _setType(tx.type);
    _fundingAllocations.addAll(
      (await db.watchFundingAllocations(tx.id).first).map(
        (row) => FundingAllocationInput(
          incomeTransactionId: row.incomeTransactionId,
          amount: row.amount,
        ),
      ),
    );
    final attachment = await db.watchReceiptAttachment(tx.id).first;
    _receiptImageBytes = attachment?.imageBytes;
    _receiptMimeType = attachment?.mimeType ?? 'image/*';
    setState(() => _loadedFromDb = true);
  }

  void _setType(String type) {
    if (type != kExpense && _fundingAllocations.isNotEmpty) {
      showAppSnack(
        context,
        'Remova as origens atribuídas antes de mudar o tipo desta despesa.',
        error: true,
      );
      return;
    }
    _typeKey = type;
    if (type != kIncome) _incomeSourceId = null;
    if (type != kTransfer) _toAccountId = null;
    if (type == kTransfer) _categoryId = null;
  }

  Future<void> _addFundingAllocation(List<Tx> sources) async {
    final sourceId = _fundingSourceId;
    if (sourceId == null) {
      showAppSnack(context, 'Escolha uma receita de origem.', error: true);
      return;
    }
    final amount = MoneyField.centsOf(_fundingAmountController);
    if (amount <= 0) {
      showAppSnack(
        context,
        'Informe o valor atribuído a esta origem.',
        error: true,
      );
      return;
    }
    if (_fundingAllocations.any((row) => row.incomeTransactionId == sourceId)) {
      showAppSnack(
        context,
        'Essa receita já está na lista de origens.',
        error: true,
      );
      return;
    }
    final available = await ref
        .read(databaseProvider)
        .availableFundingCents(
          sourceId,
          excludingExpenseTransactionId: widget.txId,
        );
    if (!mounted) return;
    if (amount > available) {
      showAppSnack(
        context,
        'A receita tem ${Formats.money(available)} disponíveis para atribuir.',
        error: true,
      );
      return;
    }
    setState(() {
      _fundingAllocations.add(
        FundingAllocationInput(incomeTransactionId: sourceId, amount: amount),
      );
      _fundingSourceId = null;
      _fundingAmountController.clear();
    });
  }

  void _removeFundingAllocation(FundingAllocationInput allocation) {
    setState(() => _fundingAllocations.remove(allocation));
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descriptionController.dispose();
    _notesController.dispose();
    _fundingAmountController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _createIncomeSource() async {
    var typedName = '';
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Nova fonte de renda'),
          content: TextField(
            autofocus: true,
            maxLength: 80,
            decoration: const InputDecoration(
              labelText: 'Nome da fonte',
              hintText: 'Ex.: Salário, Bolsa Família, benefício CDL',
            ),
            onChanged: (value) =>
                setDialogState(() => typedName = value.trim()),
            onSubmitted: (value) =>
                Navigator.of(dialogContext).pop(value.trim()),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(typedName),
              child: const Text('Criar'),
            ),
          ],
        ),
      ),
    );
    if (name == null || !mounted) return;
    try {
      final source = await ref.read(databaseProvider).createIncomeSource(name);
      if (!mounted) return;
      setState(() => _incomeSourceId = source.id);
      showAppSnack(context, 'Fonte de renda criada');
    } on ArgumentError catch (error) {
      if (mounted) {
        showAppSnack(
          context,
          error.message?.toString() ?? 'Confira o nome da fonte.',
          error: true,
        );
      }
    }
  }

  Future<void> _importReceiptText() async {
    await _reviewReceiptText();
  }

  Future<void> _reviewReceiptText({String initialText = ''}) async {
    final result = await showDialog<({String text, bool saveRawText})>(
      context: context,
      builder: (dialogContext) => _ReceiptTextDialog(initialText: initialText),
    );
    if (result == null || !mounted) return;
    final rawText = result.text.trim();
    if (rawText.isEmpty) return;

    final receipt = ReceiptTextParser.parse(rawText);
    if (receipt.merchant == null &&
        receipt.date == null &&
        receipt.amountCents == null) {
      showAppSnack(
        context,
        'Não encontrei comércio, data ou total claro. Confira os campos manualmente.',
        error: true,
      );
      if (result.saveRawText) _appendReceiptText(rawText);
      return;
    }

    setState(() {
      if (receipt.merchant != null) {
        _descriptionController.text = receipt.merchant!;
      }
      if (receipt.amountCents != null) {
        MoneyField.format(receipt.amountCents.toString(), _amountController);
      }
      if (receipt.date != null) _date = receipt.date!;
      if (result.saveRawText) _appendReceiptText(rawText);
    });
    showAppSnack(
      context,
      'Sugestões preenchidas. Confira e ajuste os campos antes de adicionar.',
    );
  }

  Future<void> _readReceiptPhoto() async {
    final imageBytes = _receiptImageBytes;
    if (imageBytes == null || _readingReceipt) return;
    setState(() => _readingReceipt = true);
    try {
      final rawText = await ref
          .read(receiptOcrServiceProvider)
          .recognize(imageBytes);
      if (!mounted) return;
      if (rawText.trim().isEmpty) {
        showAppSnack(
          context,
          'Não consegui ler o recibo. Confira a foto ou preencha os campos manualmente.',
          error: true,
        );
        return;
      }
      await _reviewReceiptText(initialText: rawText);
    } catch (_) {
      if (mounted) {
        showAppSnack(
          context,
          'Não foi possível ler a foto neste aparelho. Você ainda pode preencher os campos ou importar o texto manualmente.',
          error: true,
        );
      }
    } finally {
      if (mounted) setState(() => _readingReceipt = false);
    }
  }

  Future<void> _pickReceiptImage() async {
    final source = await showModalBottomSheet<ReceiptImageSource>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Tirar foto'),
              onTap: () => Navigator.of(context).pop(ReceiptImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Escolher foto'),
              onTap: () =>
                  Navigator.of(context).pop(ReceiptImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null || !mounted) return;
    try {
      final picked = await ref.read(receiptImagePickerProvider).pick(source);
      if (picked == null || !mounted) return;
      if (picked.bytes.isEmpty) {
        showAppSnack(context, 'A foto selecionada está vazia.', error: true);
        return;
      }
      if (picked.bytes.length > maxReceiptAttachmentBytes) {
        showAppSnack(context, 'A foto deve ter no máximo 8 MB.', error: true);
        return;
      }
      setState(() {
        _receiptImageBytes = picked.bytes;
        _receiptMimeType = picked.mimeType;
        _receiptImageChanged = true;
      });
    } catch (_) {
      if (mounted) {
        showAppSnack(
          context,
          'Não foi possível selecionar a foto. Tente novamente.',
          error: true,
        );
      }
    }
  }

  void _removeReceiptImage() {
    setState(() {
      _receiptImageBytes = null;
      _receiptImageChanged = true;
    });
  }

  void _appendReceiptText(String rawText) {
    final existing = _notesController.text.trim();
    _notesController.text = existing.isEmpty
        ? 'Texto do recibo:\n$rawText'
        : '$existing\n\nTexto do recibo:\n$rawText';
  }

  Future<void> _save() async {
    final db = ref.read(databaseProvider);
    if (!_formKey.currentState!.validate()) return;

    final amount = MoneyField.centsOf(_amountController);
    if (amount <= 0) {
      showAppSnack(context, 'Informe um valor maior que zero.', error: true);
      return;
    }
    final accountId = _accountId;
    if (accountId == null || accountId.isEmpty) {
      showAppSnack(context, 'Escolha uma conta.', error: true);
      return;
    }
    if (_typeKey == kTransfer &&
        (_toAccountId == null || _toAccountId == accountId)) {
      showAppSnack(
        context,
        'Escolha uma conta de destino diferente.',
        error: true,
      );
      return;
    }
    if (_typeKey != kTransfer && _categoryId == null) {
      showAppSnack(context, 'Escolha uma categoria.', error: true);
      return;
    }

    final id = _loadedFromDb && widget.txId != null ? widget.txId! : newId();
    try {
      await db.saveTransactionWithFundingAllocations(
        TransactionsCompanion.insert(
          id: id,
          accountId: accountId,
          toAccountId: Value(_toAccountId),
          categoryId: Value(_typeKey == kTransfer ? null : _categoryId),
          incomeSourceId: Value(_typeKey == kIncome ? _incomeSourceId : null),
          type: _typeKey,
          amount: amount,
          description: Value(_descriptionController.text.trim()),
          notes: Value(_notesController.text.trim()),
          date: _date,
          createdAt: Value(DateTime.now()),
        ),
        id: id,
        allocations: _typeKey == kExpense ? _fundingAllocations : const [],
        receiptAttachment: _receiptImageChanged && _receiptImageBytes != null
            ? ReceiptAttachmentInput(
                imageBytes: _receiptImageBytes!,
                mimeType: _receiptMimeType,
              )
            : null,
        removeReceiptAttachment:
            _receiptImageChanged && _receiptImageBytes == null,
      );
    } on ArgumentError catch (error) {
      if (mounted) {
        showAppSnack(
          context,
          error.message?.toString() ?? 'Confira as origens do gasto.',
          error: true,
        );
      }
      return;
    }

    if (!mounted) return;
    Navigator.of(context).pop();
    showAppSnack(
      context,
      _loadedFromDb ? 'Transação atualizada' : 'Transação adicionada',
    );
  }

  Future<void> _delete() async {
    if (widget.txId == null) return;
    final ok = await confirmDialog(
      context,
      title: 'Excluir transação?',
      message: 'Essa ação não pode ser desfeita.',
    );
    if (!ok || widget.txId == null) return;
    try {
      await ref.read(databaseProvider).softDelete('transactions', widget.txId!);
    } on ArgumentError catch (error) {
      if (mounted) {
        showAppSnack(
          context,
          error.message?.toString() ?? 'Não foi possível excluir a receita.',
          error: true,
        );
      }
      return;
    }
    if (!mounted) return;
    Navigator.of(context).pop();
    showAppSnack(context, 'Transação excluída');
  }

  @override
  Widget build(BuildContext context) {
    final canReadReceiptPhoto = ref.watch(receiptOcrSupportedProvider);
    final accounts = ref.watch(accountsProvider).value ?? const <Account>[];
    final categories =
        ref.watch(categoriesProvider).value ?? const <Category>[];
    final fundingIncomeTransactions =
        ref.watch(fundingIncomeTransactionsProvider).value ?? const <Tx>[];
    final incomeSources =
        ref.watch(incomeSourcesProvider).value ?? const <IncomeSource>[];

    if (widget.txId != null && !_loadedFromDb) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    // Pilota a conta padrão (padrão do mês).
    if (_accountId == null && accounts.isNotEmpty) {
      final def =
          accounts.where((a) => a.isDefault).firstOrNull ?? accounts.first;
      _accountId = def.id;
    }

    final allowedCategories = categories
        .where((c) => c.type == _typeKey)
        .toList();
    if (_categoryId != null &&
        _typeKey != kTransfer &&
        !allowedCategories.any((c) => c.id == _categoryId)) {
      _categoryId = allowedCategories.firstOrNull?.id;
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(_loadedFromDb ? 'Editar transação' : 'Nova transação'),
        actions: [
          if (_loadedFromDb)
            IconButton(
              onPressed: _delete,
              icon: const Icon(Icons.delete_outline_rounded),
              color: Theme.of(context).colorScheme.error,
            ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            AppRoleSelector(
              type: _typeKey,
              onChanged: (t) => setState(() => _setType(t)),
            ),
            const SizedBox(height: 20),
            Row(
              children: [Expanded(child: _AmountSummary(type: _typeKey))],
            ),
            const SizedBox(height: 12),
            MoneyField(
              label: 'Valor',
              controller: _amountController,
              margin: const EdgeInsets.only(bottom: 14),
            ),
            TextField(
              controller: _descriptionController,
              decoration: const InputDecoration(
                labelText: 'Descrição',
                hintText: 'Ex.: Supermercado, salário...',
                prefixIcon: Icon(Icons.edit_note_rounded),
              ),
            ),
            if (_typeKey == kExpense) ...[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _importReceiptText,
                  icon: const Icon(Icons.receipt_long_outlined),
                  label: const Text('Importar texto do recibo'),
                ),
              ),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: _pickReceiptImage,
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: Text(
                    _receiptImageBytes == null
                        ? 'Anexar foto do recibo'
                        : 'Trocar foto do recibo',
                  ),
                ),
              ),
              if (_receiptImageBytes case final imageBytes?) ...[
                const SizedBox(height: 6),
                Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(maxHeight: 220),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Image.memory(
                    imageBytes,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Não foi possível exibir esta foto.'),
                    ),
                  ),
                ),
                if (canReadReceiptPhoto)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _readingReceipt ? null : _readReceiptPhoto,
                      icon: _readingReceipt
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.document_scanner_outlined),
                      label: Text(
                        _readingReceipt
                            ? 'Lendo recibo...'
                            : 'Ler texto da foto',
                      ),
                    ),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _removeReceiptImage,
                    icon: const Icon(Icons.delete_outline_rounded),
                    label: const Text('Remover foto'),
                  ),
                ),
              ],
            ],
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: _accountId,
              decoration: const InputDecoration(
                labelText: 'Conta',
                prefixIcon: Icon(Icons.account_balance_wallet_rounded),
              ),
              items: [
                for (final a in accounts)
                  DropdownMenuItem(
                    value: a.id,
                    child: Row(
                      children: [
                        Icon(AccountIcons.byType(a.type), size: 18),
                        const SizedBox(width: 8),
                        Text(a.name),
                        if (a.isDefault) ...[
                          const SizedBox(width: 6),
                          const Icon(
                            Icons.star_rounded,
                            size: 14,
                            color: AppColors.warning,
                          ),
                        ],
                      ],
                    ),
                  ),
              ],
              onChanged: (v) => setState(() => _accountId = v),
            ),
            if (_typeKey == kTransfer) ...[
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _toAccountId,
                decoration: const InputDecoration(
                  labelText: 'Conta de destino',
                  prefixIcon: Icon(Icons.arrow_forward_rounded),
                ),
                items: [
                  for (final a in accounts.where((a) => a.id != _accountId))
                    DropdownMenuItem(value: a.id, child: Text(a.name)),
                ],
                onChanged: (v) => setState(() => _toAccountId = v),
              ),
            ] else ...[
              const SizedBox(height: 14),
              DropdownButtonFormField<String>(
                initialValue: _categoryId,
                decoration: InputDecoration(
                  labelText: _typeKey == kIncome
                      ? 'Categoria (receita)'
                      : 'Categoria',
                  prefixIcon: const Icon(Icons.category_outlined),
                ),
                items: [
                  for (final c in allowedCategories)
                    DropdownMenuItem(
                      value: c.id,
                      child: Row(
                        children: [
                          CategoryAvatar(
                            icon: c.icon,
                            color: c.color,
                            size: 24,
                          ),
                          const SizedBox(width: 10),
                          Text(c.name),
                        ],
                      ),
                    ),
                ],
                onChanged: (v) => setState(() => _categoryId = v),
              ),
              if (_typeKey == kIncome) ...[
                const SizedBox(height: 18),
                DropdownButtonFormField<String>(
                  initialValue:
                      incomeSources.any(
                        (source) => source.id == _incomeSourceId,
                      )
                      ? _incomeSourceId
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Fonte de renda (opcional)',
                    prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                  ),
                  items: [
                    for (final source in incomeSources)
                      DropdownMenuItem(
                        value: source.id,
                        child: Text(source.name),
                      ),
                  ],
                  onChanged: (value) => setState(() => _incomeSourceId = value),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: _createIncomeSource,
                    icon: const Icon(Icons.add),
                    label: const Text('Criar fonte de renda'),
                  ),
                ),
              ],
              if (_typeKey == kExpense) ...[
                const SizedBox(height: 22),
                Text(
                  'De onde veio o dinheiro? (opcional)',
                  style: Theme.of(context).textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  'Escolha as receitas que pagaram este gasto. Se preencher, os valores precisam fechar a despesa.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 10),
                if (fundingIncomeTransactions.isEmpty)
                  const Text(
                    'Registre uma receita para poder atribuí-la a este gasto.',
                  )
                else ...[
                  DropdownButtonFormField<String>(
                    initialValue:
                        fundingIncomeTransactions.any(
                          (row) => row.id == _fundingSourceId,
                        )
                        ? _fundingSourceId
                        : null,
                    decoration: const InputDecoration(
                      labelText: 'Receita de origem',
                      prefixIcon: Icon(Icons.account_balance_wallet_outlined),
                    ),
                    items: [
                      for (final source in fundingIncomeTransactions)
                        DropdownMenuItem(
                          value: source.id,
                          child: Text(
                            '${source.description.isEmpty ? Formats.fullDate(source.date) : source.description} • ${Formats.money(source.amount)}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (value) =>
                        setState(() => _fundingSourceId = value),
                  ),
                  const SizedBox(height: 10),
                  MoneyField(
                    label: 'Parte paga por esta receita',
                    controller: _fundingAmountController,
                    margin: EdgeInsets.zero,
                  ),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () =>
                          _addFundingAllocation(fundingIncomeTransactions),
                      icon: const Icon(Icons.add),
                      label: const Text('Adicionar origem'),
                    ),
                  ),
                  for (final allocation in _fundingAllocations)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.call_received_rounded),
                      title: Text(
                        fundingIncomeTransactions
                                .where(
                                  (row) =>
                                      row.id == allocation.incomeTransactionId,
                                )
                                .map((row) => row.description)
                                .firstOrNull ??
                            'Receita removida',
                      ),
                      subtitle: Text(Formats.money(allocation.amount)),
                      trailing: IconButton(
                        tooltip: 'Remover origem',
                        onPressed: () => _removeFundingAllocation(allocation),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ),
                  if (_fundingAllocations.isNotEmpty)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Atribuído ${Formats.money(_fundingAllocations.fold<int>(0, (sum, item) => sum + item.amount))} de ${Formats.money(MoneyField.centsOf(_amountController))}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                ],
              ],
            ],
            const SizedBox(height: 14),
            InkWell(
              onTap: _pickDate,
              borderRadius: BorderRadius.circular(14),
              child: InputDecorator(
                decoration: const InputDecoration(
                  labelText: 'Data',
                  prefixIcon: Icon(Icons.calendar_today_rounded),
                ),
                child: Text(
                  Formats.fullDate(_date),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _notesController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Observações (opcional)',
                prefixIcon: Icon(Icons.notes_rounded),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _save,
              child: Text(_loadedFromDb ? 'Salvar alterações' : 'Adicionar'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReceiptTextDialog extends StatefulWidget {
  const _ReceiptTextDialog({this.initialText = ''});

  final String initialText;

  @override
  State<_ReceiptTextDialog> createState() => _ReceiptTextDialogState();
}

class _ReceiptTextDialogState extends State<_ReceiptTextDialog> {
  late final _controller = TextEditingController(text: widget.initialText);
  bool _saveRawText = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Texto do recibo'),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextField(
          controller: _controller,
          autofocus: true,
          minLines: 5,
          maxLines: 10,
          maxLength: 12000,
          decoration: const InputDecoration(
            labelText: 'Texto do recibo',
            hintText:
                'Cole ou digite o texto para sugerir os campos da despesa',
            alignLabelWithHint: true,
          ),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _saveRawText,
          onChanged: (value) => setState(() => _saveRawText = value ?? false),
          title: const Text('Salvar texto integral nas observações'),
          subtitle: const Text(
            'As observações podem entrar na sincronização opcional.',
          ),
          controlAffinity: ListTileControlAffinity.leading,
        ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancelar'),
      ),
      FilledButton(
        onPressed: () => Navigator.of(context)
            .pop((text: _controller.text.trim(), saveRawText: _saveRawText)),
        child: const Text('Preencher campos'),
      ),
    ],
  );
}

class _AmountSummary extends StatelessWidget {
  final String type;

  const _AmountSummary({required this.type});

  @override
  Widget build(BuildContext context) {
    final color = type == kIncome
        ? AppColors.income
        : type == kTransfer
        ? AppColors.transfer
        : AppColors.expense;
    final label = type == kIncome
        ? 'Registrando receita'
        : type == kTransfer
        ? 'Registrando transferência'
        : 'Registrando despesa';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            type == kIncome
                ? Icons.arrow_upward_rounded
                : type == kTransfer
                ? Icons.swap_horiz_rounded
                : Icons.arrow_downward_rounded,
            size: 20,
            color: color,
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}
