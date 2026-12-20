import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common_widgets.dart';
import '../../../../l10n/l10n_helpers.dart';
import '../../../../services/analytics_service.dart';
import '../../../recipes/domain/entities/recipe.dart';
import '../../../recipes/presentation/bloc/recipes_bloc.dart';
import '../../data/special_menu_storage.dart';
import '../../domain/special_menu.dart';
import '../widget/summary_bar.dart';
import 'special_menu_screen.dart';

/// List of saved special-occasion menus (at most [SpecialMenuStorage.maxMenus]).
/// To create a new one when the limit is reached, the user must delete one first.
class SpecialMenuListScreen extends StatefulWidget {
  /// Source of the current recipes; the screen refreshes when a recipe is edited.
  final RecipesBloc recipesBloc;

  const SpecialMenuListScreen({super.key, required this.recipesBloc});

  @override
  State<SpecialMenuListScreen> createState() => _SpecialMenuListScreenState();
}

class _SpecialMenuListScreenState extends State<SpecialMenuListScreen> {
  List<SpecialMenu> _menus = [];
  bool _isLoading = true;

  late final StreamSubscription<RecipesState> _recipesSubscription;

  Map<String, Recipe> get _recipesById => {
    for (final r in widget.recipesBloc.state.allRecipes) r.id: r,
  };

  bool get _isFull => _menus.length >= SpecialMenuStorage.maxMenus;

  @override
  void initState() {
    super.initState();
    AnalyticsService.instance.specialMenusOpened();
    _reload();
    // Menu cards show dish titles and calories, so refresh on recipe edits.
    _recipesSubscription = widget.recipesBloc.stream.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _recipesSubscription.cancel();
    super.dispose();
  }

  Future<void> _reload() async {
    final menus = await SpecialMenuStorage.loadAll();
    if (!mounted) return;
    setState(() {
      _menus = menus;
      _isLoading = false;
    });
  }

  void _showSnackBar(String text) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _openMenu(SpecialMenu menu, {bool isNew = false}) async {
    final deleted = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => SpecialMenuScreen(menu: menu, recipesBloc: widget.recipesBloc, isNew: isNew),
      ),
    );
    await _reload();
    if (deleted == true && mounted) _showSnackBar(context.l10n.menuDeleted);
  }

  void _createMenu() {
    if (_isFull) {
      _showSnackBar(
        context.l10n.menuLimitReached(SpecialMenuStorage.maxMenus),
      );
      return;
    }
    _openMenu(SpecialMenu.empty(), isNew: true);
  }

  Future<void> _deleteMenu(SpecialMenu menu) async {
    if (!await confirmDeleteSpecialMenu(context, menu)) return;
    await SpecialMenuStorage.delete(menu.id);
    AnalyticsService.instance.specialMenuDeleted();
    await _reload();
    if (mounted) _showSnackBar(context.l10n.menuDeleted);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(context.l10n.specialMenus),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _menus.isEmpty
              ? _buildEmpty(context)
              : ListView(
                  padding: const EdgeInsets.only(bottom: 88),
                  children: [
                    SummaryBar(
                      icon: Icons.celebration,
                      text: context.l10n.savedCount(_menus.length, SpecialMenuStorage.maxMenus),
                    ),
                    if (_isFull) _buildLimitHint(context),
                    for (final menu in _menus) _buildMenuCard(context, menu),
                  ],
                ),
      floatingActionButton: _isLoading
          ? null
          : FloatingActionButton.extended(
              onPressed: _createMenu,
              // Muted colors signal that the limit is reached; tap explains why.
              backgroundColor: _isFull ? colorScheme.surfaceContainerHighest : null,
              foregroundColor: _isFull ? colorScheme.outline : null,
              icon: const Icon(Icons.add),
              label: Text(context.l10n.newMenu),
            ),
    );
  }

  Widget _buildLimitHint(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      color: colorScheme.secondaryContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppTheme.radiusM)),
      child: ListTile(
        leading: Icon(Icons.info_outline, color: colorScheme.onSecondaryContainer),
        title: Text(
          context.l10n.menuLimitHint(SpecialMenuStorage.maxMenus),
          style: TextStyle(color: colorScheme.onSecondaryContainer),
        ),
      ),
    );
  }

  Widget _buildMenuCard(BuildContext context, SpecialMenu menu) {
    final colorScheme = Theme.of(context).colorScheme;
    final dishes = menu.resolveRecipes(_recipesById);
    final calories = dishes.fold<int>(0, (s, r) => s + (r.calories ?? 0));

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: InkWell(
        onTap: () => _openMenu(menu),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 4, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: const Color(0xFFFCE3EE),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Icon(Icons.celebration, color: Color(0xFFD81B60)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      menuDisplayName(context, menu),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    if (dishes.isEmpty)
                      Text(
                        context.l10n.noDishes,
                        style: TextStyle(color: colorScheme.onSurfaceVariant),
                      )
                    else ...[
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          InfoPill(
                            icon: Icons.restaurant,
                            text: context.l10n.dishCount(dishes.length),
                          ),
                          CaloriesPill(text: context.l10n.kcalValue(calories)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        dishes.map((r) => r.title).join(', '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, color: colorScheme.onSurfaceVariant),
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline),
                tooltip: context.l10n.deleteMenu,
                onPressed: () => _deleteMenu(menu),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmpty(BuildContext context) {
    return Center(
      child: EmptyState(
        icon: Icons.celebration,
        text: context.l10n.noSpecialMenus(SpecialMenuStorage.maxMenus),
      ),
    );
  }
}
