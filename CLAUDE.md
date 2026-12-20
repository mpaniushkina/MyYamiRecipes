# My Yummy Recipes

Flutter app for storing recipes (Android-first; desktop platform folders also exist).
UI is localized: **Russian** when the device language is Russian, **English** otherwise.

## Conventions

- **Code comments must be in English.**
  (Older code still has some Russian comments — translate them when touching that code.)
- **No hardcoded UI strings.** Add every user-facing string to both `lib/l10n/app_en.arb` (template, with
  `@key` placeholder metadata) and `lib/l10n/app_ru.arb`, then use `context.l10n.key`
  (`import '.../l10n/l10n_helpers.dart'`). `flutter pub get` / build regenerates `app_localizations*.dart`.
  Avoid ARB keys that clash with helper methods in `l10n_helpers.dart`.
- Design lives in `lib/core/theme/app_theme.dart` (`AppTheme.light()`, Material 3, seed `Colors.deepOrange`):
  white background and AppBars, flat white cards with a hairline border (`AppTheme.cardBorder`) and radius 24,
  filled inputs without outlines (`AppTheme.softFill`, radius 16), pill chips (selected = `primary`, no checkmark),
  52-px rounded Filled/Outlined buttons, floating SnackBars, white bottom sheets with drag handle.
  **Don't restyle widgets locally** (no AppBar colors, `OutlineInputBorder`, `fillColor`, card margins) — rely on the theme.
  - Shared widgets in `lib/core/widgets/common_widgets.dart`: `CategoryAvatar` (category SVG on a pastel tile from
    `CategoryColors.tint(category)`; use it wherever a recipe is shown), `InfoPill` / `CaloriesPill`, `EmptyState`, `SectionHeader`.
  - Calorie icon: `Icons.local_fire_department`, `Colors.deepOrange`. Accents: `primary`.
  - Search fields: `hintText` + `prefixIcon: Icon(Icons.search)` + a clear (×) `suffixIcon` while non-empty.
  - Every `TextField`/`TextFormField` gets `onTapOutside: hideKeyboard` (from `common_widgets.dart`) so a tap outside hides the keyboard.
  - Zero time/calories mean "not specified": list cards hide such pills.
- Guard `BuildContext` usage after `await` with `if (!mounted) return;`.
- Run `flutter analyze <paths>` after changes; keep changed files free of issues.

## Architecture

Feature-first, loosely clean-architecture, under `lib/feature/<feature>/{data,domain,presentation}`.

### recipes (`lib/feature/recipes`)
- `domain/entities/recipe.dart` — `Recipe` (id, title, description, imageUrl, cookingTimeMinutes, category, calories, ingredients, steps) and `IngredientEntity` (`name` = product only, `amount` as written e.g. "400"/"1,5"/"1/2"/"2-3"/"по вкусу", normalized `unit` e.g. "г"/"ст. л."/"шт."; getters `quantityLabel`, `displayText` = "Name — amount unit").
- `domain/ingredient_parser.dart` — `IngredientParser.parse(line)` splits a free-form line into name/amount/unit (forms: "Name — qty", "Name: qty", "Name qty", "qty Name", "Name (qty)", "Name по вкусу"); used by the clipboard parser, the add/edit form (one `displayText` per line, parsed back on save) and legacy-data migration. Tests: `test/ingredient_parser_test.dart`.
- `data/models/recipe_model.dart` — JSON model, `toEntity()` / `fromEntity()`. `IngredientModel.toEntity()` migrates legacy ingredients (whole line in `name`, empty amount/unit) via `IngredientParser`. `fromJson` reads `cookingTimeMinutes` (local) or `prepTimeMinutes` (remote/LLM); `toJson` writes `calories`.
- `domain/repositories/recipes_repository_impl.dart` — **singleton** with in-memory cache, persisted via `lib/services/recipe_local_storage.dart` (SharedPreferences key `saved_recipes_list`).
- `data/default_recipes.dart` — preinstalled recipes (`defaultRecipes`, each with `ru` and `en` text; title + ingredients + description, time/kcal 0). On repository init `mergeDefaultRecipes()` appends defaults whose ids are not yet in SharedPreferences `seeded_default_recipe_ids`, in the device language (`resolveAppLocale`), at the end of the list; user recipes are never replaced, deleted/edited defaults are not restored. Ids are `default_<name>` and must never change; to add more, just append entries. Units and known amount phrases stay Russian in both languages (UI localizes them). Tests: `test/default_recipes_test.dart` (merge rules, unique ids, ingredient round trip through the edit form in both languages).
- `presentation/bloc/` — `RecipesBloc` (events: Load/Add/Delete/Restore/Update/Filter; `_applyCurrentFilters()` re-applies state filters after delete/restore; state holds `allRecipes`, `filteredRecipes`, search/category/maxCalories filters).
- `presentation/screen/recipes_screen.dart` — main screen, a `CustomScrollView`: pinned AppBar «Рецепты» + recipe count; two `_QuickActionCard`s (weekly menu, special menus); search; calorie filter panel (slider kept ~32 px from screen edges so the system back gesture doesn't steal drags); category chips with SVG avatars; list of `_RecipeCard`s; swiping a card left (`_SwipeToRevealDelete`) reveals a red «Удалить» button and only tapping it deletes (SnackBar «Отменить» for 5 s → `RestoreRecipeEvent` puts the recipe back at its old index; note `persist: false` is required, SnackBars with an action persist by default in this Flutter version), long-press to edit. Extended FAB «Добавить рецепт» opens `AddRecipeBottomSheet`: clipboard text that `RecipeShareText.tryParse()` recognizes as a shared recipe prefills the whole form (`recipeToEdit` + `createNewRecipe: true`); any other clipboard text goes as is into the ingredients field (`initialIngredientsText`), title/description are filled by hand. OCR scan (`_handleScanScreenshot`) is not wired to the UI.
- `presentation/screen/recipe_detail_screen.dart` — collapsing header tinted by category with the big SVG, rounded white sheet: category, title, time/kcal tiles, bordered ingredients list, description. AppBar share button (always; `share_plus` system sheet with `RecipeShareText.build()` text) and ✎ edit button when `recipesBloc` is passed (main list and both menus pass it); the edited recipe comes back from the sheet's `Navigator.pop`.
- `presentation/widget/add_recipe_bottom_sheet.dart` — title «Новый рецепт» / «Редактировать рецепт»; fields: title, category (with `CategoryAvatar`), time, calories (both optional → 0), ingredients (one per line), description.

### menu (`lib/feature/menu`) — weekly meal plan + special-occasion menu
Both menus are opened from the main screen with the shared `RecipesBloc` (`recipesBloc`; they read `state.allRecipes` and listen to its stream, so recipes edited from the detail screen refresh in day cards, dish lists and shopping lists), store **recipe ids only**
in SharedPreferences (resolved against current recipes on load; deleted recipes disappear / become empty slots)
and save immediately on every change.

Shared code:
- `domain/shopping_list.dart` — `ShoppingItem` (`key`, `amountLabel`), `shoppingKey()`, `buildShoppingList(Iterable<Recipe>)`: first converts кг/мг → г and л → мл via `toBaseUnit()` (numbers, fractions, ranges), then groups by lowercase name+unit, sums numeric amounts incl. `0,5` and `1/2`; non-numeric amounts are joined with ` + `.
- `presentation/widget/recipe_picker_sheet.dart` — `RecipePickerSheet.pickOne()` (single choice, optional «Без блюда», returns `RecipePickResult`) and `.pickMany()` (checkbox multi-select + «Готово (N)», returns the full `Set<String>` of selected ids). Both have title search and lift above the keyboard.
- `presentation/widget/shopping_list_view.dart` — `ShoppingListView`: «Куплено N из M» + progress; a field on top adds own items (`onAddItem`; stored per menu as raw lines — weekly key `custom`, `SpecialMenu.customItems` — shown first, parsed by `buildCustomShoppingItems()` with `IngredientParser`, not merged with recipe items, keyed `custom|<text>`, removable with ×, duplicates rejected with a SnackBar); unchecked items on top, checked ones move to the «Куплено (N)» section at the bottom (with «Сбросить»).
- `presentation/widget/summary_bar.dart` — `SummaryBar` (soft panel with an icon, top of menu tabs).

Weekly menu (AppBar icon `restaurant_menu`):
- `domain/weekly_menu.dart`
  - `MealType` (breakfast/lunch/dinner) with `title` and `preferredCategories`:
    breakfast → Завтраки, Выпечка; lunch → Супы, Основные блюда, Горячее; dinner → Основные блюда, Горячее, Салаты.
    Fallback when no recipes match: all except `_notForMeals` (Напитки, Десерты, Заготовки).
  - `weekDays` (Mon–Sun, Russian), `DayMenu` (map MealType → Recipe?), `List<DayMenu>.allRecipes` extension.
  - `WeeklyMenuGenerator.generate()` (shuffled queue per meal → minimal repeats), `randomFor()`.
- `data/weekly_menu_storage.dart` — key `weekly_menu`. `clear()` exists but is not wired into the UI.
- `presentation/screen/weekly_menu_screen.dart` — tabs «Меню» (day cards; per meal: random replace / `pickOne` / tap to open detail) and «Продукты». AppBar `_RegenerateButton` (🎲 «Новое меню (удерживать)») regenerates the whole week on **long press only**; a tap just shows a hint SnackBar (protection against accidental reset). AppBar 🧺 «Меню из продуктов» opens the same `IngredientPickerSheet`, then shows the recipes containing at least one picked product in `pickMany(requireSelection: true)` (nothing preselected, «Отмена» button, «Готово» disabled until something is selected); the week is regenerated from the hand-picked recipes only (after a «Заменить меню на неделю?» confirm dialog, skipped if the week is empty; generator's category fallback applies within those recipes). Both whole-week generations end with the «Меню на неделю готово!» dialog (see `menu_ready_dialog.dart`); the initial auto-generation on first open and single-meal replacements don't.

Special-occasion menus (AppBar icon `celebration`, «Праздничные меню») — **up to 3 saved menus**:
- `domain/special_menu.dart` — `SpecialMenu` model (`id`, `name`, ordered `recipeIds`, `checkedProducts`; `isEmpty`, `displayName`, `resolveRecipes()`, JSON) and `dishCountLabel()` (Russian plural).
- `data/special_menu_storage.dart` — key `special_menus` (JSON list). `SpecialMenuStorage.maxMenus = 3`; `save()` upserts and returns false when adding would exceed the limit; `delete(id)`. Migrates the old single-menu key `special_menu` on first load.
- `presentation/screen/special_menu_list_screen.dart` — entry screen: «Сохранено N из 3», menu cards (name, dish count, kcal, dish titles; tap → editor; 🗑 → confirm + delete). FAB «Новое меню»; when the limit is reached it is muted, a hint card is shown and a tap explains that one menu must be deleted first.
- `presentation/screen/special_menu_screen.dart` — editor of one menu, tabs «Блюда» and «Продукты». Editable name; dishes from **any** category are added via `pickMany` over all recipes (sorted by title) from an extended FAB «Добавить блюда» (dishes tab only). Dishes are grouped by category in `AppStrings.recipeCategories` order, with remove button and tap → detail. A second FAB «По продуктам» opens `presentation/widget/ingredient_picker_sheet.dart` (search over bare product names from `ingredientKeyword()` — amount, parentheses, numbers and symbols stripped, e.g. "Творог 5%" → "Творог" — up to `maxMenuIngredients = 10` chips, free text allowed); on «Готово» the recipes containing at least one picked product (case/ё-insensitive substring, `domain/ingredient_search.dart`, tests `test/ingredient_search_test.dart`) and not yet in the menu are shown in `pickMany(requireSelection: true)`; only the hand-picked ones are appended to the menu. A new menu (`isNew`) is not persisted until it gets a name or a dish, so leaving it empty doesn't take a slot. AppBar 🗑 deletes after `confirmDeleteSpecialMenu()` and pops with `true`. AppBar ✓ «Готово» (enabled when the menu has dishes) shows «Меню «…» готово!» and pops back to the list.

Known quirk (both menus): checked keys of products no longer in the list stay stored.


### l10n (`lib/l10n`)
- `app_en.arb` (template) / `app_ru.arb` → generated `app_localizations*.dart` (config in `l10n.yaml`, `generate: true` in pubspec).
- `l10n_helpers.dart`: `context.l10n`, `resolveAppLocale()` (primary device locale `ru` → ru, else en; secondary languages ignored; wired in `main.dart`
  via `localeListResolutionCallback`), and `AppLocalizationsX` for **stored data**, which stays in Russian so saved
  recipes/menus don't depend on locale: `categoryLabel(stored)`, `unitLabel(stored)`, `amountLabel(stored)`
  ("по вкусу"…), `quantity(amount, unit)`, `mealTitle(MealType)`, `weekDay(index)`. These map Russian values to
  ASCII ids used by ARB `select` messages (`categoryName`, `unitName`, `amountPhrase`). Plurals: `dishCount`.
- Domain classes hold no display strings (`MealType` has only `preferredCategories`; `daysInWeek = 7`;
  `ShoppingItem.amountText` + `unit` are combined in UI with `quantity`). Internal value `'Все'` for "all
  categories" is still used by the bloc; only its chip label is localized.
- The edit form shows ingredients with localized units; `IngredientParser` accepts English units/phrases too
  and always stores the Russian ones. Tests: `test/l10n_test.dart`.

### Other
- `lib/core/constants/app_strings.dart` — recipe categories (adding one also needs: `CategoryColors._tints` in app_theme.dart, `_categoryIds` in l10n_helpers.dart, `categoryName` select in both ARBs, an SVG), category → SVG map (`assets/icons/categories/`), common strings. «Закуски» → snacks.svg, «Заготовки» (preserves: jars, pickles, jam; EN "Preserves") → preserves.svg, «Другое» → other.svg (plate with cutlery); «Горячее» reuses main_course.svg.
- `lib/services/` — `ocr_service.dart` (Google ML Kit), `local_recipe_parser_service.dart` (no longer used by the add flow; clipboard text → Recipe: first line = title, sections by headers «Ингредиенты»/«Приготовление» or heuristics; unrecognized lines go to description; if no ingredients recognized, the whole text goes to the ingredients field; covered by `test/local_recipe_parser_service_test.dart`), Groq/DeepSeek LLM parsers (currently commented out in the scan flow).
- `lib/services/recipe_share_text.dart` — `RecipeShareText`: «Поделиться рецептом» plain-text format (localized labels, emoji line markers 🍲🏷⏱🔥🛒📝📲 so parsing is language-independent; category label mapped back via both locales; ingredients via `IngredientParser`). `build(recipe, l10n)` / `tryParse(text)`. Receiving is copy → «Добавить рецепт». Tests: `test/recipe_share_text_test.dart`. Planned: link-based sharing with App Links / Universal Links once the Apple Developer account and a root domain exist.
- `lib/services/ad_service.dart` — `AdService` (Yandex Mobile Ads `yandex_mobileads`, interstitial). `init()` is called fire-and-forget from `main()`; preloads one ad. `onMenuCompleted()` is called after the menu-ready dialog closes (`lib/feature/menu/presentation/widget/menu_ready_dialog.dart`): skips the first completion ever (SharedPreferences `ad_menu_completions`), at most once per 3 min, only if an ad is preloaded, Android/iOS only. Release builds use the real units (Android `R-M-20537869-1`, iOS `R-M-20537892-1`), debug builds use the demo `demo-interstitial-yandex`. iOS `Info.plist` has Yandex `SKAdNetworkItems` (no ATT prompt); Android manifest declares `INTERNET` for release.
- `lib/services/analytics_service.dart` — `AnalyticsService` (Yandex AppMetrica, `appmetrica_plugin`). `init()` is called fire-and-forget from `main()`. Active only in release builds on Android/iOS and only when `_apiKey` is set (a public app identifier from appmetrica.yandex.ru, not a secret); debug builds just `debugPrint` events. `locationTracking` and `advIdentifiersTracking` are off. All event names live in the service as typed methods (`recipeAdded`, `weeklyMenuGenerated`, `specialMenuFinished`, `interstitialShown`, …) — **never send recipe titles, ingredients, menu names or other user text**, only categories, counts and modes. Adding new collected data requires updating `docs/privacy-policy.html` (section 5 «Аналитика»), Google Play Data safety and App Store privacy labels.
- `docs/privacy-policy.html` — public privacy policy (RU + EN) for Google Play / App Store, served by GitHub Pages from `/docs`; contact myamirecipes@gmail.com. Update it when the app starts collecting or sending new data (e.g. a new SDK).
- `lib/main.dart` — `MaterialApp` with the deepOrange theme; `RecipesScreen` also creates its own `RecipesBloc`.
- App icon (recipe book with a plate of salad, `IconDesign.bookPlate`): drawn in code in `tool/app_icon/app_icon_painter.dart`; regenerate PNGs + platform icons per `tool/app_icon/README.md` (store assets in `assets/app_icon/store/`; after `flutter_launcher_icons` restore `ASSETCATALOG_COMPILER_GENERATE_SWIFT_ASSET_SYMBOL_EXTENSIONS = YES` in the iOS pbxproj).

## Commands

```sh
flutter pub get
flutter analyze lib/feature/menu
flutter run
flutter test test/ingredient_parser_test.dart test/local_recipe_parser_service_test.dart test/shopping_list_test.dart test/l10n_test.dart test/ingredient_search_test.dart test/recipe_share_text_test.dart test/default_recipes_test.dart  # widget_test.dart is the stale counter template and fails
```

## Android

- Release builds use R8: `android/app/proguard-rules.pro` has `-dontwarn` rules for the optional ML Kit recognizers
  (Chinese/Devanagari/Japanese/Korean) referenced by `google_mlkit_text_recognition`; without them
  `flutter build apk --release` fails with "Missing classes detected while running R8".
- Release signing: `android/app/build.gradle.kts` reads the upload key from `android/key.properties` (gitignored; `storeFile` is relative to `android/app`); without that file release falls back to the debug key. Build for Play with `flutter build appbundle --release` (bump `version:` build number in pubspec for every upload).

## iOS

- Minimum iOS **15.5** (required by Google ML Kit): set in `ios/Podfile` (`platform :ios, '15.5'`, `$iOSVersion`) and `IPHONEOS_DEPLOYMENT_TARGET` in `ios/Runner.xcodeproj/project.pbxproj`. Keep them in sync.
- `ios/Podfile` post_install excludes `armv7` (ML Kit is 64-bit only) and raises pods' deployment target.
- `ios/Runner/Info.plist` declares only `NSPhotoLibraryUsageDescription` (gallery picker; camera is not used — add `NSCameraUsageDescription` if `ImageSource.camera` is ever used) and `ITSAppUsesNonExemptEncryption = false`.
- Development happens on Windows, so iOS builds can't be verified locally — build on a Mac: `flutter pub get && cd ios && pod install && cd .. && flutter build ios`.

## Secrets

- **Never hardcode API keys.** Groq/DeepSeek keys are read via `String.fromEnvironment` and passed with
  `flutter run --dart-define-from-file=config/api_keys.json`. `config/api_keys.json` is gitignored;
  `config/api_keys.example.json` shows the format.
