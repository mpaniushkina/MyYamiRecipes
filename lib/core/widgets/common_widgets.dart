import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';

import '../constants/app_strings.dart';
import '../theme/app_theme.dart';

/// Category SVG on a rounded pastel tile tinted by category.
class CategoryAvatar extends StatelessWidget {
  final String? category;
  final double size;

  const CategoryAvatar({super.key, required this.category, this.size = 56});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.16),
      decoration: BoxDecoration(
        color: CategoryColors.tint(category),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: SvgPicture.asset(AppStrings.getSvgAssetForCategory(category)),
    );
  }
}

/// Small rounded label with an icon, e.g. "30 мин" or "450 ккал".
class InfoPill extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color? iconColor;

  const InfoPill({super.key, required this.icon, required this.text, this.iconColor});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppTheme.softFill,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: iconColor ?? colorScheme.onSurfaceVariant),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// Calorie pill with the app's standard fire icon.
class CaloriesPill extends StatelessWidget {
  final String text;

  const CaloriesPill({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    return InfoPill(icon: Icons.local_fire_department, iconColor: Colors.deepOrange, text: text);
  }
}

/// Centered illustration-like icon in a soft circle with a message below.
class EmptyState extends StatelessWidget {
  final IconData icon;
  final String text;
  final EdgeInsetsGeometry padding;

  const EmptyState({
    super.key,
    required this.icon,
    required this.text,
    this.padding = const EdgeInsets.all(32),
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 96,
            height: 96,
            decoration: BoxDecoration(
              color: colorScheme.primaryContainer.withValues(alpha: 0.6),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 44, color: colorScheme.primary),
          ),
          const SizedBox(height: 20),
          Text(
            text,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  height: 1.4,
                ),
          ),
        ],
      ),
    );
  }
}

/// Bold section title with an optional trailing widget.
class SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;
  final EdgeInsetsGeometry padding;

  const SectionHeader({
    super.key,
    required this.title,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(20, 16, 16, 8),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: Theme.of(context).textTheme.titleMedium),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// `onTapOutside` handler for text fields: hides the keyboard when the user
/// taps anywhere outside the field (Flutter doesn't do this on touch devices).
void hideKeyboard(PointerDownEvent _) => FocusManager.instance.primaryFocus?.unfocus();
