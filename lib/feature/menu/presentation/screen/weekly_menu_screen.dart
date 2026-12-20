import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common_widgets.dart';
import '../../../../l10n/l10n_helpers.dart';
import '../../../../services/analytics_service.dart';
import '../../../recipes/domain/entities/recipe.dart';
import '../../../recipes/presentation/bloc/recipes_bloc.dart';
import '../../../recipes/presentation/screen/recipe_detail_screen.dart';
import '../../data/weekly_menu_storage.dart';
import '../../domain/ingredient_search.dart';
import '../../domain/shopping_list.dart';
import '../../domain/weekly_menu.dart';
import '../widget/ingredient_picker_sheet.dart';
import '../widget/menu_ready_dialog.dart';
import '../widget/recipe_picker_sheet.dart';
import '../widget/shopping_list_view.dart';
import '../widget/summary_bar.dart';

class WeeklyMenuScreen extends StatefulWidget {
  /// Source of the current recipes; the screen refreshes when a recipe is edited.
  final RecipesBloc recipesBloc;

  const WeeklyMenuScreen({super.key, required this.recipesBloc});

  @override
  State<WeeklyMenuScreen> createState() => _WeeklyMenuScreenState();
}

class _WeeklyMenuScreenState extends State<WeeklyMenuScreen> {
  final WeeklyMenuGenerator _generator = WeeklyMenuGenerator();
  List<DayMenu> _menu = [];
  final Set<String> _checkedProducts = {};
  final List<String> _customItems = [];
  bool _isLoading = true;

  late final StreamSubscription<RecipesState> _recipesSubscription;

  List<Recipe> get _recipes => widget.recipesBloc.state.allRecipes;

  @override
  void initState() {
    super.initState();
    AnalyticsService.instance.weeklyMenuOpened();
    _loadMenu();
    _recipesSubscription = widget.recipesBloc.stream.listen((_) => _refreshRecipes());
  }

  @override
  void dispose() {
    _recipesSubscription.cancel();
    super.dispose();
  }

  /// Replaces dishes in the week with their current versions (e.g. after a
  /// recipe was edited from the detail screen). Ids stay the same, so nothing
  /// needs to be saved.
  void _refreshRecipes() {
    if (!mounted) return;
    final byId = {for (final r in _recipes) r.id: r};
    setState(() {
      _menu = [
        for (final day in _menu)
          DayMenu({
            for (final entry in day.meals.entries)
              entry.key: entry.value == null ? null : (byId[entry.value!.id] ?? entry.value),
          }),
      ];
    });
  }

  Future<void> _loadMenu() async {
    final saved = await WeeklyMenuStorage.load(_recipes);
    if (!mounted) return;

    if (saved == null) {
      _generate();
      AnalyticsService.instance.weeklyMenuGenerated(
        mode: 'first_open',
        dishes: _menu.allRecipes.length,
      );
    } else {
      setState(() {
        _menu = saved.menu;
        _checkedProducts
          ..clear()
          ..addAll(saved.checkedProducts);
        _customItems
          ..clear()
          ..addAll(saved.customItems);
      });
    }
    setState(() => _isLoading = false);
  }

  void _save() => WeeklyMenuStorage.save(_menu, _checkedProducts, _customItems);

  void _generate() {
    setState(() {
      _menu = _generator.generate(_recipes);
      _checkedProducts.clear();
    });
    _save();
  }

  /// Regenerates the week from recipes the user hand-picks among those
  /// that contain at least one picked product.
  Future<void> _generateFromProducts() async {
    final ingredients = await IngredientPickerSheet.pick(context, recipes: _recipes);
    if (ingredients == null || !mounted) return;

    final matched = recipesWithAnyIngredient(_recipes, ingredients);
    AnalyticsService.instance.productsPicked(
      products: ingredients.length,
      matched: matched.length,
    );
    if (matched.isEmpty) {
      _showSnackBar(context.l10n.noDishesWithProducts);
      return;
    }

    // Let the user choose which of the found dishes go into the menu.
    final selectedIds = await RecipePickerSheet.pickMany(
      context,
      title: context.l10n.foundDishesTitle(context.l10n.dishCount(matched.length)),
      recipes: matched,
      requireSelection: true,
    );
    if (selectedIds == null || selectedIds.isEmpty || !mounted) return;
    final selected = matched.where((r) => selectedIds.contains(r.id)).toList();

    // Ask before replacing a week that already has dishes.
    if (_menu.allRecipes.isNotEmpty && !await _confirmReplaceMenu(selected.length)) return;
    if (!mounted) return;
    setState(() {
      _menu = _generator.generate(selected);
      _checkedProducts.clear();
    });
    _save();
    AnalyticsService.instance.weeklyMenuGenerated(
      mode: 'products',
      dishes: selected.length,
    );
    await _showMenuReady();
  }

  /// "Menu is ready" dialog after the whole week was (re)generated; may be followed by an ad.
  Future<void> _showMenuReady() {
    final weekCalories = _menu.fold<int>(0, (s, d) => s + d.totalCalories);
    return showMenuReadyDialog(
      context,
      title: context.l10n.weeklyMenuReadyTitle,
      content: context.l10n.weeklyMenuReadyContent(
        context.l10n.dishCount(_menu.allRecipes.length),
        context.l10n.kcalValue((weekCalories / daysInWeek).round()),
      ),
    );
  }

  Future<bool> _confirmReplaceMenu(int dishCount) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: const Icon(Icons.shopping_basket_outlined),
        title: Text(context.l10n.replaceWeeklyMenuQuestion),
        content: Text(context.l10n.replaceWeeklyMenuContent(context.l10n.dishCount(dishCount))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(context.l10n.replace),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  void _setMeal(int dayIndex, MealType type, Recipe? recipe) {
    setState(() => _menu[dayIndex] = _menu[dayIndex].copyWith(type, recipe));
    _save();
  }

  void _setChecked(String key, bool checked) {
    setState(() {
      if (checked) {
        _checkedProducts.add(key);
      } else {
        _checkedProducts.remove(key);
      }
    });
    _save();
  }

  void _clearChecked() {
    setState(_checkedProducts.clear);
    _save();
  }

  void _addCustomItem(String text) {
    final key = customShoppingKey(text);
    if (_customItems.any((e) => customShoppingKey(e) == key)) {
      _showSnackBar(context.l10n.shoppingItemExists(text));
      return;
    }
    setState(() => _customItems.add(text));
    _save();
    AnalyticsService.instance.shoppingItemAdded(menu: 'weekly');
  }

  void _removeCustomItem(ShoppingItem item) {
    setState(() {
      _customItems.removeWhere((e) => customShoppingKey(e) == item.key);
      _checkedProducts.remove(item.key);
    });
    _save();
  }

  void _showSnackBar(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text), duration: const Duration(seconds: 2)));
  }

  // A plain tap only shows a hint, so the current menu can't be lost by accident.
  void _onRegenerateTap() {
    _showSnackBar(context.l10n.holdForNewMenu);
  }

  void _onRegenerateLongPress() {
    HapticFeedback.mediumImpact();
    _generate();
    AnalyticsService.instance.weeklyMenuGenerated(
      mode: 'random',
      dishes: _menu.allRecipes.length,
    );
    _showMenuReady();
  }

  @override
  Widget build(BuildContext context) {

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(context.l10n.weeklyMenu),
          actions: [
            IconButton(
              icon: const Icon(Icons.shopping_basket_outlined),
              tooltip: context.l10n.menuFromProducts,
              onPressed: !_isLoading && _recipes.isNotEmpty ? _generateFromProducts : null,
            ),
            _RegenerateButton(
              enabled: !_isLoading && _recipes.isNotEmpty,
              onLongPress: _onRegenerateLongPress,
              onTap: _onRegenerateTap,
            ),
          ],
          bottom: TabBar(
            tabs: [
              Tab(icon: const Icon(Icons.calendar_month), text: context.l10n.tabMenu),
              Tab(icon: const Icon(Icons.shopping_cart), text: context.l10n.tabGroceries),
            ],
          ),
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _recipes.isEmpty
            ? const _EmptyState()
            : TabBarView(
                children: [
                  _buildMenuTab(context),
                  _buildShoppingTab(context),
                ],
              ),
      ),
    );
  }

  // ---------------- Menu ----------------

  Widget _buildMenuTab(BuildContext context) {
    final weekCalories = _menu.fold<int>(0, (s, d) => s + d.totalCalories);

    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        SummaryBar(
          icon: Icons.local_fire_department,
          text: context.l10n.weekCaloriesSummary(weekCalories, (weekCalories / daysInWeek).round()),
        ),
        for (var i = 0; i < _menu.length; i++) _buildDayCard(context, i),
      ],
    );
  }

  Widget _buildDayCard(BuildContext context, int dayIndex) {
    final day = _menu[dayIndex];

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      context.l10n.weekDay(dayIndex),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                  ),
                  CaloriesPill(text: context.l10n.kcalValue(day.totalCalories)),
                ],
              ),
            ),
            for (final type in MealType.values) _buildMealTile(context, dayIndex, type),
          ],
        ),
      ),
    );
  }

  Widget _buildMealTile(BuildContext context, int dayIndex, MealType type) {
    final recipe = _menu[dayIndex][type];
    final colorScheme = Theme.of(context).colorScheme;

    return ListTile(
      contentPadding: const EdgeInsets.only(left: 16, right: 4),
      leading: recipe == null
          ? Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: AppTheme.softFill,
                borderRadius: BorderRadius.circular(13),
              ),
              child: Icon(Icons.no_meals, color: colorScheme.outline, size: 22),
            )
          : CategoryAvatar(category: recipe.category, size: 44),
      title: Text(
        context.l10n.mealTitle(type).toUpperCase(),
        style: TextStyle(
          fontSize: 11,
          letterSpacing: 0.8,
          color: colorScheme.primary,
          fontWeight: FontWeight.w800,
        ),
      ),
      subtitle: Text(
        recipe?.title ?? context.l10n.notSelected,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: 15,
          color: recipe == null ? colorScheme.outline : colorScheme.onSurface,
        ),
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: context.l10n.replaceRandom,
            onPressed: () {
              _setMeal(
                dayIndex,
                type,
                _generator.randomFor(type, _recipes, except: recipe),
              );
              AnalyticsService.instance.weeklyMealReplaced(mode: 'random');
            },
          ),
          IconButton(
            icon: const Icon(Icons.edit),
            tooltip: context.l10n.chooseRecipe,
            onPressed: () => _pickRecipe(context, dayIndex, type),
          ),
        ],
      ),
      onTap: recipe == null
          ? () => _pickRecipe(context, dayIndex, type)
          : () {
              AnalyticsService.instance.recipeOpened(source: 'weekly_menu');
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => RecipeDetailScreen(recipe: recipe, recipesBloc: widget.recipesBloc)),
              );
            },
    );
  }

  Future<void> _pickRecipe(BuildContext context, int dayIndex, MealType type) async {
    final current = _menu[dayIndex][type];
    final sorted = List.of(_recipes)
      ..sort((a, b) {
        final pa = type.preferredCategories.contains(a.category) ? 0 : 1;
        final pb = type.preferredCategories.contains(b.category) ? 0 : 1;
        return pa != pb ? pa - pb : a.title.compareTo(b.title);
      });

    final result = await RecipePickerSheet.pickOne(
      context,
      title: '${context.l10n.weekDay(dayIndex)} · ${context.l10n.mealTitle(type)}',
      recipes: sorted,
      selectedId: current?.id,
    );

    if (result != null) {
      _setMeal(dayIndex, type, result.recipe);
      AnalyticsService.instance.weeklyMealReplaced(mode: 'manual');
    }
  }

  // ---------------- Shopping list ----------------

  Widget _buildShoppingTab(BuildContext context) {
    return ShoppingListView(
      items: [
        // Hand-added items first, so a new one is visible right away.
        ...buildCustomShoppingItems(_customItems),
        ...buildShoppingList(_menu.allRecipes),
      ],
      checkedKeys: _checkedProducts,
      onToggle: _setChecked,
      onClearChecked: _clearChecked,
      onAddItem: _addCustomItem,
      onRemoveItem: _removeCustomItem,
    );
  }
}

/// Labeled AppBar action that regenerates the menu on long press only.
/// Intentionally not wrapped in a Tooltip: Tooltip also reacts to long press.
class _RegenerateButton extends StatelessWidget {
  final bool enabled;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _RegenerateButton({
    required this.enabled,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final color = enabled ? colorScheme.onSurface : colorScheme.onSurface.withValues(alpha: 0.38);

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: enabled ? onTap : null,
        onLongPress: enabled ? onLongPress : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.casino, size: 22, color: color),
              Text(
                context.l10n.regenerateButton,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 9, height: 1.1, color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: EmptyState(
        icon: Icons.restaurant_menu,
        text: context.l10n.addRecipesForWeeklyMenu,
      ),
    );
  }
}
