import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_yami_recipes/core/constants/app_strings.dart';
import 'package:my_yami_recipes/feature/recipes/data/default_recipes.dart';
import 'package:my_yami_recipes/feature/recipes/domain/entities/recipe.dart';
import 'package:my_yami_recipes/feature/recipes/domain/ingredient_parser.dart';
import 'package:my_yami_recipes/l10n/l10n_helpers.dart';

Recipe _user(String id) => Recipe(
      id: id,
      title: 'User $id',
      description: '',
      imageUrl: '',
      cookingTimeMinutes: 0,
      category: 'Другое',
      calories: 0,
      ingredients: const [],
      steps: const [],
    );

DefaultRecipe _default(String id) => DefaultRecipe(
      id: id,
      category: 'Супы',
      ru: DefaultRecipeText(title: 'RU $id', ingredients: const [], description: ''),
      en: DefaultRecipeText(title: 'EN $id', ingredients: const [], description: ''),
    );

void main() {
  group('mergeDefaultRecipes', () {
    final defaults = [_default('default_a'), _default('default_b')];

    test('first launch adds all defaults in the device language', () {
      final r = mergeDefaultRecipes(recipes: [], seededIds: {}, languageCode: 'en', defaults: defaults)!;
      expect(r.recipes.map((e) => e.title), ['EN default_a', 'EN default_b']);
      expect(r.seededIds, {'default_a', 'default_b'});
    });

    test('update: user recipes kept, new defaults appended at the end', () {
      final r = mergeDefaultRecipes(
        recipes: [_user('1700000000000'), _default('default_a').toRecipe('ru')],
        seededIds: {'default_a'},
        languageCode: 'ru',
        defaults: defaults,
      )!;
      expect(r.recipes.map((e) => e.id), ['1700000000000', 'default_a', 'default_b']);
    });

    test('deleted default does not come back; nothing new → null', () {
      expect(
        mergeDefaultRecipes(
          recipes: [_user('1')],
          seededIds: {'default_a', 'default_b'},
          languageCode: 'ru',
          defaults: defaults,
        ),
        isNull,
      );
    });

    test('an existing recipe with a default id is not duplicated or replaced', () {
      final edited = _user('default_a');
      final r = mergeDefaultRecipes(recipes: [edited], seededIds: {}, languageCode: 'ru', defaults: defaults)!;
      expect(r.recipes.first, same(edited));
      expect(r.recipes.map((e) => e.id), ['default_a', 'default_b']);
    });
  });

  group('defaultRecipes data', () {
    test('ids are unique, prefixed and categories are known', () {
      final ids = defaultRecipes.map((d) => d.id).toList();
      expect(ids.toSet().length, ids.length);
      for (final d in defaultRecipes) {
        expect(d.id, startsWith('default_'));
        expect(AppStrings.recipeCategories, contains(d.category));
      }
    });

    test('both languages are filled and have the same ingredient units', () {
      for (final d in defaultRecipes) {
        for (final t in [d.ru, d.en]) {
          expect(t.title.trim(), isNotEmpty, reason: d.id);
          expect(t.description.trim(), isNotEmpty, reason: d.id);
        }
        expect(d.en.ingredients.map((i) => i.unit), d.ru.ingredients.map((i) => i.unit), reason: d.id);
      }
    });

    test('Russian ingredients survive the edit form round trip', () {
      for (final d in defaultRecipes) {
        for (final ing in d.ru.ingredients) {
          final parsed = IngredientParser.parse(ing.displayText);
          expect(parsed.displayText, ing.displayText, reason: '${d.id}: ${ing.displayText}');
        }
      }
    });

    test('English ingredients survive the edit form round trip (localized units)', () {
      final l10n = lookupAppLocalizations(const Locale('en'));
      for (final d in defaultRecipes) {
        for (final ing in d.en.ingredients) {
          // Same line the edit form shows: "Name — localized quantity".
          final quantity = l10n.quantity(ing.amount, ing.unit);
          final line = quantity.isEmpty ? ing.name : '${ing.name} — $quantity';
          final parsed = IngredientParser.parse(line);
          expect(parsed.displayText, ing.displayText, reason: '${d.id}: $line');
        }
      }
    });
  });
}
