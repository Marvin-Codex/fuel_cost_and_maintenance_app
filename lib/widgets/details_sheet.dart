import 'package:flutter/material.dart';

class DetailsAction {
  const DetailsAction(this.label, this.onPressed, {this.danger = false});
  final String label;
  final VoidCallback onPressed;
  final bool danger;
}

/// Read-only details sheet: label/value rows (empty values are skipped) with optional actions.
Future<void> showDetailsSheet(
  BuildContext context, {
  required String title,
  String? subtitle,
  required List<(String, String?)> rows,
  List<DetailsAction> actions = const [],
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) {
      final theme = Theme.of(sheetContext);
      final shown =
          rows.where((r) => r.$2 != null && r.$2!.trim().isNotEmpty).toList();
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(sheetContext).size.height * 0.85),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title, style: theme.textTheme.titleLarge),
                if (subtitle != null && subtitle.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(subtitle, style: theme.textTheme.bodySmall),
                  ),
                const SizedBox(height: 12),
                for (final row in shown) ...[
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 120,
                          child: Text(row.$1,
                              style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant)),
                        ),
                        Expanded(
                            child:
                                Text(row.$2!, style: theme.textTheme.bodyMedium)),
                      ],
                    ),
                  ),
                ],
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final action in actions)
                        OutlinedButton(
                          style: action.danger
                              ? OutlinedButton.styleFrom(
                                  foregroundColor: theme.colorScheme.error)
                              : null,
                          onPressed: () {
                            Navigator.pop(sheetContext);
                            action.onPressed();
                          },
                          child: Text(action.label),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );
}
