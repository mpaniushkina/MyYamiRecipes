import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/widgets/common_widgets.dart';
import '../../../../l10n/l10n_helpers.dart';
import '../../../../services/analytics_service.dart';
import '../../../recipes/domain/entities/recipe.dart';
import '../../../recipes/presentation/bloc/recipes_bloc.dart';
import '../../../recipes/presentation/screen/recipe_detail_screen.dart';
import '../../data/special_menu_storage.dart';
import '../../domain/ingredient_search.dart';
import '../../domain/shopping_list.dart';
import '../../domain/special_menu.dart';
import '../widget/ingredient_picker_sheet.dart';
import '../widget/menu_ready_dialog.dart';
import '../widget/recipe_picker_sheet.dart';
import '../widget/shopping_list_view.dart';
import '../widget/summary_bar.dart';

/// Menu name for display, or a localized "Untitled".
String menuDisplayName(BuildContext context, SpecialMenu menu) =>
    menu.name.trim().isEmpty ? context.l10n.untitled : menu.name.trim();

/// Asks the user to confirm deleting [menu]. Returns true if confirmed.
Future<bool> confirmDeleteSpecialMenu(BuildContext context, SpecialMenu menu) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: const Icon(Icons.delete_outline),
      title: Text(context.l10n.deleteMenuQuestion),
      content: Text(context.l10n.deleteMenuContent(menuDisplayName(context, menu))),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext, false),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext, true),
          child: Text(context.l10n.delete),
        ),
      ],
    ),
  );
  return confirmed == true;
}

/// Editor of one special-occasion menu: the user hand-picks any dishes
/// (snacks, salads, desserts, drinks...) via search and gets a shopping list.
///
/// A brand-new menu ([isNew]) is not persisted until it gets a name or a dish,
/// so opening and leaving it doesn't occupy one of the limited slots.
/// Pops with `true` if the menu was deleted.
class SpecialMenuScreen extends StatefulWidget {
  final SpecialMenu menu;

  /// Source of the current recipes; dishes refresh when a recipe is edited.
  final RecipesBloc recipesBloc;
  final bool isNew;

  const SpecialMenuScreen({
    super.key,
    required this.menu,
    required this.recipesBloc,
    this.isNew = false,
  });

  @override
  State<SpecialMenuScreen> createState() => _SpecialMenuScreenState();
}

class _SpecialMenuScreenState extends State<SpecialMenuScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController = TabController(length: 2, vsync: this);
  late final TextEditingController _nameController =
      TextEditingController(text: widget.menu.name);

  late StreamSubscription<RecipesState> _recipesSubscription;

  List<Recipe> get _recipes => widget.recipesBloc.state.allRecipes;

  Map<String, Recipe> get _recipesById => {
    for (final r in _recipes) r.id: r,
  };

  late SpecialMenu _menu = widget.menu.copyWith(
    // Drop ids of recipes that were deleted since the menu was saved.
    recipeIds: widget.menu.recipeIds.where(_recipesById.containsKey).toList(),
  );
  late bool _isPersisted = !widget.isNew;

  List<Recipe> get _selectedRecipes => _menu.resolveRecipes(_recipesById);

  @override
  void initState() {
    super.initState();
    // Rebuild to show the FAB only on the dishes tab.
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) setState(() {});
    });
    // Show edited recipes (title, calories, ingredients) right away.
    _recipesSubscription = widget.recipesBloc.stream.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _recipesSubscription.cancel();
    _tabController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _update(SpecialMenu menu) {
    setState(() => _menu = menu);
    if (!_isPersisted && menu.isEmpty) return;
    _isPersisted = true;
    SpecialMenuStorage.save(menu);
  }

  Future<void> _addDishes() async {
    final sorted = List.of(_recipes)
      ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));

    final selected = await RecipePickerSheet.pickMany(
      context,
      title: context.l10n.dishesForMenu,
      recipes: sorted,
      selectedIds: _menu.recipeIds.toSet(),
    );
    if (selected == null) return;

    final current = _menu.recipeIds;
    final addedCount = selected.where((id) => !current.contains(id)).length;
    if (addedCount > 0) {
      AnalyticsService.instance.specialMenuDishesAdded(mode: 'manual', count: addedCount);
    }
    _update(_menu.copyWith(
      // Keep the existing order, append newly selected dishes at the end.
      recipeIds: [
        ...current.where(selected.contains),
        ...selected.where((id) => !current.contains(id)),
      ],
    ));
  }

  /// Lets the user hand-pick, among recipes containing at least one of the
  /// picked products (and not yet in the menu), which ones to add.
  Future<void> _addByProducts() async {
    final ingredients = await IngredientPickerSheet.pick(context, recipes: _recipes);
    if (ingredients == null || !mounted) return;

    final current = _menu.recipeIds.toSet();
    final matched = recipesWithAnyIngredient(_recipes, ingredients);
    AnalyticsService.instance.productsPicked(
      products: ingredients.length,
      matched: matched.length,
    );
    final candidates = matched.where((r) => !current.contains(r.id)).toList()
      ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));

    if (candidates.isEmpty) {
      _showSnackBar(matched.isEmpty
          ? context.l10n.noDishesWithProducts
          : context.l10n.matchingDishesAlreadyInMenu);
      return;
    }

    final selectedIds = await RecipePickerSheet.pickMany(
      context,
      title: context.l10n.foundDishesTitle(context.l10n.dishCount(candidates.length)),
      recipes: candidates,
      requireSelection: true,
    );
    if (selectedIds == null || selectedIds.isEmpty || !mounted) return;

    // Keep the alphabetical order of the found list.
    final newIds = candidates.map((r) => r.id).where(selectedIds.contains).toList();
    _update(_menu.copyWith(recipeIds: [..._menu.recipeIds, ...newIds]));
    AnalyticsService.instance.specialMenuDishesAdded(mode: 'products', count: newIds.length);
    _showSnackBar(context.l10n.dishesAddedToMenu(context.l10n.dishCount(newIds.length)));
  }

  void _showSnackBar(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _removeDish(Recipe recipe) {
    _update(_menu.copyWith(
      recipeIds: _menu.recipeIds.where((id) => id != recipe.id).toList(),
    ));
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(context.l10n.dishRemoved(recipe.title))));
  }

  void _setChecked(String key, bool checked) {
    final keys = {..._menu.checkedProducts};
    checked ? keys.add(key) : keys.remove(key);
    _update(_menu.copyWith(checkedProducts: keys));
  }

  void _clearChecked() => _update(_menu.copyWith(checkedProducts: {}));

  void _addCustomItem(String text) {
    final key = customShoppingKey(text);
    if (_menu.customItems.any((e) => customShoppingKey(e) == key)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(context.l10n.shoppingItemExists(text))));
      return;
    }
    _update(_menu.copyWith(customItems: [..._menu.customItems, text]));
    AnalyticsService.instance.shoppingItemAdded(menu: 'special');
  }

  void _removeCustomItem(ShoppingItem item) {
    _update(_menu.copyWith(
      customItems: _menu.customItems.where((e) => customShoppingKey(e) != item.key).toList(),
      checkedProducts: {..._menu.checkedProducts}..remove(item.key),
    ));
  }

  /// "Done" action: confirms the menu is composed, may show an ad, then returns to the list.
  Future<void> _finishMenu() async {
    FocusScope.of(context).unfocus();
    final dishes = _selectedRecipes;
    AnalyticsService.instance.specialMenuFinished(dishes: dishes.length);
    final totalCalories = dishes.fold<int>(0, (s, r) => s + (r.calories ?? 0));
    await showMenuReadyDialog(
      context,
      title: context.l10n.specialMenuReadyTitle(menuDisplayName(context, _menu)),
      content: context.l10n.specialMenuReadyContent(
        context.l10n.dishCount(dishes.length),
        context.l10n.kcalValue(totalCalories),
      ),
    );
    if (!mounted) return;
    Navigator.pop(context);
  }

  Future<void> _deleteMenu() async {
    if (!await confirmDeleteSpecialMenu(context, _menu)) return;
    if (_isPersisted) await SpecialMenuStorage.delete(_menu.id);
    AnalyticsService.instance.specialMenuDeleted();
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(_menu.name.trim().isEmpty ? context.l10n.newMenu : _menu.name.trim()),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: context.l10n.deleteMenu,
            onPressed: _deleteMenu,
          ),
          IconButton(
            icon: const Icon(Icons.check),
            tooltip: context.l10n.finishMenu,
            onPressed: _menu.recipeIds.isEmpty ? null : _finishMenu,
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: [
            Tab(icon: const Icon(Icons.celebration), text: context.l10n.tabDishes),
            Tab(icon: const Icon(Icons.shopping_cart), text: context.l10n.tabGroceries),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildDishesTab(context),
          ShoppingListView(
            items: [
              // Hand-added items first, so a new one is visible right away.
              ...buildCustomShoppingItems(_menu.customItems),
              ...buildShoppingList(_selectedRecipes),
            ],
            checkedKeys: _menu.checkedProducts,
            onToggle: _setChecked,
            onClearChecked: _clearChecked,
            onAddItem: _addCustomItem,
            onRemoveItem: _removeCustomItem,
            emptyText: _menu.recipeIds.isEmpty
                ? context.l10n.addDishesForGroceries
                : null,
          ),
        ],
      ),
      floatingActionButton: _tabController.index == 0 && _recipes.isNotEmpty
          ? Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                FloatingActionButton.extended(
                  heroTag: 'menu_by_products',
                  onPressed: _addByProducts,
                  backgroundColor: colorScheme.secondaryContainer,
                  foregroundColor: colorScheme.onSecondaryContainer,
                  icon: const Icon(Icons.shopping_basket_outlined),
                  label: Text(context.l10n.byProducts),
                ),
                const SizedBox(height: 12),
                FloatingActionButton.extended(
                  heroTag: 'menu_add_dishes',
                  onPressed: _addDishes,
                  icon: const Icon(Icons.add),
                  label: Text(context.l10n.addDishes),
                ),
              ],
            )
          : null,
    );
  }

  // ---------------- Dishes ----------------

  Widget _buildDishesTab(BuildContext context) {
    final dishes = _selectedRecipes;
    final totalCalories = dishes.fold<int>(0, (s, r) => s + (r.calories ?? 0));

    return ListView(
      // Bottom padding keeps the last card above the two extended FABs.
      padding: const EdgeInsets.only(bottom: 156),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: TextField(
            onTapOutside: hideKeyboard,
            controller: _nameController,
            autofocus: widget.isNew,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: context.l10n.menuName,
              hintText: context.l10n.menuNameHint,
              prefixIcon: const Icon(Icons.edit_note),
            ),
            onChanged: (value) => _update(_menu.copyWith(name: value)),
          ),
        ),
        if (_recipes.isEmpty)
          _EmptyHint(
            icon: Icons.menu_book,
            text: context.l10n.addRecipesFirst,
          )
        else if (dishes.isEmpty)
          _EmptyHint(
            icon: Icons.celebration,
            text: context.l10n.addDishesEmptyHint,
          )
        else ...[
          SummaryBar(
            icon: Icons.local_fire_department,
            text: '${context.l10n.dishCount(dishes.length)} · ${context.l10n.kcalValue(totalCalories)}',
          ),
          ..._buildGroupedDishes(context, dishes),
        ],
      ],
    );
  }

  /// Dishes grouped by category, in the same order as [AppStrings.recipeCategories].
  List<Widget> _buildGroupedDishes(BuildContext context, List<Recipe> dishes) {
    final colorScheme = Theme.of(context).colorScheme;
    final order = AppStrings.recipeCategories;
    int rank(String c) {
      final i = order.indexOf(c);
      return i == -1 ? order.length : i;
    }

    final groups = <String, List<Recipe>>{};
    for (final r in dishes) {
      // Group by the stored category; 'Другое' is the stored "other" value.
      final category = (r.category == null || r.category!.isEmpty) ? 'Другое' : r.category!;
      groups.putIfAbsent(category, () => []).add(r);
    }
    final categories = groups.keys.toList()..sort((a, b) => rank(a).compareTo(rank(b)));

    return [
      for (final category in categories) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 16, 4),
          child: Text(
            context.l10n.categoryLabel(category).toUpperCase(),
            style: TextStyle(
              color: colorScheme.primary,
              fontWeight: FontWeight.w800,
              fontSize: 12,
              letterSpacing: 1,
            ),
          ),
        ),
        for (final recipe in groups[category]!)
          Card(
            child: ListTile(
              contentPadding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
              leading: CategoryAvatar(category: recipe.category, size: 48),
              title: Text(recipe.title, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text(
                '${context.l10n.kcalValue(recipe.calories ?? 0)} · '
                '${context.l10n.minutesValue(recipe.cookingTimeMinutes ?? 0)}',
              ),
              trailing: IconButton(
                icon: const Icon(Icons.remove_circle_outline),
                tooltip: context.l10n.removeFromMenu,
                onPressed: () => _removeDish(recipe),
              ),
              onTap: () {
                AnalyticsService.instance.recipeOpened(source: 'special_menu');
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => RecipeDetailScreen(recipe: recipe, recipesBloc: widget.recipesBloc)),
                );
              },
            ),
          ),
      ],
    ];
  }
}

class _EmptyHint extends StatelessWidget {
  final IconData icon;
  final String text;

  const _EmptyHint({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return EmptyState(
      icon: icon,
      text: text,
      padding: const EdgeInsets.fromLTRB(32, 48, 32, 32),
    );
  }
}
