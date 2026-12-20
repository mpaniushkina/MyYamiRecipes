import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_yami_recipes/feature/recipes/domain/entities/recipe.dart';
import 'package:my_yami_recipes/l10n/app_localizations.dart';
import 'package:my_yami_recipes/services/recipe_share_text.dart';

const _recipe = Recipe(
  id: '42',
  title: 'Борщ',
  description: 'Сварить бульон.\n\nДобавить овощи.',
  imageUrl: '',
  cookingTimeMinutes: 90,
  category: 'Супы',
  calories: 250,
  ingredients: [
    IngredientEntity(name: 'Свёкла', amount: '2', unit: 'шт.'),
    IngredientEntity(name: 'Говядина', amount: '500', unit: 'г'),
    IngredientEntity(name: 'Соль', amount: 'по вкусу', unit: ''),
    IngredientEntity(name: 'Лавровый лист', amount: '', unit: ''),
  ],
  steps: [],
);

void _expectSameRecipe(Recipe parsed) {
  expect(parsed.id, isNot('42'));
  expect(parsed.title, 'Борщ');
  expect(parsed.category, 'Супы');
  expect(parsed.cookingTimeMinutes, 90);
  expect(parsed.calories, 250);
  expect(parsed.description, 'Сварить бульон.\n\nДобавить овощи.');
  expect(
    parsed.ingredients.map((i) => i.displayText),
    _recipe.ingredients.map((i) => i.displayText),
  );
}

void main() {
  for (final lang in ['ru', 'en']) {
    test('round trip ($lang)', () {
      final text = RecipeShareText.build(_recipe, lookupAppLocalizations(Locale(lang)));
      _expectSameRecipe(RecipeShareText.tryParse(text)!);
    });
  }

  test('tolerates forwarded header and emoji variation selectors', () {
    final text = RecipeShareText.build(_recipe, lookupAppLocalizations(const Locale('ru')));
    final forwarded = 'Пересланное сообщение\n${text.replaceAll('⏱', '⏱️').replaceAll('\n', '\r\n')}';
    _expectSameRecipe(RecipeShareText.tryParse(forwarded)!);
  });

  test('zero time/calories and empty sections are omitted and read back as 0', () {
    const bare = Recipe(
      id: '1',
      title: 'Чай',
      description: '',
      imageUrl: '',
      cookingTimeMinutes: 0,
      category: 'Напитки',
      calories: 0,
      ingredients: [],
      steps: [],
    );
    final text = RecipeShareText.build(bare, lookupAppLocalizations(const Locale('en')));
    expect(text, isNot(contains('⏱')));
    expect(text, isNot(contains('🛒')));
    final parsed = RecipeShareText.tryParse(text)!;
    expect(parsed.title, 'Чай');
    expect(parsed.category, 'Напитки');
    expect(parsed.cookingTimeMinutes, 0);
    expect(parsed.ingredients, isEmpty);
  });

  test('ordinary text is not a shared recipe', () {
    expect(RecipeShareText.tryParse('Мука 200 г\nСахар 100 г'), isNull);
    expect(RecipeShareText.tryParse('🍲 Вкусно!'), isNull);
  });
}
