import 'package:flutter/widgets.dart';

import '../core/constants/app_strings.dart';
import '../feature/recipes/domain/entities/recipe.dart';
import '../feature/recipes/domain/ingredient_parser.dart';
import '../l10n/l10n_helpers.dart';

/// Plain-text format used to share a recipe through messengers.
///
/// The text is readable by people without the app, and the app can turn it
/// back into a recipe when it is pasted from the clipboard. Lines are marked
/// with emoji, so parsing doesn't depend on the sender's language:
///
/// ```
/// 🍲 Борщ
/// 🏷 Категория: Супы
/// ⏱ 60 мин
/// 🔥 250 ккал
///
/// 🛒 Ингредиенты:
/// • Свёкла — 2 шт.
///
/// 📝 Описание:
/// ...
///
/// 📲 Отправлено из приложения «My Yummy Recipes»
/// ```
class RecipeShareText {
  RecipeShareText._();

  static const _title = '🍲';
  static const _category = '🏷';
  static const _time = '⏱';
  static const _calories = '🔥';
  static const _ingredients = '🛒';
  static const _description = '📝';
  static const _signature = '📲';
  static const _bullet = '•';

  /// Builds the text in the language of [l10n]. Zero time/calories
  /// ("not specified") and empty sections are left out.
  static String build(Recipe recipe, AppLocalizations l10n) {
    final minutes = recipe.cookingTimeMinutes ?? 0;
    final calories = recipe.calories ?? 0;
    final description = recipe.description?.trim() ?? '';

    final lines = <String>[
      '$_title ${recipe.title.trim()}',
      '$_category ${l10n.category}: ${l10n.categoryLabel(recipe.category)}',
      if (minutes > 0) '$_time ${l10n.minutesValue(minutes)}',
      if (calories > 0) '$_calories ${l10n.kcalValue(calories)}',
      if (recipe.ingredients.isNotEmpty) ...[
        '',
        '$_ingredients ${l10n.ingredients}:',
        for (final ing in recipe.ingredients) '$_bullet ${_ingredientLine(ing, l10n)}',
      ],
      if (description.isNotEmpty) ...['', '$_description ${l10n.description}:', description],
      '',
      '$_signature ${l10n.sharedFromApp}',
    ];
    return lines.join('\n');
  }

  /// Parses text produced by [build] (in any supported language), or returns
  /// null if [text] is not a shared recipe. Text before the title line
  /// (e.g. "Forwarded message") is ignored. The result gets a new id.
  static Recipe? tryParse(String text) {
    // Messengers may add or drop emoji variation selectors.
    final lines = text.replaceAll('️', '').replaceAll('\r', '').split('\n');

    final titleIndex = lines.indexWhere((l) => l.trimLeft().startsWith(_title));
    if (titleIndex < 0) return null;
    final title = _rest(lines[titleIndex], _title);
    if (title.isEmpty) return null;

    String? category;
    var minutes = 0;
    var calories = 0;
    final ingredients = <IngredientEntity>[];
    final description = <String>[];
    var hasSection = false;
    String? section; // _ingredients or _description

    for (final raw in lines.skip(titleIndex + 1)) {
      final line = raw.trim();
      if (line.startsWith(_signature)) break;

      // Header fields come before the sections; later such lines are content.
      if (section == null && line.startsWith(_category)) {
        category = _categoryFromLabel(_afterColon(_rest(line, _category)));
      } else if (section == null && line.startsWith(_time)) {
        minutes = _firstInt(line);
      } else if (section == null && line.startsWith(_calories)) {
        calories = _firstInt(line);
      } else if (section != _description && line.startsWith(_ingredients)) {
        section = _ingredients;
        hasSection = true;
      } else if (line.startsWith(_description)) {
        section = _description;
        hasSection = true;
      } else if (section == _ingredients) {
        final item = line.replaceFirst(RegExp(r'^[•\-*]\s*'), '').trim();
        if (item.isNotEmpty) ingredients.add(IngredientParser.parse(item));
      } else if (section == _description) {
        description.add(raw.trimRight());
      }
    }

    // A lone "🍲 something" line isn't enough to treat the text as ours.
    if (!hasSection && category == null) return null;

    return Recipe(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title,
      description: description.join('\n').trim(),
      imageUrl: '',
      cookingTimeMinutes: minutes,
      category: category ?? AppStrings.recipeCategories.last,
      calories: calories,
      ingredients: ingredients,
      steps: const [],
    );
  }

  /// "Name — quantity" with localized units; [IngredientParser] reads both languages.
  static String _ingredientLine(IngredientEntity ing, AppLocalizations l10n) {
    final quantity = l10n.quantity(ing.amount, ing.unit);
    return quantity.isEmpty ? ing.name : '${ing.name} — $quantity';
  }

  static String _rest(String line, String marker) =>
      line.trim().substring(marker.length).trim();

  static String _afterColon(String text) {
    final i = text.indexOf(':');
    return (i < 0 ? text : text.substring(i + 1)).trim();
  }

  static int _firstInt(String text) =>
      int.tryParse(RegExp(r'\d+').firstMatch(text)?.group(0) ?? '') ?? 0;

  /// Localized category label (Russian or English) → stored Russian value.
  static String? _categoryFromLabel(String label) {
    final needle = label.toLowerCase();
    for (final locale in AppLocalizations.supportedLocales) {
      final l10n = lookupAppLocalizations(Locale(locale.languageCode));
      for (final stored in AppStrings.recipeCategories) {
        if (l10n.categoryLabel(stored).toLowerCase() == needle) return stored;
      }
    }
    return null;
  }
}
