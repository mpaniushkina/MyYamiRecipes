import 'package:flutter/material.dart';

import '../../../../l10n/l10n_helpers.dart';
import '../../../../services/ad_service.dart';

/// "Menu is ready" confirmation shown when the user finishes a menu.
/// After the dialog is closed an interstitial ad may be shown (see [AdService]).
Future<void> showMenuReadyDialog(
  BuildContext context, {
  required String title,
  required String content,
}) async {
  await showDialog<void>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      icon: Icon(Icons.check_circle_outline, color: Theme.of(dialogContext).colorScheme.primary),
      title: Text(title),
      content: Text(content),
      actions: [
        FilledButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: Text(context.l10n.menuReadyOk),
        ),
      ],
    ),
  );
  await AdService.instance.onMenuCompleted();
}
