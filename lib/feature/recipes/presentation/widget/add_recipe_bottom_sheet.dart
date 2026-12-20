import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/common_widgets.dart';
import '../../domain/entities/recipe.dart';
import '../../domain/ingredient_parser.dart';
import '../../../../l10n/l10n_helpers.dart';
import '../bloc/recipes_bloc.dart';
import '../../../../services/analytics_service.dart';

class AddRecipeBottomSheet extends StatefulWidget {
  final Recipe? recipeToEdit;
  final bool? createNewRecipe;

  /// Raw text (e.g. from the clipboard) to put into the ingredients field of a
  /// new recipe as is. Each line is parsed into an ingredient on save.
  final String? initialIngredientsText;

  const AddRecipeBottomSheet({
    super.key,
    this.recipeToEdit,
    this.createNewRecipe,
    this.initialIngredientsText,
  });

  @override
  State<AddRecipeBottomSheet> createState() => _AddRecipeBottomSheetState();
}

class _AddRecipeBottomSheetState extends State<AddRecipeBottomSheet> {
  final _formKey = GlobalKey<FormState>();

  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _timeController = TextEditingController();
  final _imageUrlController = TextEditingController();
  final _ingredientsController = TextEditingController();
  final _caloriesController = TextEditingController();
  /// Stored value used when no (or an unknown) category is chosen.
  static const _defaultCategory = 'Другое';

  String _selectedCategory = _defaultCategory;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _timeController.dispose();
    _imageUrlController.dispose();
    _ingredientsController.dispose();
    _caloriesController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    if (widget.recipeToEdit != null) {
      _titleController.text = widget.recipeToEdit!.title;
      // `?? ''` so a missing value doesn't show up as the text "null".
      _descriptionController.text = widget.recipeToEdit!.description ?? '';
      _timeController.text = (widget.recipeToEdit!.cookingTimeMinutes ?? 0).toString();
      _imageUrlController.text = widget.recipeToEdit!.imageUrl ?? '';
      _caloriesController.text = (widget.recipeToEdit!.calories ?? 0).toString();
      final existingCategory = widget.recipeToEdit?.category;
      if (existingCategory != null && AppStrings.recipeCategories.contains(existingCategory)) {
        _selectedCategory = existingCategory;
      }
    }
  }

  bool _ingredientsInitialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Localizations aren't available in initState, so fill ingredients here once.
    if (_ingredientsInitialized) return;
    _ingredientsInitialized = true;
    final recipe = widget.recipeToEdit;
    if (recipe == null) {
      _ingredientsController.text = widget.initialIngredientsText ?? '';
      return;
    }

    final l10n = context.l10n;
    // "Name — amount unit" per line with localized units;
    // IngredientParser understands both Russian and English units on save.
    _ingredientsController.text = recipe.ingredients.map((e) {
      final quantity = l10n.quantity(e.amount, e.unit);
      return quantity.isEmpty ? e.name : '${e.name} — $quantity';
    }).join('\n');
  }

  /// Empty input is allowed (saved as 0); anything else must be a whole number.
  String? _optionalNumberValidator(String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty || int.tryParse(text) != null) return null;
    return context.l10n.enterNumber;
  }

  int _parseOptionalInt(String text) => int.tryParse(text.trim()) ?? 0;

  /// Same condition the save button uses to decide between add and update.
  bool get _isEditing => widget.recipeToEdit != null && widget.createNewRecipe != true;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        // Keep the save button above both the keyboard and the system
        // navigation bar.
        bottom: math.max(
          MediaQuery.viewInsetsOf(context).bottom,
          MediaQuery.viewPaddingOf(context).bottom,
        ),
        left: 20,
        right: 20,
      ),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                _isEditing ? context.l10n.editRecipe : context.l10n.newRecipe,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 20),
              TextFormField(
                onTapOutside: hideKeyboard,
                controller: _titleController,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: context.l10n.dishTitle,
                  prefixIcon: const Icon(Icons.restaurant),
                ),
                validator: (value) => value == null || value.isEmpty ? context.l10n.enterTitle : null,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: _selectedCategory,
                borderRadius: BorderRadius.circular(AppTheme.radiusM),
                decoration: InputDecoration(
                  labelText: context.l10n.category,
                  prefixIcon: Padding(
                    padding: const EdgeInsets.all(8),
                    child: CategoryAvatar(category: _selectedCategory, size: 32),
                  ),
                ),
                items: AppStrings.recipeCategories.map((String category) {
                  return DropdownMenuItem<String>(
                    value: category,
                    // Stored value stays Russian; only the label is localized.
                    child: Text(context.l10n.categoryLabel(category)),
                  );
                }).toList(),
                onChanged: (String? newValue) {
                  setState(() {
                    _selectedCategory = newValue ?? _defaultCategory;
                  });
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                onTapOutside: hideKeyboard,
                controller: _timeController,
                decoration: InputDecoration(
                  labelText: context.l10n.cookingTimeMinutes,
                  prefixIcon: const Icon(Icons.schedule),
                ),
                keyboardType: TextInputType.number,
                validator: _optionalNumberValidator,
              ),
              const SizedBox(height: 12),
              TextFormField(
                onTapOutside: hideKeyboard,
                controller: _caloriesController,
                decoration: InputDecoration(
                  labelText: context.l10n.caloriesKcal,
                  prefixIcon: const Icon(Icons.local_fire_department, color: Colors.deepOrange),
                ),
                keyboardType: TextInputType.number,
                validator: _optionalNumberValidator,
              ),
              const SizedBox(height: 12),
              TextFormField(
                onTapOutside: hideKeyboard,
                controller: _ingredientsController,
                decoration: InputDecoration(
                  labelText: context.l10n.ingredients,
                  helperText: context.l10n.ingredientsHint,
                  helperMaxLines: 2,
                  alignLabelWithHint: true,
                ),
                minLines: 4,
                maxLines: 10,
              ),
              const SizedBox(height: 12),
              TextFormField(
                onTapOutside: hideKeyboard,
                controller: _descriptionController,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: context.l10n.description,
                  alignLabelWithHint: true,
                ),
                minLines: 3,
                maxLines: 8,
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                  icon: const Icon(Icons.check),
                  label: Text(context.l10n.saveRecipe),
                  onPressed: () {
                    if (_formKey.currentState!.validate()) {
                      final Recipe savedRecipe;
                      if (widget.createNewRecipe == true || widget.recipeToEdit == null) {
                        final newRecipe = Recipe(
                          id: DateTime.now().millisecondsSinceEpoch.toString(),
                          title: _titleController.text,
                          description: _descriptionController.text,
                          cookingTimeMinutes: _parseOptionalInt(_timeController.text),
                          imageUrl: _imageUrlController.text,
                          category: _selectedCategory,
                          calories: _parseOptionalInt(_caloriesController.text),
                          ingredients: _ingredientsController.text
                              .split('\n')
                              .map((e) => e.trim())
                              .where((e) => e.isNotEmpty)
                              .map(IngredientParser.parse).toList(),
                          steps: widget.recipeToEdit?.steps,
                        );

                        context.read<RecipesBloc>().add(AddRecipeEvent(newRecipe));
                        savedRecipe = newRecipe;
                        // A prefilled "new" recipe comes from a shared recipe
                        // pasted from the clipboard; raw clipboard text only
                        // fills the ingredients.
                        AnalyticsService.instance.recipeAdded(
                          source: widget.recipeToEdit != null
                              ? 'shared'
                              : widget.initialIngredientsText != null
                                  ? 'clipboard'
                                  : 'manual',
                          category: _selectedCategory,
                        );
                      } else {
                        final updatedRecipe = Recipe(
                          id: widget.recipeToEdit!.id, // keep the original id
                          title: _titleController.text,
                          description: _descriptionController.text,
                          cookingTimeMinutes: _parseOptionalInt(_timeController.text),
                          imageUrl: _imageUrlController.text,
                          category: _selectedCategory,
                          calories: _parseOptionalInt(_caloriesController.text),
                          ingredients: _ingredientsController.text
                              .split('\n')
                              .map((e) => e.trim())
                              .where((e) => e.isNotEmpty)
                              .map(IngredientParser.parse).toList(),
                          steps: widget.recipeToEdit?.steps,
                        );
                        context.read<RecipesBloc>().add(UpdateRecipeEvent(updatedRecipe));
                        savedRecipe = updatedRecipe;
                        AnalyticsService.instance.recipeEdited();
                      }
                      // The caller (e.g. the detail screen) may show the saved data.
                      Navigator.pop(context, savedRecipe);
                    }
                  },
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}