import '../../recipes/domain/entities/recipe.dart';
import '../../recipes/domain/ingredient_parser.dart';

class ShoppingItem {
  final String name;
  final String unit;
  final double? amount;
  final List<String> rawAmounts;

  /// The line as the user typed it, for items added by hand rather than
  /// collected from recipes. Such items are not merged and can be removed.
  final String? customText;

  const ShoppingItem({
    required this.name,
    required this.unit,
    required this.amount,
    required this.rawAmounts,
    this.customText,
  });

  bool get isCustom => customText != null;

  /// Stable key used to persist the "bought" checkmark.
  String get key => customText != null ? customShoppingKey(customText!) : shoppingKey(name, unit);

  /// Amount without unit: summed number ("1500", "0,5") or the distinct raw
  /// amounts joined with " + " ("по вкусу + 1"). Empty if unknown.
  String get amountText {
    if (amount != null) {
      final a = amount!;
      return a == a.roundToDouble()
          ? a.toInt().toString()
          : a.toStringAsFixed(1).replaceAll('.', ',');
    }
    return rawAmounts.where((e) => e.trim().isNotEmpty).toSet().join(' + ');
  }

  /// Amount with the stored (Russian) unit. UI should prefer
  /// `AppLocalizations.quantity(amountText, unit)` for a localized label.
  String get amountLabel => [amountText, unit].where((e) => e.isNotEmpty).join(' ');
}

String shoppingKey(String name, String unit) =>
    '${name.trim().toLowerCase()}|${unit.trim().toLowerCase()}';

/// Key of a hand-added item; the prefix keeps it apart from recipe items.
String customShoppingKey(String text) => 'custom|${text.trim().toLowerCase()}';

/// Hand-added shopping lines ("Хлеб", "Молоко 1 л") → items, newest first.
/// Each line is split into name/amount/unit by [IngredientParser].
List<ShoppingItem> buildCustomShoppingItems(Iterable<String> lines) {
  return lines
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList()
      .reversed
      .map(_customItem)
      .toList();
}

ShoppingItem _customItem(String line) {
  final parsed = IngredientParser.parse(line);
  return ShoppingItem(
    name: parsed.name.isEmpty ? line : parsed.name,
    unit: parsed.unit,
    amount: null,
    rawAmounts: [parsed.amount],
    customText: line,
  );
}

/// Merges ingredients of all [recipes] into one alphabetical shopping list.
/// Weights are converted to grams and volumes to millilitres first, so
/// "Мука 1 кг" + "Мука 500 г" become one item "Мука 1500 г".
/// Items with the same name and unit are grouped; numeric amounts are summed.
List<ShoppingItem> buildShoppingList(Iterable<Recipe> recipes) {
  final grouped = <String, _Accumulator>{};

  for (final recipe in recipes) {
    for (final ing in recipe.ingredients) {
      final name = ing.name.trim();
      if (name.isEmpty) continue;
      final (amount, unit) = toBaseUnit(ing.amount.trim(), ing.unit.trim());
      grouped
          .putIfAbsent(shoppingKey(name, unit), () => _Accumulator(name, unit))
          .add(amount);
    }
  }

  return grouped.values.map((a) => a.toItem()).toList()
    ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
}

/// Unit → (base unit, multiplier).
const Map<String, (String, double)> _baseUnits = {
  'кг': ('г', 1000),
  'мг': ('г', 0.001),
  'л': ('мл', 1000),
};

final RegExp _range = RegExp(r'^(\d+(?:[.,]\d+)?)\s*-\s*(\d+(?:[.,]\d+)?)$');

/// Converts kg/mg → g and l → ml. Numbers, fractions ("1/2") and ranges
/// ("1-2") are converted; other amounts ("по вкусу") are kept as is.
(String, String) toBaseUnit(String amount, String unit) {
  final base = _baseUnits[unit.toLowerCase()];
  if (base == null) return (amount, unit);
  final (baseUnit, factor) = base;

  final value = _Accumulator._parseAmount(amount);
  if (value != null) return (_formatNumber(value * factor), baseUnit);

  final range = _range.firstMatch(amount);
  if (range != null) {
    final from = double.parse(range.group(1)!.replaceAll(',', '.')) * factor;
    final to = double.parse(range.group(2)!.replaceAll(',', '.')) * factor;
    return ('${_formatNumber(from)}-${_formatNumber(to)}', baseUnit);
  }
  return (amount, baseUnit);
}

/// "1500", "2.5"; rounds away float noise like 300.00000000000006.
String _formatNumber(double value) {
  final rounded = double.parse(value.toStringAsFixed(3));
  return rounded == rounded.roundToDouble()
      ? rounded.toInt().toString()
      : rounded.toString();
}

class _Accumulator {
  final String name;
  final String unit;
  final List<String> raw = [];
  double sum = 0;
  bool allNumeric = true;

  _Accumulator(this.name, this.unit);

  void add(String amount) {
    raw.add(amount);
    final value = _parseAmount(amount);
    if (value == null) {
      allNumeric = false;
    } else {
      sum += value;
    }
  }

  ShoppingItem toItem() => ShoppingItem(
        name: name,
        unit: unit,
        amount: allNumeric && raw.isNotEmpty ? sum : null,
        rawAmounts: raw,
      );

  /// Parses "200", "0,5", "1.5" and simple fractions like "1/2".
  static double? _parseAmount(String input) {
    final s = input.trim().replaceAll(',', '.');
    if (s.isEmpty) return null;
    final fraction = RegExp(r'^(\d+)\s*/\s*(\d+)$').firstMatch(s);
    if (fraction != null) {
      final d = double.parse(fraction.group(2)!);
      return d == 0 ? null : double.parse(fraction.group(1)!) / d;
    }
    return double.tryParse(s);
  }
}
