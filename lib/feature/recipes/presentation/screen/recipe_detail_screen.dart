import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/svg.dart';
import 'package:share_plus/share_plus.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/l10n_helpers.dart';
import '../../../../services/analytics_service.dart';
import '../../../../services/recipe_share_text.dart';
import '../../domain/entities/recipe.dart';
import '../bloc/recipes_bloc.dart';
import '../widget/add_recipe_bottom_sheet.dart';

class RecipeDetailScreen extends StatefulWidget {
  final Recipe recipe;

  /// When given, the AppBar shows an «Edit» button that saves via this bloc.
  /// Screens without access to the recipes bloc (e.g. menus) omit it.
  final RecipesBloc? recipesBloc;

  const RecipeDetailScreen({super.key, required this.recipe, this.recipesBloc});

  @override
  State<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends State<RecipeDetailScreen> {
  late Recipe recipe = widget.recipe;

  Future<void> _editRecipe(RecipesBloc bloc) async {
    final updated = await showModalBottomSheet<Recipe>(
      context: context,
      isScrollControlled: true,
      builder: (_) => BlocProvider.value(
        value: bloc,
        child: AddRecipeBottomSheet(recipeToEdit: recipe),
      ),
    );
    if (!mounted || updated == null) return;
    setState(() => recipe = updated);
  }

  /// Opens the system share sheet with the recipe as readable text that the
  /// app can parse back when pasted (see [RecipeShareText]).
  Future<void> _shareRecipe(BuildContext buttonContext) async {
    final box = buttonContext.findRenderObject() as RenderBox?;
    final text = RecipeShareText.build(recipe, context.l10n);
    AnalyticsService.instance.recipeShared(category: recipe.category ?? '');
    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: recipe.title,
        sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bloc = widget.recipesBloc;
    final textTheme = Theme.of(context).textTheme;
    final colorScheme = Theme.of(context).colorScheme;
    final tint = CategoryColors.tint(recipe.category);
    final description = recipe.description?.trim() ?? '';

    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            pinned: true,
            expandedHeight: 220,
            backgroundColor: tint,
            actions: [
              Builder(
                // Own context so the share sheet can anchor to this button (iPad).
                builder: (buttonContext) => IconButton(
                  icon: const Icon(Icons.share_outlined),
                  tooltip: context.l10n.shareRecipe,
                  onPressed: () => _shareRecipe(buttonContext),
                ),
              ),
              if (bloc != null)
                IconButton(
                  icon: const Icon(Icons.edit_outlined),
                  tooltip: context.l10n.editRecipe,
                  onPressed: () => _editRecipe(bloc),
                ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: ColoredBox(
                color: tint,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(0, kToolbarHeight, 0, 32),
                    child: SvgPicture.asset(
                      AppStrings.getSvgAssetForCategory(recipe.category),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Container(
              // Rounded white sheet overlapping the colored header.
              transform: Matrix4.translationValues(0, -24, 0),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    context.l10n.categoryLabel(recipe.category).toUpperCase(),
                    style: textTheme.labelMedium?.copyWith(
                      color: colorScheme.primary,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(recipe.title, style: textTheme.headlineSmall),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _StatTile(
                          icon: Icons.schedule,
                          iconColor: colorScheme.primary,
                          value: context.l10n.minutesValue(recipe.cookingTimeMinutes ?? 0),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _StatTile(
                          icon: Icons.local_fire_department,
                          iconColor: Colors.deepOrange,
                          value: context.l10n.kcalValue(recipe.calories ?? 0),
                        ),
                      ),
                    ],
                  ),
                  if (recipe.ingredients.isNotEmpty) ...[
                    const SizedBox(height: 28),
                    Row(
                      children: [
                        Text(context.l10n.ingredients, style: textTheme.titleLarge),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: colorScheme.primaryContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${recipe.ingredients.length}',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              color: colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: AppTheme.cardBorder),
                        borderRadius: BorderRadius.circular(AppTheme.radiusL),
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < recipe.ingredients.length; i++) ...[
                            if (i > 0) const Divider(indent: 16, endIndent: 16),
                            _IngredientRow(ingredient: recipe.ingredients[i]),
                          ],
                        ],
                      ),
                    ),
                  ],
                  if (description.isNotEmpty) ...[
                    const SizedBox(height: 28),
                    Text(context.l10n.description, style: textTheme.titleLarge),
                    const SizedBox(height: 12),
                    Text(
                      description,
                      style: textTheme.bodyLarge?.copyWith(height: 1.5),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Soft tile with an icon and a value (cooking time, calories).
class _StatTile extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String value;

  const _StatTile({required this.icon, required this.iconColor, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.softFill,
        borderRadius: BorderRadius.circular(AppTheme.radiusM),
      ),
      child: Row(
        children: [
          Icon(icon, color: iconColor, size: 22),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
          ),
        ],
      ),
    );
  }
}

/// Product name on the left, quantity on the right.
class _IngredientRow extends StatelessWidget {
  final IngredientEntity ingredient;

  const _IngredientRow({required this.ingredient});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final quantity = context.l10n.quantity(ingredient.amount, ingredient.unit);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 7),
            child: Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: colorScheme.primary, shape: BoxShape.circle),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(ingredient.name, style: Theme.of(context).textTheme.bodyLarge),
          ),
          if (quantity.isNotEmpty) ...[
            const SizedBox(width: 12),
            Text(
              quantity,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: colorScheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ],
        ],
      ),
    );
  }
}
