import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/database.dart';
import '../../data/providers.dart';

class ShoppingListScreen extends ConsumerStatefulWidget {
  const ShoppingListScreen({super.key});

  @override
  ConsumerState<ShoppingListScreen> createState() => _ShoppingListScreenState();
}

class _ShoppingListScreenState extends ConsumerState<ShoppingListScreen> {
  final _name = TextEditingController();
  final _quantity = TextEditingController(text: '1');
  bool _showDone = true;

  void _showError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Não foi possível atualizar a lista: $error')),
    );
  }

  Future<void> _setChecked(String id, bool checked) async {
    try {
      await ref.read(databaseProvider).setShoppingItemChecked(id, checked);
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _deleteItem(String id) async {
    try {
      await ref.read(databaseProvider).deleteShoppingItem(id);
    } catch (error) {
      _showError(error);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    super.dispose();
  }

  Future<void> _addItem() async {
    try {
      await ref
          .read(databaseProvider)
          .saveShoppingItem(name: _name.text, quantity: _quantity.text);
      _name.clear();
      _quantity.text = '1';
      if (mounted) FocusScope.of(context).requestFocus(FocusNode());
    } catch (error) {
      _showError(
        error is ArgumentError ? error.message ?? 'Confira o item.' : error,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final itemsAsync = ref.watch(shoppingItemsProvider);
    final items = itemsAsync.value ?? const <ShoppingListItem>[];
    final pending = items.where((item) => !item.checked).length;
    final visibleItems = items
        .where((item) => _showDone || !item.checked)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Lista de compras'),
        actions: [
          IconButton(
            tooltip: _showDone ? 'Ocultar comprados' : 'Mostrar comprados',
            onPressed: () => setState(() => _showDone = !_showDone),
            icon: Icon(
              _showDone
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$pending ${pending == 1 ? 'item pendente' : 'itens pendentes'}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: TextField(
                            key: const ValueKey('shopping_name'),
                            controller: _name,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: const InputDecoration(
                              labelText: 'O que comprar?',
                              prefixIcon: Icon(Icons.shopping_bag_outlined),
                            ),
                            onSubmitted: (_) => _addItem(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            key: const ValueKey('shopping_quantity'),
                            controller: _quantity,
                            decoration: const InputDecoration(
                              labelText: 'Qtd.',
                            ),
                            onSubmitted: (_) => _addItem(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filled(
                          key: const ValueKey('shopping_add'),
                          tooltip: 'Adicionar à lista',
                          onPressed: _addItem,
                          icon: const Icon(Icons.add_rounded),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: itemsAsync.hasError
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        'Não foi possível carregar a lista. ${itemsAsync.error}',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  )
                : itemsAsync.isLoading && items.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : visibleItems.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.playlist_add_rounded, size: 48),
                          SizedBox(height: 12),
                          Text('Sua lista está vazia'),
                          SizedBox(height: 4),
                          Text('Adicione o que você precisa comprar.'),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
                    itemCount: visibleItems.length,
                    itemBuilder: (context, index) {
                      final item = visibleItems[index];
                      return Card(
                        child: ListTile(
                          key: ValueKey('shopping_item_${item.id}'),
                          leading: Checkbox(
                            key: ValueKey('shopping_check_${item.id}'),
                            value: item.checked,
                            onChanged: (value) =>
                                _setChecked(item.id, value ?? false),
                          ),
                          title: Text(
                            item.name,
                            style: item.checked
                                ? const TextStyle(
                                    decoration: TextDecoration.lineThrough,
                                  )
                                : null,
                          ),
                          subtitle: item.quantity == '1'
                              ? null
                              : Text('Quantidade: ${item.quantity}'),
                          trailing: IconButton(
                            tooltip: 'Remover ${item.name}',
                            onPressed: () => _deleteItem(item.id),
                            icon: const Icon(Icons.delete_outline_rounded),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
