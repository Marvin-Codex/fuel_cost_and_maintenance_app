import 'package:flutter/material.dart';

/// Lets any screen open Billing without knowing about navigation or sign-in. `main.dart`
/// sets [openBilling] once; before that (or if unset) the prompt just closes.
class UpgradeHub {
  UpgradeHub._();
  static VoidCallback? openBilling;

  /// Whether an account is signed in. Without one, upgrading starts with signing in.
  static bool Function() isSignedIn = () => true;
}

/// A modal prompt for a package rule: a feature the plan lacks, a limit reached, or a
/// read-only vehicle. "See packages" leads to Billing.
Future<void> showUpgradePrompt(
  BuildContext context, {
  String title = 'Upgrade to use this',
  required String message,
}) {
  final signedIn = UpgradeHub.isSignedIn();
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(signedIn
          ? message
          : '$message\n\nSign in or create a free account to upgrade.'),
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
          child: Text(signedIn ? 'See packages' : 'Sign in to upgrade'),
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
      color: theme.colorScheme.secondaryContainer.withOpacity(0.45),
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
            child: Text(UpgradeHub.isSignedIn() ? 'See packages' : 'Sign in to upgrade'),
          ),
        ]),
      ),
    );
  }
}
