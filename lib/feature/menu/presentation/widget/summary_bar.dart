import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

/// One-line bold summary on a soft panel with a deepOrange icon,
/// used at the top of menu tabs.
class SummaryBar extends StatelessWidget {
  final IconData icon;
  final String text;
  final Widget? trailing;

  const SummaryBar({super.key, required this.icon, required this.text, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: AppTheme.softFill,
        borderRadius: BorderRadius.circular(AppTheme.radiusM),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
            child: Icon(icon, size: 18, color: Colors.deepOrange),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          ?trailing,
        ],
      ),
    );
  }
}
