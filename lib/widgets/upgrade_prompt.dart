import 'package:flutter/material.dart';

/// Lets any screen open Billing without knowing about navigation or sign-in. `main.dart`
/// sets [openBilling] once; before that (or if unset) the prompt just closes.
class UpgradeHub {
  UpgradeHub._();
  static VoidCallback? openBilling;
}

/// A modal prompt for a package rule: a feature the plan lacks, a limit reached, or a
/// read-only vehicle. "See packages" leads to Billing.
Future<void> showUpgradePrompt(
  BuildContext context, {
  String title = 'Upgrade to use this',
  required String message,
}) {
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Not now'),
        ),
        FilledButton(
          onPressed: () {
            Navigator.of(ctx).pop();
            UpgradeHub.openBilling?.call();
          },
          child: const Text('See packages'),
        ),
      ],
    ),
  );
}

/// Inline notice shown where a locked feature would be.
class UpgradeBanner extends StatelessWidget {
  const UpgradeBanner({super.key, required this.title, this.message});

  final String title;
  final String? message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      color: theme.colorScheme.secondaryContainer.withValues(alpha: 0.45),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(children: [
          Icon(Icons.workspace_premium_outlined,
              color: theme.colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleSmall),
                if (message != null)
                  Text(message!, style: theme.textTheme.bodySmall),
              ],
            ),
          ),
          TextButton(
            onPressed: () => UpgradeHub.openBilling?.call(),
            child: const Text('See packages'),
          ),
        ]),
      ),
    );
  }
}
