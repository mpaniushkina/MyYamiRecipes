import 'package:flutter/material.dart';

import '../../../../core/widgets/common_widgets.dart';
import '../../../../l10n/l10n_helpers.dart';
import '../../domain/shopping_list.dart';
import 'summary_bar.dart';

/// Checklist of products with a "bought N of M" progress header.
/// Checked items move from the main list into the «Куплено» section at the bottom.
/// A field on top lets the user add own items (shown first, removable).
class ShoppingListView extends StatelessWidget {
  final List<ShoppingItem> items;
  final Set<String> checkedKeys;
  final void Function(String key, bool checked) onToggle;
  final VoidCallback onClearChecked;

  /// Adds a hand-typed line ("Хлеб", "Молоко 1 л") to the list.
  final void Function(String text) onAddItem;

  /// Removes a hand-added item ([ShoppingItem.isCustom]).
  final void Function(ShoppingItem item) onRemoveItem;

  /// Shown when there are no items; defaults to "no ingredients".
  final String? emptyText;

  const ShoppingListView({
    super.key,
    required this.items,
    required this.checkedKeys,
    required this.onToggle,
    required this.onClearChecked,
    required this.onAddItem,
    required this.onRemoveItem,
    this.emptyText,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final addField = _AddItemField(onAdd: onAddItem);

    if (items.isEmpty) {
      return Column(
        children: [
          addField,
          Expanded(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Text(
                  emptyText ?? context.l10n.noIngredientsInRecipes,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        ],
      );
    }

    final toBuy = items.where((i) => !checkedKeys.contains(i.key)).toList();
    final bought = items.where((i) => checkedKeys.contains(i.key)).toList();

    Widget tile(ShoppingItem item, bool checked) => _ShoppingItemTile(
          item: item,
          checked: checked,
          onToggle: onToggle,
          onRemove: item.isCustom ? () => onRemoveItem(item) : null,
        );

    return Column(
      children: [
        SummaryBar(
          icon: Icons.shopping_basket,
          text: context.l10n.boughtProgress(bought.length, items.length),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: LinearProgressIndicator(
            value: bought.length / items.length,
            borderRadius: BorderRadius.circular(4),
            backgroundColor: colorScheme.surfaceContainerHighest,
          ),
        ),
        addField,
        Expanded(
          child: ListView(
            padding: const EdgeInsets.only(bottom: 16),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              if (toBuy.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.check_circle, color: colorScheme.primary),
                      const SizedBox(width: 8),
                      Text(
                        context.l10n.allBought,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              for (final item in toBuy) tile(item, false),
              if (bought.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 8, 0),
                  child: Row(
                    children: [
                      Icon(Icons.task_alt, size: 18, color: colorScheme.outline),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          context.l10n.boughtSection(bought.length),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: colorScheme.outline,
                          ),
                        ),
                      ),
                      TextButton(onPressed: onClearChecked, child: Text(context.l10n.reset)),
                    ],
                  ),
                ),
                for (final item in bought) tile(item, true),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Text field with an «add» button; submits on the keyboard action too and
/// keeps focus so several items can be typed in a row.
class _AddItemField extends StatefulWidget {
  final void Function(String text) onAdd;

  const _AddItemField({required this.onAdd});

  @override
  State<_AddItemField> createState() => _AddItemFieldState();
}

class _AddItemFieldState extends State<_AddItemField> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    // Rebuild to enable/disable the add button.
    _controller.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _submit() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    widget.onAdd(text);
    _controller.clear();
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final hasText = _controller.text.trim().isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: TextField(
        controller: _controller,
        focusNode: _focusNode,
        onTapOutside: hideKeyboard,
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.done,
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          hintText: context.l10n.addShoppingItemHint,
          prefixIcon: const Icon(Icons.add_shopping_cart),
          suffixIcon: IconButton(
            icon: const Icon(Icons.add_circle),
            tooltip: context.l10n.addIngredient,
            color: Theme.of(context).colorScheme.primary,
            onPressed: hasText ? _submit : null,
          ),
        ),
      ),
    );
  }
}

class _ShoppingItemTile extends StatelessWidget {
  final ShoppingItem item;
  final bool checked;
  final void Function(String key, bool checked) onToggle;

  /// Set for hand-added items only.
  final VoidCallback? onRemove;

  const _ShoppingItemTile({
    required this.item,
    required this.checked,
    required this.onToggle,
    this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final quantity = context.l10n.quantity(item.amountText, item.unit);
    final quantityText = quantity.isEmpty
        ? null
        : Text(
            quantity,
            style: TextStyle(
              color: checked ? colorScheme.outline : colorScheme.primary,
              fontWeight: FontWeight.bold,
            ),
          );

    return Card(
      // Keyed by product so Flutter doesn't reuse a tile's state across sections.
      key: ValueKey(item.key),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      // Bought items look muted so the remaining list stands out.
      color: checked ? colorScheme.surfaceContainerLow : null,
      elevation: checked ? 0 : null,
      child: CheckboxListTile(
        value: checked,
        controlAffinity: ListTileControlAffinity.leading,
        onChanged: (v) => onToggle(item.key, v == true),
        title: Text(
          item.name,
          style: TextStyle(
            fontWeight: FontWeight.w600,
            decoration: checked ? TextDecoration.lineThrough : null,
            color: checked ? colorScheme.outline : null,
          ),
        ),
        secondary: onRemove == null
            ? quantityText
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ?quantityText,
                  IconButton(
                    icon: const Icon(Icons.close),
                    tooltip: context.l10n.delete,
                    color: colorScheme.outline,
                    onPressed: onRemove,
                  ),
                ],
              ),
      ),
    );
  }
}
