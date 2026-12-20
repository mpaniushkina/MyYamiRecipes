import '../domain/entities/recipe.dart';

/// Recipes preinstalled with the app.
///
/// Rules for editing this list:
/// - Every id starts with `default_` (user recipes use millisecond timestamps,
///   so they never clash) and **must never change** once released: the id is
///   how the app knows a default was already added.
/// - New recipes are simply appended; on the next launch they are added to
///   every user's list (see [mergeDefaultRecipes]) without touching other recipes.
/// - Editing an already released recipe here does NOT update users who already
///   have it (their copy may be edited by them).
/// - Units are stored in Russian normalized form (see IngredientParser) for both
///   languages — the UI localizes them. Known amount phrases ("по вкусу",
///   "на кончике ножа") are stored in Russian too; other text goes to the name.
class DefaultRecipe {
  final String id;

  /// Stored (Russian) category value from AppStrings.recipeCategories.
  final String category;
  final DefaultRecipeText ru;
  final DefaultRecipeText en;

  const DefaultRecipe({
    required this.id,
    required this.category,
    required this.ru,
    required this.en,
  });

  /// Recipe in the given language (`ru`, anything else → English).
  Recipe toRecipe(String languageCode) {
    final text = languageCode == 'ru' ? ru : en;
    return Recipe(
      id: id,
      title: text.title,
      description: text.description,
      imageUrl: '',
      cookingTimeMinutes: 0,
      category: category,
      calories: 0,
      ingredients: text.ingredients,
      steps: const [],
    );
  }
}

class DefaultRecipeText {
  final String title;
  final List<IngredientEntity> ingredients;
  final String description;

  const DefaultRecipeText({
    required this.title,
    required this.ingredients,
    required this.description,
  });
}

/// Adds defaults that were never added before to the end of [recipes].
///
/// [seededIds] are ids of defaults added on earlier launches: those are skipped
/// even if the user deleted them, so deleted defaults don't come back.
/// A default whose id is already in [recipes] is only marked as seeded.
/// Returns null when there is nothing new.
({List<Recipe> recipes, Set<String> seededIds})? mergeDefaultRecipes({
  required List<Recipe> recipes,
  required Set<String> seededIds,
  required String languageCode,
  List<DefaultRecipe>? defaults,
}) {
  final pending = (defaults ?? defaultRecipes).where((d) => !seededIds.contains(d.id)).toList();
  if (pending.isEmpty) return null;

  final existingIds = recipes.map((r) => r.id).toSet();
  return (
    recipes: [
      ...recipes,
      for (final d in pending)
        if (!existingIds.contains(d.id)) d.toRecipe(languageCode),
    ],
    seededIds: {...seededIds, ...pending.map((d) => d.id)},
  );
}

IngredientEntity _i(String name, [String amount = '', String unit = '']) =>
    IngredientEntity(name: name, amount: amount, unit: unit);

const _cup = 'стакан';
const _pcs = 'шт.';
const _g = 'г';
const _tbsp = 'ст. л.';
const _toTaste = 'по вкусу';
const _knifeTip = 'на кончике ножа';
const _tsp = 'ч. л.';
const _kg = 'кг';
const _l = 'л';
const _pack = 'уп.';
const _forFrying = 'для жарки';

final List<DefaultRecipe> defaultRecipes = [
  DefaultRecipe(
    id: 'default_charlotte',
    category: 'Выпечка',
    ru: DefaultRecipeText(
      title: 'Яблочный пирог «Шарлотка»',
      ingredients: [
        _i('Яйца', '3', _pcs),
        _i('Сахар', '1', _cup),
        _i('Мука', '1', _cup),
        _i('Сливочное масло (+ ещё для формы и к яблокам)', '50', _g),
        _i('Сухари (для посыпки формы)'),
        _i('Яблоки', _toTaste),
      ],
      description: 'Смазать форму сливочным маслом, стенки посыпать сухарями. '
          'Нарезать яблоки небольшими дольками, выложить на дно формы, между дольками '
          'положить маленькие кусочки сливочного масла. Взбить яйца с сахаром, добавить '
          'муку, хорошо перемешать и вылить в форму. Выпекать в умеренно горячей духовке '
          'не менее 40 минут.',
    ),
    en: DefaultRecipeText(
      title: 'Apple pie “Charlotte”',
      ingredients: [
        _i('Eggs', '3', _pcs),
        _i('Sugar', '1', _cup),
        _i('Flour', '1', _cup),
        _i('Butter (+ extra for the pan and the apples)', '50', _g),
        _i('Breadcrumbs (for dusting the pan)'),
        _i('Apples', _toTaste),
      ],
      description: 'Grease the pan with butter and sprinkle the sides with breadcrumbs. '
          'Cut the apples into small wedges and lay them on the bottom of the pan, placing '
          'small pieces of butter between them. Beat the eggs with the sugar, add the flour, '
          'mix well and pour into the pan. Bake in a moderately hot oven for at least '
          '40 minutes.',
    ),
  ),
  DefaultRecipe(
    id: 'default_napoleon',
    category: 'Десерты',
    ru: DefaultRecipeText(
      title: 'Торт «Наполеон»',
      ingredients: [
        _i('Вода', '1', _cup),
        _i('Яйца', '2', _pcs),
        _i('Уксус', '1', _tbsp),
        _i('Мука (сколько возьмёт тесто + ещё 1 стакан при замесе с маслом)'),
        _i('Сливочное масло', '200', _g),
        _i('Заварной крем', _toTaste),
      ],
      description: 'Подсолить воду, добавить яйца и уксус, замесить тесто с мукой. '
          'Затем изрубить в тесто 200 г сливочного масла и вымешивать, добавляя ещё '
          '1 стакан муки. Дать тесту немного полежать в холоде, разделить на 6–7 частей, '
          'раскатать, выложить на противень и испечь коржи. Готовые коржи прослоить '
          'заварным кремом.',
    ),
    en: DefaultRecipeText(
      title: 'Napoleon cake',
      ingredients: [
        _i('Water', '1', _cup),
        _i('Eggs', '2', _pcs),
        _i('Vinegar', '1', _tbsp),
        _i('Flour (as much as the dough takes + 1 more cup when kneading with butter)'),
        _i('Butter', '200', _g),
        _i('Custard', _toTaste),
      ],
      description: 'Salt the water, add the eggs and vinegar and knead a dough with flour. '
          'Then chop 200 g of butter into the dough and knead, adding 1 more cup '
          'of flour. Let the dough rest in the cold for a while, divide it into 6–7 parts, '
          'roll them out, place on a baking sheet and bake the layers. Spread the finished '
          'layers with custard.',
    ),
  ),
  DefaultRecipe(
    id: 'default_custard',
    category: 'Десерты',
    ru: DefaultRecipeText(
      title: 'Заварной крем',
      ingredients: [
        _i('Яйца', '3', _pcs),
        _i('Сахар', '1', _cup),
        _i('Мука', '2', _tbsp),
        _i('Молоко', '2', _cup),
      ],
      description: 'Смешать ингредиенты и поставить на огонь; как только крем закипит '
          'и забулькает — он готов.',
    ),
    en: DefaultRecipeText(
      title: 'Custard',
      ingredients: [
        _i('Eggs', '3', _pcs),
        _i('Sugar', '1', _cup),
        _i('Flour', '2', _tbsp),
        _i('Milk', '2', _cup),
      ],
      description: 'Mix the ingredients and put them on the heat; as soon as the custard '
          'comes to a boil and starts to bubble, it is ready.',
    ),
  ),
  DefaultRecipe(
    id: 'default_eclairs',
    category: 'Выпечка',
    ru: DefaultRecipeText(
      title: 'Эклеры',
      ingredients: [
        _i('Вода', '1', _cup),
        _i('Сливочное масло', '200', _g),
        _i('Мука', '1', _cup),
        _i('Яйца', '5-6', _pcs),
        _i('Соль', '1', 'щепотка'),
        _i('Заварной крем (для начинки)'),
      ],
      description: 'Вскипятить воду в кастрюле, растопить в ней масло, снять с огня, '
          'быстро всыпать муку и перемешать. В остывшую массу вбивать по одному яйцу, '
          'добавить соль. Выкладывать на сухой противень по пол-столовой ложки массы '
          'и выпекать в горячей духовке. У готовых заготовок надрезать дно и наполнить '
          'их заварным кремом.',
    ),
    en: DefaultRecipeText(
      title: 'Eclairs',
      ingredients: [
        _i('Water', '1', _cup),
        _i('Butter', '200', _g),
        _i('Flour', '1', _cup),
        _i('Eggs', '5-6', _pcs),
        _i('Salt', '1', 'щепотка'),
        _i('Custard (for the filling)'),
      ],
      description: 'Bring the water to a boil in a saucepan and melt the butter in it, '
          'remove from the heat, quickly add the flour and stir. Beat the eggs into the '
          'cooled mixture one at a time and add the salt. Drop half-tablespoons of the dough '
          'onto a dry baking sheet and bake in a hot oven. Cut the bottoms of the finished '
          'puffs and fill them with custard.',
    ),
  ),
  DefaultRecipe(
    id: 'default_mushroom_cookies',
    category: 'Выпечка',
    ru: DefaultRecipeText(
      title: 'Печенье «Боровики»',
      ingredients: [
        _i('Мука (+ ещё для теста на ножки)', '1', _cup),
        _i('Сахар', '1/2', _cup),
        _i('Сметана', '1', _cup),
        _i('Сливочное масло', '100', _g),
        _i('Сода', _knifeTip),
        _i('Сахарный сироп (для склеивания)'),
        _i('Глазурь из сахара и какао (для шляпок)'),
      ],
      description: 'Замесить тесто и разделить на две части. Из одной вылепить «шляпки», '
          'во вторую добавить муки, чтобы тесто стало круче, и вылепить «ножки». Выложить '
          'на противень и выпекать при 180 °C около 30 минут. Сварить сахарный сироп, '
          'обмакнуть в него ножку и соединить со шляпкой; шляпки покрыть глазурью из сахара '
          'и какао.',
    ),
    en: DefaultRecipeText(
      title: '“Mushroom” cookies',
      ingredients: [
        _i('Flour (+ extra for the stem dough)', '1', _cup),
        _i('Sugar', '1/2', _cup),
        _i('Sour cream', '1', _cup),
        _i('Butter', '100', _g),
        _i('Baking soda', _knifeTip),
        _i('Sugar syrup (for gluing)'),
        _i('Sugar and cocoa glaze (for the caps)'),
      ],
      description: 'Knead the dough and divide it into two parts. Shape “caps” from one part; '
          'add more flour to the other to make a stiffer dough and shape “stems”. Place on '
          'a baking sheet and bake at 180 °C for about 30 minutes. Boil a sugar syrup, dip '
          'each stem into it and attach it to a cap; cover the caps with a sugar and cocoa '
          'glaze.',
    ),
  ),
  DefaultRecipe(
    id: 'default_honey_cake',
    category: 'Десерты',
    ru: DefaultRecipeText(
      title: 'Медовый торт на сковороде',
      ingredients: [
        _i('Яйца', '2', _pcs),
        _i('Сахар', '1', _cup),
        _i('Жидкий мёд', '2', _tbsp),
        _i('Соль', '1/4', _tbsp),
        _i('Сода', _knifeTip),
        _i('Сливочное масло', '100', _g),
        _i('Мука (1 стакан при замесе, остальное — подсыпать)', '4', _cup),
        _i('Крем', '1,5', _cup),
        _i('Крошка из печенья или обрезков коржей (для посыпки)'),
      ],
      description: 'Слегка присыпать сковороду мукой. Соединить яйца, сахар, мёд, соль, '
          'соду, масло и 1 стакан муки, тщательно перемешать, подсыпая муку, пока тесто '
          'не станет густым (всего около 4 стаканов). Раскатать, испечь коржи на сковороде '
          'и промазать их кремом; верх и края торта тоже смазать кремом и обсыпать крошкой.',
    ),
    en: DefaultRecipeText(
      title: 'Skillet honey cake',
      ingredients: [
        _i('Eggs', '2', _pcs),
        _i('Sugar', '1', _cup),
        _i('Liquid honey', '2', _tbsp),
        _i('Salt', '1/4', _tbsp),
        _i('Baking soda', _knifeTip),
        _i('Butter', '100', _g),
        _i('Flour (1 cup for the dough, add the rest gradually)', '4', _cup),
        _i('Cream filling', '1.5', _cup),
        _i('Cookie or cake-trimming crumbs (for topping)'),
      ],
      description: 'Lightly dust the skillet with flour. Combine the eggs, sugar, honey, salt, '
          'baking soda, butter and 1 cup of flour, mix thoroughly and keep adding flour until '
          'the dough is thick (about 4 cups in total). Roll out, bake the layers in the skillet '
          'and spread them with cream; also cover the top and sides of the cake with cream and '
          'sprinkle with crumbs.',
    ),
  ),
  DefaultRecipe(
    id: 'default_savory_raffaello',
    category: 'Закуски',
    ru: DefaultRecipeText(
      title: 'Несладкие «Рафаэлки»',
      ingredients: [
        _i('Плавленые сырки', '3', _pcs),
        _i('Арахис с паприкой (несладкий)', '1', 'пакетик'),
        _i('Крабовые палочки', '200', _g),
        _i('Грецкие орехи', '2', _pcs),
        _i('Яйца (слегка отваренные, желток жидкий)', '2', _pcs),
        _i('Чеснок', _toTaste),
        _i('Зелень', _toTaste),
      ],
      description: 'Размять сырки, чеснок, грецкие орехи и яйца до однородной массы. '
          'Скатать шарики, спрятав внутрь каждого орешек арахиса. Обвалять шарики '
          'в натёртых крабовых палочках; по вкусу добавить соль и зелень.',
    ),
    en: DefaultRecipeText(
      title: 'Savory “Raffaello” balls',
      ingredients: [
        _i('Processed cheese', '3', _pcs),
        _i('Paprika peanuts (unsweetened)', '1', 'пакетик'),
        _i('Crab sticks', '200', _g),
        _i('Walnuts', '2', _pcs),
        _i('Eggs (lightly boiled, runny yolk)', '2', _pcs),
        _i('Garlic', _toTaste),
        _i('Herbs', _toTaste),
      ],
      description: 'Mash the cheese, garlic, walnuts and eggs into a smooth mixture. '
          'Roll into balls, hiding a peanut inside each one. Roll the balls in grated '
          'crab sticks; add salt and herbs to taste.',
    ),
  ),
  // ---------------- Batch 2 ----------------
  DefaultRecipe(
    id: 'default_khvorost',
    category: 'Выпечка',
    ru: DefaultRecipeText(
      title: 'Хворост',
      ingredients: [
        _i('Яйца', '1', _pcs),
        _i('Сахар', '1', _tbsp),
        _i('Водка', '50', _g),
        _i('Соль', _toTaste),
        _i('Мука (сколько возьмёт тесто)'),
        _i('Растительное масло', _forFrying),
      ],
      description: 'Замесить тесто, тонко раскатать, нарезать и обжарить во фритюре '
          'или в большом количестве масла.',
    ),
    en: DefaultRecipeText(
      title: 'Khvorost (crispy fried pastries)',
      ingredients: [
        _i('Eggs', '1', _pcs),
        _i('Sugar', '1', _tbsp),
        _i('Vodka', '50', _g),
        _i('Salt', _toTaste),
        _i('Flour (as much as the dough takes)'),
        _i('Vegetable oil', _forFrying),
      ],
      description: 'Knead the dough, roll it out thinly, cut into pieces and deep-fry '
          'or fry in plenty of oil.',
    ),
  ),
  DefaultRecipe(
    id: 'default_coconut_candies',
    category: 'Десерты',
    ru: DefaultRecipeText(
      title: 'Конфеты «Кокосовые»',
      ingredients: [
        _i('Сметана', '4', _tbsp),
        _i('Какао', '1,5', _tbsp),
        _i('Сахар', '150', _g),
        _i('Сливочное масло', '1/2', _cup),
        _i('Кокосовая стружка', _toTaste),
        _i('Печенье', _toTaste),
      ],
      description: 'Смешать ингредиенты, сформировать конфеты и обвалять их в кокосовой '
          'стружке или в крошке из печенья.',
    ),
    en: DefaultRecipeText(
      title: 'Coconut candies',
      ingredients: [
        _i('Sour cream', '4', _tbsp),
        _i('Cocoa', '1.5', _tbsp),
        _i('Sugar', '150', _g),
        _i('Butter', '1/2', _cup),
        _i('Shredded coconut', _toTaste),
        _i('Cookies', _toTaste),
      ],
      description: 'Mix the ingredients, shape into candies and roll them in shredded '
          'coconut or cookie crumbs.',
    ),
  ),
  DefaultRecipe(
    id: 'default_tender_ears',
    category: 'Выпечка',
    ru: DefaultRecipeText(
      title: 'Пирожное «Нежные ушки»',
      ingredients: [
        _i('Мука', '300', _g),
        _i('Сметана', '100', _g),
        _i('Сливочное масло', '1,5', _tbsp),
        _i('Сахар', '3', _tbsp),
        _i('Разрыхлитель или сода', '1', 'щепотка'),
        _i('Орехи и сахар (для начинки и посыпки)'),
      ],
      description: 'Замесить тесто, раскатать, посыпать сахаром и орехами, сформовать '
          '«ушки» и испечь.',
    ),
    en: DefaultRecipeText(
      title: '“Tender ears” pastries',
      ingredients: [
        _i('Flour', '300', _g),
        _i('Sour cream', '100', _g),
        _i('Butter', '1.5', _tbsp),
        _i('Sugar', '3', _tbsp),
        _i('Baking powder or baking soda', '1', 'щепотка'),
        _i('Nuts and sugar (for the filling and topping)'),
      ],
      description: 'Knead the dough, roll it out, sprinkle with sugar and nuts, shape '
          'into “ears” and bake.',
    ),
  ),
  DefaultRecipe(
    id: 'default_yolochka_cake',
    category: 'Десерты',
    ru: DefaultRecipeText(
      title: 'Торт «Ёлочка»',
      ingredients: [
        _i('Сметана', '1', _cup),
        _i('Сахар', '7', _tbsp),
        _i('Яйца', '4', _pcs),
        _i('Сода', '1/2', _tsp),
        _i('Какао или орехи'),
        _i('Сгущёнка или сметана (для 2-го коржа)'),
        _i('Мука', _toTaste),
      ],
      description: '1-й корж: 1/2 стакана сметаны, 5 ст. л. сахара, 1 яйцо, 1/2 ч. л. соды, '
          'какао или орехи.\n'
          '2-й корж: сгущёнка или сметана и мука.\n'
          'Крем: 3 яйца, 1/2 стакана сметаны, 2 ст. л. сахара.\n\n'
          'Испечь коржи и прослоить их кремом.',
    ),
    en: DefaultRecipeText(
      title: '“Yolochka” cake',
      ingredients: [
        _i('Sour cream', '1', _cup),
        _i('Sugar', '7', _tbsp),
        _i('Eggs', '4', _pcs),
        _i('Baking soda', '1/2', _tsp),
        _i('Cocoa or nuts'),
        _i('Condensed milk or sour cream (for the 2nd layer)'),
        _i('Flour', _toTaste),
      ],
      description: '1st layer: 1/2 cup sour cream, 5 tbsp sugar, 1 egg, 1/2 tsp baking soda, '
          'cocoa or nuts.\n'
          '2nd layer: condensed milk or sour cream and flour.\n'
          'Cream: 3 eggs, 1/2 cup sour cream, 2 tbsp sugar.\n\n'
          'Bake the layers and spread them with the cream.',
    ),
  ),
  DefaultRecipe(
    id: 'default_mayo_cookies',
    category: 'Выпечка',
    ru: DefaultRecipeText(
      title: 'Печенье на майонезе',
      ingredients: [
        _i('Сливочное масло', '200', _g),
        _i('Сахар', '2', _cup),
        _i('Яйца', '2', _pcs),
        _i('Майонез', '1', 'банка'),
        _i('Мука', '7-8', _cup),
      ],
      description: 'Замесить тесто, сформовать печенье и испечь.',
    ),
    en: DefaultRecipeText(
      title: 'Mayonnaise cookies',
      ingredients: [
        _i('Butter', '200', _g),
        _i('Sugar', '2', _cup),
        _i('Eggs', '2', _pcs),
        _i('Mayonnaise', '1', 'банка'),
        _i('Flour', '7-8', _cup),
      ],
      description: 'Knead the dough, shape the cookies and bake.',
    ),
  ),
  DefaultRecipe(
    id: 'default_sweet_salami',
    category: 'Десерты',
    ru: DefaultRecipeText(
      title: 'Сладкая «колбаска»',
      ingredients: [
        _i('Печенье', '400', _g),
        _i('Сливочное масло (растопить)', '1', _pack),
        _i('Сахар', '1', _cup),
        _i('Какао', '1', _tbsp),
        _i('Орехи', _toTaste),
      ],
      description: 'Измельчить печенье, смешать с растопленным сливочным маслом, сахаром и какао, '
          'сформовать колбаску и охладить.',
    ),
    en: DefaultRecipeText(
      title: 'Chocolate “salami”',
      ingredients: [
        _i('Cookies', '400', _g),
        _i('Butter (melted)', '1', _pack),
        _i('Sugar', '1', _cup),
        _i('Cocoa', '1', _tbsp),
        _i('Nuts', _toTaste),
      ],
      description: 'Crush the cookies, mix with the melted butter, sugar and cocoa, '
          'shape into a log and chill.',
    ),
  ),
  DefaultRecipe(
    id: 'default_sour_cream_pie',
    category: 'Выпечка',
    ru: DefaultRecipeText(
      title: 'Пирог «Сметанный»',
      ingredients: [
        _i('Яйца', '2', _pcs),
        _i('Сахар', '1', _cup),
        _i('Сметана', '1', _cup),
        _i('Мука', '1,5', _cup),
        _i('Сода (погасить уксусом)', '0,5', _tsp),
        _i('Какао (по желанию)', '1', _tbsp),
        _i('Крем', _toTaste),
      ],
      description: 'Взбить яйца с сахаром, добавить сметану, муку и гашёную соду '
          '(по желанию — какао). Испечь и прослоить кремом.',
    ),
    en: DefaultRecipeText(
      title: 'Sour cream pie',
      ingredients: [
        _i('Eggs', '2', _pcs),
        _i('Sugar', '1', _cup),
        _i('Sour cream', '1', _cup),
        _i('Flour', '1.5', _cup),
        _i('Baking soda (slaked with vinegar)', '0.5', _tsp),
        _i('Cocoa (optional)', '1', _tbsp),
        _i('Cream filling', _toTaste),
      ],
      description: 'Beat the eggs with the sugar, add the sour cream, flour and slaked '
          'baking soda (and cocoa if you like). Bake and layer with cream.',
    ),
  ),
  DefaultRecipe(
    id: 'default_curd_pie',
    category: 'Выпечка',
    ru: DefaultRecipeText(
      title: 'Пирог с творогом',
      ingredients: [
        _i('Сливочное масло', '1', _pack),
        _i('Мука (сколько возьмёт масло)'),
        _i('Творог', '1', _kg),
        _i('Яйца', '4', _pcs),
        _i('Сода', _toTaste),
      ],
      description: 'Изрубить сливочное масло с мукой в крошку. 2/3 крошки высыпать на сковороду, '
          'выложить сверху творог, смешанный с яйцами, присыпать оставшейся 1/3 крошки '
          'и испечь.',
    ),
    en: DefaultRecipeText(
      title: 'Cottage cheese crumble pie',
      ingredients: [
        _i('Butter', '1', _pack),
        _i('Flour (as much as the butter takes)'),
        _i('Cottage cheese', '1', _kg),
        _i('Eggs', '4', _pcs),
        _i('Baking soda', _toTaste),
      ],
      description: 'Chop the butter with the flour into crumbs. Spread 2/3 of the crumbs '
          'in a skillet, top with the cottage cheese mixed with the eggs, sprinkle with the '
          'remaining 1/3 of the crumbs and bake.',
    ),
  ),
  DefaultRecipe(
    id: 'default_grinder_cookies',
    category: 'Выпечка',
    ru: DefaultRecipeText(
      title: 'Печенье через мясорубку',
      ingredients: [
        _i('Сметана', '1', _cup),
        _i('Сливочное масло', '200', _g),
        _i('Сахар', '2/3', _cup),
        _i('Соль', _toTaste),
        _i('Сода', '0,5', _tsp),
        _i('Яйца', '2', _pcs),
        _i('Мука (сколько возьмёт тесто)'),
      ],
      description: 'Замесить тесто, пропустить его через мясорубку, нарезать печенье '
          'нужной длины и испечь.',
    ),
    en: DefaultRecipeText(
      title: 'Meat grinder cookies',
      ingredients: [
        _i('Sour cream', '1', _cup),
        _i('Butter', '200', _g),
        _i('Sugar', '2/3', _cup),
        _i('Salt', _toTaste),
        _i('Baking soda', '0.5', _tsp),
        _i('Eggs', '2', _pcs),
        _i('Flour (as much as the dough takes)'),
      ],
      description: 'Knead the dough, pass it through a meat grinder, cut the strips into '
          'cookies of the length you like and bake.',
    ),
  ),
  DefaultRecipe(
    id: 'default_sour_cream_frosting',
    category: 'Десерты',
    ru: DefaultRecipeText(
      title: 'Крем из сметаны',
      ingredients: [
        _i('Сметана (свежая)', '0,5', _l),
        _i('Сахар', '1', _cup),
      ],
      description: 'Взбить сметану с сахаром и промазать коржи.',
    ),
    en: DefaultRecipeText(
      title: 'Sour cream frosting',
      ingredients: [
        _i('Sour cream (fresh)', '0.5', _l),
        _i('Sugar', '1', _cup),
      ],
      description: 'Whip the sour cream with the sugar and spread it over the cake layers.',
    ),
  ),
  DefaultRecipe(
    id: 'default_plov',
    category: 'Основные блюда',
    ru: DefaultRecipeText(
      title: 'Плов',
      ingredients: [
        _i('Подсолнечное масло', _forFrying),
        _i('Лук', '0,5', _kg),
        _i('Морковь', '400', _g),
        _i('Мясо', _toTaste),
        _i('Рис', _toTaste),
        _i('Вода'),
        _i('Чеснок', '1', 'головка'),
        _i('Соль и красный перец', _toTaste),
      ],
      description: 'Раскалить масло, обжарить лук и морковь, добавить мясо и специи, '
          'потушить. Засыпать рис, залить водой, довести до готовности и вложить целую '
          'головку чеснока.',
    ),
    en: DefaultRecipeText(
      title: 'Plov (pilaf)',
      ingredients: [
        _i('Sunflower oil', _forFrying),
        _i('Onions', '0.5', _kg),
        _i('Carrots', '400', _g),
        _i('Meat', _toTaste),
        _i('Rice', _toTaste),
        _i('Water'),
        _i('Garlic', '1', 'головка'),
        _i('Salt and red pepper', _toTaste),
      ],
      description: 'Heat the oil, fry the onions and carrots, add the meat and spices '
          'and stew. Add the rice, pour in water, cook until done and press a whole head '
          'of garlic into the middle.',
    ),
  ),
  DefaultRecipe(
    id: 'default_mushroom_caviar',
    category: 'Закуски',
    ru: DefaultRecipeText(
      title: 'Икра грибная',
      ingredients: [
        _i('Сушёные грибы', _toTaste),
        _i('Лук', _toTaste),
        _i('Растительное масло', _forFrying),
        _i('Соль и перец', _toTaste),
      ],
      description: 'Отварить грибы до готовности, мелко порубить или пропустить через '
          'мясорубку. Обжарить с луком на растительном масле, посолить и поперчить.',
    ),
    en: DefaultRecipeText(
      title: 'Mushroom caviar',
      ingredients: [
        _i('Dried mushrooms', _toTaste),
        _i('Onions', _toTaste),
        _i('Vegetable oil', _forFrying),
        _i('Salt and pepper', _toTaste),
      ],
      description: 'Boil the mushrooms until tender, chop finely or pass through a meat '
          'grinder. Fry with onions in vegetable oil and season with salt and pepper.',
    ),
  ),
  DefaultRecipe(
    id: 'default_adjika',
    category: 'Заготовки',
    ru: DefaultRecipeText(
      title: 'Аджика',
      ingredients: [
        _i('Помидоры', '2,5', _kg),
        _i('Морковь', '1', _kg),
        _i('Яблоки', '1', _kg),
        _i('Сладкий перец', '1', _kg),
        _i('Горький перец (стручки)', '3', _pcs),
        _i('Лук (можно меньше)', '1', _kg),
        _i('Сахар (можно меньше)', '1', _cup),
        _i('Соль', '1/3', _cup),
        _i('Подсолнечное масло', '1', _cup),
        _i('Уксус', '100-300', _g),
        _i('Чеснок', '300', _g),
      ],
      description: 'Пропустить овощи через мясорубку, добавить сахар, соль и масло '
          'и тушить около 1 часа. В конце добавить уксус и измельчённый чеснок. '
          'Выход — около 4,5 л.',
    ),
    en: DefaultRecipeText(
      title: 'Adjika',
      ingredients: [
        _i('Tomatoes', '2.5', _kg),
        _i('Carrots', '1', _kg),
        _i('Apples', '1', _kg),
        _i('Bell peppers', '1', _kg),
        _i('Hot chili peppers (pods)', '3', _pcs),
        _i('Onions (or fewer)', '1', _kg),
        _i('Sugar (or less)', '1', _cup),
        _i('Salt', '1/3', _cup),
        _i('Sunflower oil', '1', _cup),
        _i('Vinegar', '100-300', _g),
        _i('Garlic', '300', _g),
      ],
      description: 'Pass the vegetables through a meat grinder, add the sugar, salt and oil '
          'and stew for about 1 hour. At the end add the vinegar and the minced garlic. '
          'Makes about 4.5 l.',
    ),
  ),
  DefaultRecipe(
    id: 'default_lecho',
    category: 'Заготовки',
    ru: DefaultRecipeText(
      title: 'Лечо',
      ingredients: [
        _i('Морковь', '1', _kg),
        _i('Лук', '1', _kg),
        _i('Сладкий перец', '1', _kg),
        _i('Помидоры', '3', _kg),
        _i('Соль', '100', _g),
        _i('Сахар', '300', _g),
        _i('Подсолнечное масло', '300', _g),
        _i('Уксус', '2', _tbsp),
      ],
      description: 'Нарезать овощи, перемешать с солью и оставить на 10–12 часов. '
          'Затем добавить сахар, масло и уксус, тушить 15–20 минут, разложить по банкам, '
          'простерилизовать и закатать. Выход — около 5 л.',
    ),
    en: DefaultRecipeText(
      title: 'Lecho',
      ingredients: [
        _i('Carrots', '1', _kg),
        _i('Onions', '1', _kg),
        _i('Bell peppers', '1', _kg),
        _i('Tomatoes', '3', _kg),
        _i('Salt', '100', _g),
        _i('Sugar', '300', _g),
        _i('Sunflower oil', '300', _g),
        _i('Vinegar', '2', _tbsp),
      ],
      description: 'Chop the vegetables, mix with the salt and leave for 10–12 hours. '
          'Then add the sugar, oil and vinegar, stew for 15–20 minutes, put into jars, '
          'sterilize and seal. Makes about 5 l.',
    ),
  ),
  DefaultRecipe(
    id: 'default_pickled_cucumbers',
    category: 'Заготовки',
    ru: DefaultRecipeText(
      title: 'Огурцы на зиму',
      ingredients: [
        _i('Огурцы'),
        _i('Вода (на 3-литровую банку)', '2', _l),
        _i('Соль', '3', _tbsp),
        _i('Сахар', '2', _tbsp),
        _i('Укроп', '3', _tbsp),
        _i('Уксус или лимонная кислота'),
        _i('Горчица (по желанию)', '1', _tbsp),
        _i('Приправы', _toTaste),
      ],
      description: 'Расчёт на 3-литровую банку. Огурцы с приправами уложить в банку '
          'и заготовить одним из способов:\n'
          '• залить холодным рассолом и выдержать;\n'
          '• залить кипятком с уксусом или лимонной кислотой;\n'
          '• несколько раз залить горячим рассолом, сливая его и снова доводя до кипения, '
          'затем закатать.',
    ),
    en: DefaultRecipeText(
      title: 'Pickled cucumbers',
      ingredients: [
        _i('Cucumbers'),
        _i('Water (per 3-liter jar)', '2', _l),
        _i('Salt', '3', _tbsp),
        _i('Sugar', '2', _tbsp),
        _i('Dill', '3', _tbsp),
        _i('Vinegar or citric acid'),
        _i('Mustard (optional)', '1', _tbsp),
        _i('Spices', _toTaste),
      ],
      description: 'Amounts are per 3-liter jar. Pack the cucumbers and spices into the jar '
          'and preserve them in one of these ways:\n'
          '• cover with cold brine and let stand;\n'
          '• cover with boiling water with vinegar or citric acid;\n'
          '• pour hot brine over them several times, draining it and bringing it back '
          'to a boil each time, then seal.',
    ),
  ),
  DefaultRecipe(
    id: 'default_zucchini_jam',
    category: 'Заготовки',
    ru: DefaultRecipeText(
      title: 'Варенье из кабачков',
      ingredients: [
        _i('Сахар', '1', _kg),
        _i('Вода', '1/2', _cup),
        _i('Кабачки (очищенные, кубиками)', '1', _kg),
        _i('Лимон (ошпаренный, с цедрой)', '1', _pcs),
      ],
      description: 'Сварить сироп из сахара и воды, опустить в него кубики кабачков, '
          'добавить нарезанный лимон и варить на слабом кипении 45 минут.',
    ),
    en: DefaultRecipeText(
      title: 'Zucchini jam',
      ingredients: [
        _i('Sugar', '1', _kg),
        _i('Water', '1/2', _cup),
        _i('Zucchini (peeled, diced)', '1', _kg),
        _i('Lemon (scalded, with zest)', '1', _pcs),
      ],
      description: 'Boil a syrup from the sugar and water, add the diced zucchini and the '
          'sliced lemon and simmer gently for 45 minutes.',
    ),
  ),
  // ---------------- Batch 3 ----------------
  DefaultRecipe(
    id: 'default_curly_boy_cake',
    category: 'Десерты',
    ru: DefaultRecipeText(
      title: 'Торт «Хлопец кучерявый»',
      ingredients: [
        _i('Сметана (в тесто)', '200', _g),
        _i('Сахар (в тесто)', '1', _cup),
        _i('Яйца', '2', _pcs),
        _i('Сгущёнка (+ остаток в крем по желанию)', '0,5', 'банка'),
        _i('Сода (гашёная)', '1', _tsp),
        _i('Мука', '1,5', _cup),
        _i('Какао (в 1/3 теста)'),
        _i('Сметана (на крем, отцедить)', '1', _l),
        _i('Сметана (на крем, взбить)', '1', _cup),
        _i('Сахар (в крем, меньше, если со сгущёнкой)', '0,5', _cup),
        _i('Продукты для помадки (см. описание)'),
      ],
      description: 'Тесто: смешать сметану, сахар, яйца, сгущёнку, гашёную соду и муку — '
          'тесто должно быть не слишком густым. Разделить на 1/3 и 2/3, в меньшую часть '
          'добавить какао и испечь два коржа.\n\n'
          'Крем: 1 л сметаны выдержать в дуршлаге, застеленном тканью, около 4 часов. '
          'Соединить отцеженную сметану со стаканом сметаны, взбитой с сахаром '
          '(или со сгущёнкой).\n\n'
          'Сборка: светлый корж нарезать кубиками, обмакнуть их в крем и выложить горкой '
          'на смазанный кремом коричневый корж.\n\n'
          'Помадка, вариант 1: 50 г сливочного масла, 4 ст. л. сахара, 2 ст. л. молока, '
          '1 ст. л. какао — довести до кипения.\n'
          'Помадка, вариант 2: 4 ст. л. сметаны, 4 ч. л. какао, 6 ст. л. сахара — варить '
          '15 минут, в конце добавить 30–50 г масла.\n'
          'Помадку остудить и полить торт.',
    ),
    en: DefaultRecipeText(
      title: '“Curly boy” cake',
      ingredients: [
        _i('Sour cream (for the dough)', '200', _g),
        _i('Sugar (for the dough)', '1', _cup),
        _i('Eggs', '2', _pcs),
        _i('Condensed milk (+ the rest into the cream if you like)', '0.5', 'банка'),
        _i('Baking soda (slaked)', '1', _tsp),
        _i('Flour', '1.5', _cup),
        _i('Cocoa (into 1/3 of the dough)'),
        _i('Sour cream (for the cream, strained)', '1', _l),
        _i('Sour cream (for the cream, whipped)', '1', _cup),
        _i('Sugar (for the cream, less if using condensed milk)', '0.5', _cup),
        _i('Glaze ingredients (see description)'),
      ],
      description: 'Dough: mix the sour cream, sugar, eggs, condensed milk, slaked baking soda '
          'and flour — the dough should not be too thick. Divide it into 1/3 and 2/3, add cocoa '
          'to the smaller part and bake two layers.\n\n'
          'Cream: let 1 l of sour cream drain in a cloth-lined colander for about 4 hours. '
          'Combine the strained sour cream with a cup of sour cream whipped with sugar '
          '(or condensed milk).\n\n'
          'Assembly: cut the light layer into cubes, dip them in the cream and pile them up '
          'on the brown layer spread with cream.\n\n'
          'Glaze, option 1: 50 g butter, 4 tbsp sugar, 2 tbsp milk, 1 tbsp cocoa — bring to '
          'a boil.\n'
          'Glaze, option 2: 4 tbsp sour cream, 4 tsp cocoa, 6 tbsp sugar — cook for 15 minutes, '
          'add 30–50 g butter at the end.\n'
          'Cool the glaze and pour it over the cake.',
    ),
  ),
  DefaultRecipe(
    id: 'default_curd_donuts',
    category: 'Выпечка',
    ru: DefaultRecipeText(
      title: 'Пончики',
      ingredients: [
        _i('Яйца', '2', _pcs),
        _i('Сахар', '1', _cup),
        _i('Творог', '200', _g),
        _i('Мука', '1', _cup),
        _i('Сода (гашёная уксусом)'),
        _i('Подсолнечное масло', _forFrying),
      ],
      description: 'Смешать ингредиенты и обжарить пончики в большом количестве '
          'подсолнечного масла в кастрюле.',
    ),
    en: DefaultRecipeText(
      title: 'Cottage cheese donuts',
      ingredients: [
        _i('Eggs', '2', _pcs),
        _i('Sugar', '1', _cup),
        _i('Cottage cheese', '200', _g),
        _i('Flour', '1', _cup),
        _i('Baking soda (slaked with vinegar)'),
        _i('Sunflower oil', _forFrying),
      ],
      description: 'Mix the ingredients and deep-fry the donuts in plenty of sunflower oil '
          'in a saucepan.',
    ),
  ),
  DefaultRecipe(
    id: 'default_marinated_peppers',
    category: 'Заготовки',
    ru: DefaultRecipeText(
      title: 'Маринованный перец на зиму',
      ingredients: [
        _i('Сладкий перец (очищенный)', '2', _kg),
        _i('Подсолнечное масло', '1', _cup),
        _i('Уксус', '1', _cup),
        _i('Сахар', '1', _cup),
        _i('Соль', '2', _tbsp),
        _i('Вода', '1', _cup),
        _i('Лавровый лист (на банку)', '1', _pcs),
        _i('Перец горошком (на банку)', '3', _pcs),
        _i('Гвоздика (на банку)', '1', _pcs),
      ],
      description: 'Перец нарезать вдоль на 4–6 частей. Вскипятить маринад из масла, уксуса, '
          'сахара, соли и воды до растворения сахара и опустить в него перец на 5–10 минут. '
          'На дно банок положить специи, уложить перец и залить кипящим маринадом. Накрыть '
          'крышками, стерилизовать 20–30 минут и закатать. Выход — около 2,5 л.\n\n'
          'Вариант: опустить перец в кипящую воду на 5 минут, разложить по банкам, залить '
          'маринадом и стерилизовать 5 минут.',
    ),
    en: DefaultRecipeText(
      title: 'Marinated bell peppers',
      ingredients: [
        _i('Bell peppers (cleaned)', '2', _kg),
        _i('Sunflower oil', '1', _cup),
        _i('Vinegar', '1', _cup),
        _i('Sugar', '1', _cup),
        _i('Salt', '2', _tbsp),
        _i('Water', '1', _cup),
        _i('Bay leaf (per jar)', '1', _pcs),
        _i('Peppercorns (per jar)', '3', _pcs),
        _i('Clove (per jar)', '1', _pcs),
      ],
      description: 'Cut the peppers lengthwise into 4–6 pieces. Bring the marinade of oil, '
          'vinegar, sugar, salt and water to a boil until the sugar dissolves and put the '
          'peppers in it for 5–10 minutes. Put the spices on the bottom of the jars, pack the '
          'peppers and cover with the boiling marinade. Cover with lids, sterilize for '
          '20–30 minutes and seal. Makes about 2.5 l.\n\n'
          'Option: put the peppers into boiling water for 5 minutes, pack into jars, cover '
          'with the marinade and sterilize for 5 minutes.',
    ),
  ),
  DefaultRecipe(
    id: 'default_mushroom_caviar_preserve',
    category: 'Заготовки',
    ru: DefaultRecipeText(
      title: 'Грибная икра на зиму',
      ingredients: [
        _i('Подсолнечное масло (бутылка)', '1', _pcs),
        _i('Лук', '1', _kg),
        _i('Помидоры', '1', _kg),
        _i('Грибы (сыроежки и лисички)', _toTaste),
        _i('Соль', _toTaste),
      ],
      description: 'Отварить грибы в солёной воде, откинуть на дуршлаг и пропустить через '
          'мясорубку. Тушить лук и помидоры не меньше 1 часа, соединить с грибами, разложить '
          'по банкам, стерилизовать 10 минут и закатать.',
    ),
    en: DefaultRecipeText(
      title: 'Mushroom caviar for winter',
      ingredients: [
        _i('Sunflower oil (bottle)', '1', _pcs),
        _i('Onions', '1', _kg),
        _i('Tomatoes', '1', _kg),
        _i('Mushrooms (russulas and chanterelles)', _toTaste),
        _i('Salt', _toTaste),
      ],
      description: 'Boil the mushrooms in salted water, drain in a colander and pass through '
          'a meat grinder. Stew the onions and tomatoes for at least 1 hour, combine with the '
          'mushrooms, pack into jars, sterilize for 10 minutes and seal.',
    ),
  ),
  DefaultRecipe(
    id: 'default_rich_khvorost',
    category: 'Выпечка',
    ru: DefaultRecipeText(
      title: 'Хворост сдобный «Клубок»',
      ingredients: [
        _i('Мука', '2', _cup),
        _i('Сахар', '5', _tbsp),
        _i('Молоко', '3', _tbsp),
        _i('Яйца', '6', _pcs),
        _i('Масло для фритюра', _forFrying),
        _i('Сахарная пудра (для посыпки)'),
      ],
      description: 'Замесить жидкое тесто — такое, чтобы лилось из чайника. Влить его тонкой '
          'струёй в кипящий фритюр в глубокой сковороде, направляя струю в разные стороны, '
          'чтобы получился «клубок». Обжарить и посыпать сахарной пудрой.',
    ),
    en: DefaultRecipeText(
      title: '“Tangle” funnel cake',
      ingredients: [
        _i('Flour', '2', _cup),
        _i('Sugar', '5', _tbsp),
        _i('Milk', '3', _tbsp),
        _i('Eggs', '6', _pcs),
        _i('Oil for deep-frying', _forFrying),
        _i('Powdered sugar (for dusting)'),
      ],
      description: 'Make a runny batter — thin enough to pour from a teapot. Pour it in a thin '
          'stream into the hot oil in a deep skillet, moving the stream in different directions '
          'to form a “tangle”. Fry and dust with powdered sugar.',
    ),
  ),
  DefaultRecipe(
    id: 'default_tomato_cheese_toasts',
    category: 'Закуски',
    ru: DefaultRecipeText(
      title: 'Тартинки с помидорами и сыром',
      ingredients: [
        _i('Пшеничный хлеб'),
        _i('Помидоры (кружочками)'),
        _i('Тёртый сыр', _toTaste),
        _i('Масло', _forFrying),
      ],
      description: 'Обжарить ломтики хлеба в масле, сверху разложить помидоры, посыпать '
          'сыром и запечь. Подавать горячими.',
    ),
    en: DefaultRecipeText(
      title: 'Tomato and cheese toasts',
      ingredients: [
        _i('Wheat bread'),
        _i('Tomatoes (in rounds)'),
        _i('Grated cheese', _toTaste),
        _i('Butter or oil', _forFrying),
      ],
      description: 'Fry the bread slices in oil, top with tomatoes, sprinkle with cheese and '
          'bake. Serve hot.',
    ),
  ),
  DefaultRecipe(
    id: 'default_beet_salad_preserve',
    category: 'Заготовки',
    ru: DefaultRecipeText(
      title: 'Салат из свёклы на зиму',
      ingredients: [
        _i('Свёкла', '1', _kg),
        _i('Лук', '1', _kg),
        _i('Морковь', '1', _kg),
        _i('Яблоки (лучше антоновка)', '1', _kg),
        _i('Сладкий перец', '1', _kg),
        _i('Помидоры', '1', _kg),
        _i('Соль', '1', _tbsp),
        _i('Сахар', '1', _tbsp),
        _i('Томатный соус', '3-4', _tbsp),
        _i('Чеснок (мелко нарезанный)'),
        _i('Вода', '2', _cup),
        _i('Растительное масло', _toTaste),
      ],
      description: 'Свёклу и морковь натереть на крупной тёрке, остальное мелко нарезать. '
          'Добавить соль, сахар, воду и масло, дать постоять, затем варить 1 час. Добавить '
          'томатный соус и варить ещё 10 минут. Затем добавить чеснок, варить 10 минут, '
          'разложить по банкам и закатать.',
    ),
    en: DefaultRecipeText(
      title: 'Beetroot salad for winter',
      ingredients: [
        _i('Beetroots', '1', _kg),
        _i('Onions', '1', _kg),
        _i('Carrots', '1', _kg),
        _i('Apples (preferably Antonovka)', '1', _kg),
        _i('Bell peppers', '1', _kg),
        _i('Tomatoes', '1', _kg),
        _i('Salt', '1', _tbsp),
        _i('Sugar', '1', _tbsp),
        _i('Tomato sauce', '3-4', _tbsp),
        _i('Garlic (finely chopped)'),
        _i('Water', '2', _cup),
        _i('Vegetable oil', _toTaste),
      ],
      description: 'Coarsely grate the beetroots and carrots, finely chop the rest. Add the '
          'salt, sugar, water and oil, let stand, then cook for 1 hour. Add the tomato sauce and '
          'cook for 10 more minutes. Then add the garlic, cook for 10 minutes, pack into jars '
          'and seal.',
    ),
  ),
  DefaultRecipe(
    id: 'default_cucumber_salad_preserve',
    category: 'Заготовки',
    ru: DefaultRecipeText(
      title: 'Салат из огурцов на зиму',
      ingredients: [
        _i('Огурцы', '3', _kg),
        _i('Лук', '600', _g),
        _i('Подсолнечное масло', '2/3', _cup),
        _i('Уксус', '2/3', _cup),
        _i('Соль (с горкой)', '10', _tsp),
        _i('Сахар', '10', _tsp),
        _i('Укроп и перец горошком', _toTaste),
        _i('Чеснок', _toTaste),
      ],
      description: 'Нарезать огурцы и лук, смешать с маслом, уксусом, солью, сахаром, '
          'специями и чесноком. Плотно утрамбовать в стерилизованные банки, стерилизовать '
          'около 20 минут и закатать. Выход — около 6 банок по 0,5 л.',
    ),
    en: DefaultRecipeText(
      title: 'Cucumber salad for winter',
      ingredients: [
        _i('Cucumbers', '3', _kg),
        _i('Onions', '600', _g),
        _i('Sunflower oil', '2/3', _cup),
        _i('Vinegar', '2/3', _cup),
        _i('Salt (heaped)', '10', _tsp),
        _i('Sugar', '10', _tsp),
        _i('Dill and peppercorns', _toTaste),
        _i('Garlic', _toTaste),
      ],
      description: 'Slice the cucumbers and onions, mix with the oil, vinegar, salt, sugar, '
          'spices and garlic. Pack tightly into sterilized jars, sterilize for about 20 minutes '
          'and seal. Makes about 6 half-liter jars.',
    ),
  ),
  DefaultRecipe(
    id: 'default_choux_buns',
    category: 'Выпечка',
    ru: DefaultRecipeText(
      title: 'Заварные булочки',
      ingredients: [
        _i('Вода (тонкий стакан)', '3/4', _cup),
        _i('Соль', '1/4', _tsp),
        _i('Сливочное масло (размягчённое)', '0,5', _cup),
        _i('Мука', '1,5', _cup),
        _i('Яйца', '4-5', _pcs),
        _i('Начинка на выбор (см. описание)'),
      ],
      description: 'Вскипятить воду с солью и маслом, помешивая, всыпать муку и проварить '
          '2–3 минуты. Немного остудить, по одному ввести яйца, перемешать, выложить '
          'на противень и испечь.\n\n'
          'Начинка на выбор: заварной крем; морковь с чесноком и майонезом; сыр с чесноком '
          'и майонезом.',
    ),
    en: DefaultRecipeText(
      title: 'Choux buns',
      ingredients: [
        _i('Water (thin glass)', '3/4', _cup),
        _i('Salt', '1/4', _tsp),
        _i('Butter (softened)', '0.5', _cup),
        _i('Flour', '1.5', _cup),
        _i('Eggs', '4-5', _pcs),
        _i('Filling of your choice (see description)'),
      ],
      description: 'Bring the water with the salt and butter to a boil, add the flour while '
          'stirring and cook for 2–3 minutes. Cool slightly, beat in the eggs one at a time, '
          'mix, spoon onto a baking sheet and bake.\n\n'
          'Filling of your choice: custard; carrots with garlic and mayonnaise; cheese with '
          'garlic and mayonnaise.',
    ),
  ),
  DefaultRecipe(
    id: 'default_yeast_bliny',
    category: 'Завтраки',
    ru: DefaultRecipeText(
      title: 'Блины дрожжевые',
      ingredients: [
        _i('Мука', '400', _g),
        _i('Молоко', '0,5', _l),
        _i('Дрожжи', '15', _g),
        _i('Яйца', '2', _pcs),
        _i('Сметана или сливки', '1/4', _cup),
        _i('Соль', _toTaste),
      ],
      description: 'Разделить муку на 2 части. Из одной части, молока и дрожжей сделать '
          'опару и поставить в тёплое место. Затем вмешать желтки, оставшуюся муку, сметану '
          'или сливки, соль и в конце — взбитые белки. Дать тесту подойти и выпекать блины, '
          'выкладывая тесто ложкой.',
    ),
    en: DefaultRecipeText(
      title: 'Yeast blini',
      ingredients: [
        _i('Flour', '400', _g),
        _i('Milk', '0.5', _l),
        _i('Yeast', '15', _g),
        _i('Eggs', '2', _pcs),
        _i('Sour cream or cream', '1/4', _cup),
        _i('Salt', _toTaste),
      ],
      description: 'Divide the flour into 2 parts. Make a starter from one part with the milk '
          'and yeast and leave it in a warm place. Then mix in the yolks, the remaining flour, '
          'the sour cream or cream, salt and finally the whipped egg whites. Let the batter rise '
          'and fry the blini, spooning the batter into the pan.',
    ),
  ),
  DefaultRecipe(
    id: 'default_herring_marinade',
    category: 'Заготовки',
    ru: DefaultRecipeText(
      title: 'Маринад для селёдки и чеснока',
      ingredients: [
        _i('Уксус 9%', '200', _g),
        _i('Вода', '200', _g),
        _i('Соль', '20', _g),
        _i('Сахар', '50', _g),
        _i('Чёрный перец горошком', '4', _pcs),
        _i('Лавровый лист', '3', _pcs),
        _i('Сушёная зелень', _toTaste),
      ],
      description: 'Прокипятить маринад со специями и остудить.\n\n'
          'Селёдка: залить рыбу остывшим маринадом. В записях есть вариант на 1 л воды — '
          '6 ст. л. без горки (вероятно, соли).\n\n'
          'Чеснок: очищенный чеснок подержать в солевом растворе при 50–60 °C, разложить '
          'по банкам, залить маринадом, закрыть крышками и выдержать 1,5–2 месяца.',
    ),
    en: DefaultRecipeText(
      title: 'Marinade for herring and garlic',
      ingredients: [
        _i('Vinegar 9%', '200', _g),
        _i('Water', '200', _g),
        _i('Salt', '20', _g),
        _i('Sugar', '50', _g),
        _i('Black peppercorns', '4', _pcs),
        _i('Bay leaves', '3', _pcs),
        _i('Dried herbs', _toTaste),
      ],
      description: 'Boil the marinade with the spices and let it cool.\n\n'
          'Herring: pour the cooled marinade over the fish. The notes also mention a version '
          'with 1 l of water and 6 level tbsp (probably of salt).\n\n'
          'Garlic: keep peeled garlic in a salt solution at 50–60 °C, pack into jars, cover with '
          'the marinade, close with lids and leave for 1.5–2 months.',
    ),
  ),
  DefaultRecipe(
    id: 'default_sponge_pie',
    category: 'Выпечка',
    ru: DefaultRecipeText(
      title: 'Бисквитный пирог с корицей',
      ingredients: [
        _i('Яйца', '8', _pcs),
        _i('Сахар', '2', _cup),
        _i('Мука', '2', _cup),
        _i('Корица', 'по желанию'),
        _i('Подсолнечное масло (для смазывания формы)'),
      ],
      description: 'Отделить желтки от белков. Желтки взбить с сахаром, отдельно взбить '
          'белки и соединить. Добавить муку (и по желанию корицу), перемешать и вылить '
          'в смазанную форму. Поставить в разогретую духовку и первые 30 минут не открывать.',
    ),
    en: DefaultRecipeText(
      title: 'Cinnamon sponge cake',
      ingredients: [
        _i('Eggs', '8', _pcs),
        _i('Sugar', '2', _cup),
        _i('Flour', '2', _cup),
        _i('Cinnamon', 'по желанию'),
        _i('Sunflower oil (for greasing the pan)'),
      ],
      description: 'Separate the yolks from the whites. Beat the yolks with the sugar, beat the '
          'whites separately and combine. Add the flour (and cinnamon if you like), mix and pour '
          'into the greased pan. Put into a preheated oven and do not open it for the first '
          '30 minutes.',
    ),
  ),
];
