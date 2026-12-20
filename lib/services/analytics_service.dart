import 'dart:async';
import 'dart:io' show Platform;

import 'package:appmetrica_plugin/appmetrica_plugin.dart';
import 'package:flutter/foundation.dart';

/// Product analytics via Yandex AppMetrica.
///
/// - Sends data only from release builds on Android/iOS; in debug builds
///   events are only printed, so development doesn't pollute the statistics.
/// - Collects no location and no advertising identifiers.
/// - Every event name lives here: call the typed methods, never [_report]
///   with ad-hoc names from screens.
/// - All calls are fire-and-forget and never throw.
class AnalyticsService {
  AnalyticsService._();

  static final AnalyticsService instance = AnalyticsService._();

  /// AppMetrica API key (appmetrica.yandex.ru → app settings). It is a public
  /// app identifier shipped inside the app, not a secret. Empty = disabled.
  static const _apiKey = '6b06a744-68ab-4d93-8bf4-0711cb4af186';

  bool _active = false;

  bool get _isSupported => !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  /// Activates AppMetrica. Safe to call without awaiting.
  Future<void> init() async {
    if (!_isSupported || !kReleaseMode || _apiKey.isEmpty) return;
    try {
      await AppMetrica.activate(const AppMetricaConfig(
        _apiKey,
        locationTracking: false,
        advIdentifiersTracking: false,
      ));
      _active = true;
    } catch (e) {
      debugPrint('Analytics: activation failed: $e');
    }
  }

  void _report(String name, [Map<String, Object>? params]) {
    if (!_active) {
      if (kDebugMode) debugPrint('Analytics: $name ${params ?? ''}');
      return;
    }
    unawaited(
      AppMetrica.reportEventWithMap(name, params).catchError(
        (Object e) => debugPrint('Analytics: failed to report $name: $e'),
      ),
    );
  }

  // ---------------- Recipes ----------------

  /// [source]: `manual`, `clipboard` (raw text) or `shared` (a recipe shared from the app).
  void recipeAdded({required String source, required String category}) =>
      _report('recipe_added', {
        'source': source,
        'category': category,
      });

  /// The share sheet was opened for a recipe. Never pass the recipe text.
  void recipeShared({required String category}) =>
      _report('recipe_shared', {'category': category});

  void recipeEdited() => _report('recipe_edited');

  void recipeDeleted() => _report('recipe_deleted');

  void recipeDeleteUndone() => _report('recipe_delete_undone');

  void recipeOpened({required String source}) =>
      _report('recipe_opened', {'source': source});

  void categoryFilterSelected(String category) =>
      _report('category_filter', {'category': category});

  // ---------------- Weekly menu ----------------

  void weeklyMenuOpened() => _report('weekly_menu_opened');

  /// [mode]: `first_open`, `random` or `products`.
  void weeklyMenuGenerated({required String mode, required int dishes}) =>
      _report('weekly_menu_generated', {'mode': mode, 'dishes': dishes});

  /// [mode]: `random` or `manual`.
  void weeklyMealReplaced({required String mode}) =>
      _report('weekly_meal_replaced', {'mode': mode});

  // ---------------- Special menus ----------------

  void specialMenusOpened() => _report('special_menus_opened');

  /// [mode]: `manual` or `products`.
  void specialMenuDishesAdded({required String mode, required int count}) =>
      _report('special_menu_dishes_added', {'mode': mode, 'count': count});

  void specialMenuFinished({required int dishes}) =>
      _report('special_menu_finished', {'dishes': dishes});

  void specialMenuDeleted() => _report('special_menu_deleted');

  // ---------------- Shared ----------------

  /// Products were picked in the ingredient picker; [matched] recipes found.
  void productsPicked({required int products, required int matched}) =>
      _report('products_picked', {'products': products, 'matched': matched});

  /// A shopping item was added by hand. [menu]: `weekly` / `special`.
  /// Never pass the item text.
  void shoppingItemAdded({required String menu}) =>
      _report('shopping_item_added', {'menu': menu});

  void interstitialShown() => _report('interstitial_shown');
}
