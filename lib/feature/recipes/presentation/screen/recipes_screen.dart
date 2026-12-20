import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_svg/svg.dart';
import 'package:my_yami_recipes/feature/recipes/presentation/screen/recipe_detail_screen.dart';

import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common_widgets.dart';
import '../../../../l10n/l10n_helpers.dart';
import '../../../menu/presentation/screen/special_menu_list_screen.dart';
import '../../../menu/presentation/screen/weekly_menu_screen.dart';
import '../../../../services/analytics_service.dart';
import '../../../../services/ocr_service.dart';
import '../../../../services/recipe_share_text.dart';
import '../../domain/entities/recipe.dart';
import '../../domain/repositories/recipes_repository_impl.dart';
import '../bloc/recipes_bloc.dart';
import '../widget/add_recipe_bottom_sheet.dart';

class RecipesScreen extends StatefulWidget {
  const RecipesScreen({super.key});

  @override
  State<RecipesScreen> createState() => _RecipesScreenState();
}

class _RecipesScreenState extends State<RecipesScreen> {
  final OcrService _ocrService = OcrService();
  late final RecipesBloc _recipesBloc;
  final TextEditingController _searchController = TextEditingController();
  bool _isScanning = false;

  @override
  void initState() {
    super.initState();
    _recipesBloc = RecipesBloc(RecipesRepositoryImpl())
      ..add(LoadRecipesEvent());
  }

  @override
  void dispose() {
    _ocrService.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _searchController.clear();
    _recipesBloc.add(FilterRecipesEvent(searchQuery: ''));
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider.value(
      value: _recipesBloc,
      child: Scaffold(
        body: BlocBuilder<RecipesBloc, RecipesState>(
          builder: (context, state) {
            if (state.isLoading) {
              return const Center(child: CircularProgressIndicator());
            }

            return CustomScrollView(
              slivers: [
                SliverAppBar(
                  pinned: true,
                  title: Text(context.l10n.recipesTitle),
                ),
                SliverToBoxAdapter(child: _buildHeader(context, state)),
                if (state.filteredRecipes.isEmpty)
                  SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(
                      child: EmptyState(
                        icon: Icons.search_off,
                        text: context.l10n.recipesNotFound,
                      ),
                    ),
                  )
                else
                  SliverList.builder(
                    itemCount: state.filteredRecipes.length,
                    itemBuilder: (context, index) =>
                        _buildRecipeItem(context, state.filteredRecipes[index]),
                  ),
                // Room for the FAB so it never covers the last card.
                const SliverToBoxAdapter(child: SizedBox(height: 96)),
              ],
            );
          },
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _isScanning ? null : onPasteButtonPressed,
          icon: _isScanning
              ? const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.add),
          label: Text(context.l10n.addRecipe),
        ),
      ),
    );
  }

  /// Everything above the recipe list: count, menu shortcuts, search and filters.
  Widget _buildHeader(BuildContext context, RecipesState state) {
    final colorScheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
          child: Text(
            context.l10n.recipeCount(state.allRecipes.length),
            style: TextStyle(color: colorScheme.onSurfaceVariant),
          ),
        ),

        // Menu shortcuts.
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: _QuickActionCard(
                  icon: Icons.restaurant_menu,
                  title: context.l10n.weeklyMenu,
                  color: const Color(0xFFFFE8DC),
                  iconColor: Colors.deepOrange,
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => WeeklyMenuScreen(
                          recipesBloc: _recipesBloc,
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _QuickActionCard(
                  icon: Icons.celebration,
                  title: context.l10n.specialMenus,
                  color: const Color(0xFFFCE3EE),
                  iconColor: const Color(0xFFD81B60),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => SpecialMenuListScreen(
                          recipesBloc: _recipesBloc,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),

        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
          child: TextField(
            onTapOutside: hideKeyboard,
            controller: _searchController,
            decoration: InputDecoration(
              hintText: context.l10n.searchByTitle,
              prefixIcon: const Icon(Icons.search),
              suffixIcon: state.searchQuery.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close),
                      tooltip: context.l10n.clear,
                      onPressed: _clearSearch,
                    ),
            ),
            onChanged: (value) {
              context.read<RecipesBloc>().add(
                FilterRecipesEvent(searchQuery: value),
              );
            },
          ),
        ),

        // Calorie filter. The card margin + inner padding keep the slider
        // away from the screen edges, where the system back-swipe gesture
        // would steal the drag.
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
          decoration: BoxDecoration(
            color: AppTheme.softFill,
            borderRadius: BorderRadius.circular(AppTheme.radiusM),
          ),
          child: Column(
            children: [
              SizedBox(
                height: 34,
                child: Row(
                  children: [
                    const Icon(
                      Icons.local_fire_department,
                      size: 18,
                      color: Colors.deepOrange,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      state.maxCalories == null
                          ? context.l10n.caloriesAny
                          : context.l10n.caloriesUpTo(state.maxCalories!),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    const Spacer(),
                    if (state.maxCalories != null)
                      TextButton(
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          textStyle: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onPressed: () {
                          context.read<RecipesBloc>().add(
                            FilterRecipesEvent(clearCalories: true),
                          );
                        },
                        child: Text(context.l10n.resetCalories),
                      ),
                  ],
                ),
              ),
              SizedBox(
                height: 24,
                child: Slider(
                  // Small inner padding: the panel's own padding already
                  // keeps the track ~32 px from the screen edges.
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  value: (state.maxCalories ?? 100).toDouble(),
                  min: 100,
                  max: 3000, // Slider upper bound
                  divisions: 28, // Step of 100 kcal
                  label: context.l10n.kcalValue(state.maxCalories ?? 100),
                  onChanged: (double value) {
                    context.read<RecipesBloc>().add(
                      FilterRecipesEvent(maxCalories: value.toInt()),
                    );
                  },
                ),
              ),
            ],
          ),
        ),

        // Category chips.
        SizedBox(
          height: 52,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            children: ['Все', ...AppStrings.recipeCategories].map((
              categoryName,
            ) {
              // 'Все' is the internal "all categories" value understood by the bloc.
              final bool isAll = categoryName == 'Все';
              final bool isSelected = isAll
                  ? (state.selectedCategory == null ||
                        state.selectedCategory!.isEmpty)
                  : (state.selectedCategory == categoryName);

              return Padding(
                padding: const EdgeInsets.only(right: 8.0),
                child: ChoiceChip(
                  avatar: isAll
                      ? null
                      : SvgPicture.asset(
                          AppStrings.getSvgAssetForCategory(categoryName),
                        ),
                  label: Text(
                    isAll
                        ? context.l10n.allCategories
                        : context.l10n.categoryLabel(categoryName),
                  ),
                  selected: isSelected,
                  onSelected: (selected) {
                    AnalyticsService.instance.categoryFilterSelected(categoryName);
                    context.read<RecipesBloc>().add(
                      FilterRecipesEvent(category: categoryName),
                    );
                  },
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildRecipeItem(BuildContext context, Recipe recipe) {
    return _SwipeToRevealDelete(
      key: ValueKey(recipe.id),
      onDelete: () {
        final bloc = context.read<RecipesBloc>();
        // Remember the position in the full list to restore it on undo.
        final originalIndex = bloc.state.allRecipes.indexWhere(
          (r) => r.id == recipe.id,
        );
        bloc.add(DeleteRecipeEvent(recipe.id));
        AnalyticsService.instance.recipeDeleted();

        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(context.l10n.recipeDeleted(recipe.title)),
              duration: const Duration(seconds: 5),
              // SnackBars with an action persist by default; auto-hide after 5 s.
              persist: false,
              action: SnackBarAction(
                label: context.l10n.undo,
                onPressed: () {
                  bloc.add(
                    RestoreRecipeEvent(
                      recipe,
                      originalIndex < 0 ? 0 : originalIndex,
                    ),
                  );
                  AnalyticsService.instance.recipeDeleteUndone();
                },
              ),
            ),
          );
      },
      child: _RecipeCard(
        recipe: recipe,
        onTap: () {
          AnalyticsService.instance.recipeOpened(source: 'recipes');
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => RecipeDetailScreen(
                recipe: recipe,
                recipesBloc: _recipesBloc,
              ),
            ),
          );
        },
        onLongPress: () {
          showModalBottomSheet(
            context: context,
            isScrollControlled: true,
            builder: (sheetContext) {
              return BlocProvider.value(
                value: BlocProvider.of<RecipesBloc>(context),
                child: AddRecipeBottomSheet(recipeToEdit: recipe),
              );
            },
          );
        },
      ),
    );
  }

  Recipe createRecipeFromOcr(String recognizedText) {
    // Split into lines to try to find the title.
    final lines = recognizedText
        .split('\n')
        .where((line) => line.trim().isNotEmpty)
        .toList();

    // The first non-empty line is the title, otherwise a default one.
    final title = lines.isNotEmpty
        ? lines.first
        : context.l10n.recipeFromScreenshot;

    // The whole text goes to the description.
    final description = recognizedText;

    return Recipe(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title,
      description: description,
      imageUrl: '',
      cookingTimeMinutes: 30,
      category: '',
      calories: 0,
      ingredients: [],
      steps: [],
    );
  }

  /// Opens the add-recipe sheet. A recipe shared from the app (see
  /// [RecipeShareText]) prefills the whole form; any other clipboard text goes
  /// to the ingredients field as is (title and description are filled in by
  /// hand); with an empty clipboard the form is empty.
  Future<void> onPasteButtonPressed() async {
    String? clipboardText;
    try {
      final ClipboardData? data = await Clipboard.getData(Clipboard.kTextPlain);
      clipboardText = data?.text?.trim();
    } catch (_) {
      // Clipboard may be unavailable on some platforms: fall back to an empty form.
    }
    if (!mounted) return;

    final hasText = clipboardText != null && clipboardText.isNotEmpty;
    final sharedRecipe = hasText ? RecipeShareText.tryParse(clipboardText) : null;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) {
        return BlocProvider.value(
          value: _recipesBloc,
          child: sharedRecipe != null
              ? AddRecipeBottomSheet(recipeToEdit: sharedRecipe, createNewRecipe: true)
              : AddRecipeBottomSheet(initialIngredientsText: hasText ? clipboardText : null),
        );
      },
    );
  }

  Future<void> _handleScanScreenshot() async {
    setState(() {
      _isScanning = true;
    });

    try {
      // 1. Pick a screenshot and recognize its text.
      final String? recognizedText = await _ocrService.pickAndRecognizeText();
      // final String? recognizedText = await TesseractOcrService().pickAndRecognizeText();
      if (recognizedText != null && recognizedText.isNotEmpty) {
        if (!mounted) return;

        // final universalText = universalNormalizeOcr(recognizedText);
        final recipe = createRecipeFromOcr(recognizedText);
        // final recipe = await GroqRecipeParserService.parseRecipe(recognizedText);
        // final recipe = await DeepSeekRecipeParserService.parseRecipe(recognizedText);

        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          builder: (sheetContext) {
            return BlocProvider.value(
              value: _recipesBloc, // pass the already created bloc
              child: AddRecipeBottomSheet(recipeToEdit: recipe),
            );
          },
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(context.l10n.scanError('$e'))));
    } finally {
      if (mounted) {
        setState(() {
          _isScanning = false;
        });
      }
    }
  }
}

/// Compact colored shortcut card on the main screen (weekly / special menus).
class _QuickActionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color color;
  final Color iconColor;
  final VoidCallback onTap;

  const _QuickActionCard({
    required this.icon,
    required this.title,
    required this.color,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      borderRadius: BorderRadius.circular(AppTheme.radiusM),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppTheme.radiusM),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: const BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 18),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Swiping the child to the left reveals a red «Delete» button; the item is
/// deleted only when that button is tapped. Tapping the child while the
/// button is shown (or swiping back) closes it.
class _SwipeToRevealDelete extends StatefulWidget {
  final Widget child;
  final VoidCallback onDelete;

  const _SwipeToRevealDelete({
    super.key,
    required this.child,
    required this.onDelete,
  });

  @override
  State<_SwipeToRevealDelete> createState() => _SwipeToRevealDeleteState();
}

class _SwipeToRevealDeleteState extends State<_SwipeToRevealDelete>
    with SingleTickerProviderStateMixin {
  /// How far the card slides to the left when the button is open.
  static const double _revealWidth = 104;

  /// Width of the button itself (the rest is the gap next to the card).
  static const double _buttonWidth = 88;

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );

  bool get _isOpen => _controller.value > 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _open() => _controller.animateTo(1, curve: Curves.easeOut);

  void _close() => _controller.animateTo(0, curve: Curves.easeOut);

  void _onDragUpdate(DragUpdateDetails details) {
    // Dragging left (negative delta) opens.
    _controller.value -= (details.primaryDelta ?? 0) / _revealWidth;
  }

  void _onDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (velocity < -300) {
      _open();
    } else if (velocity > 300) {
      _close();
    } else if (_controller.value > 0.5) {
      _open();
    } else {
      _close();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragUpdate: _onDragUpdate,
      onHorizontalDragEnd: _onDragEnd,
      child: AnimatedBuilder(
        animation: _controller,
        child: widget.child,
        builder: (context, child) {
          return Stack(
            children: [
              // The button is built only while revealed, so it never peeks out
              // from behind the card's rounded corners.
              if (_isOpen)
                Positioned(
                  // Same insets as the card margin from the theme.
                  top: 6,
                  bottom: 6,
                  right: 16,
                  width: _buttonWidth,
                  child: Opacity(
                    opacity: _controller.value,
                    child: Material(
                      color: colorScheme.error,
                      borderRadius: BorderRadius.circular(AppTheme.radiusL),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () {
                          _controller.value = 0;
                          widget.onDelete();
                        },
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.delete_outline, color: colorScheme.onError),
                            const SizedBox(height: 4),
                            Text(
                              context.l10n.delete,
                              style: TextStyle(
                                color: colorScheme.onError,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              Transform.translate(
                offset: Offset(-_controller.value * _revealWidth, 0),
                child: _isOpen
                    // While open, a tap on the card just closes the button.
                    ? GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: _close,
                        child: IgnorePointer(child: child),
                      )
                    : child,
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Recipe list item: category tile, title, short description and meta pills.
class _RecipeCard extends StatelessWidget {
  final Recipe recipe;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _RecipeCard({
    required this.recipe,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final description = recipe.description?.trim() ?? '';
    final minutes = recipe.cookingTimeMinutes ?? 0;
    final calories = recipe.calories ?? 0;

    return Card(
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              CategoryAvatar(category: recipe.category, size: 64),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      recipe.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (description.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    // Zero means "not specified", so such pills are hidden.
                    if (minutes > 0 || calories > 0) ...[
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (minutes > 0)
                            InfoPill(
                              icon: Icons.schedule,
                              text: context.l10n.minutesValue(minutes),
                            ),
                          if (calories > 0)
                            CaloriesPill(text: context.l10n.kcalValue(calories)),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
