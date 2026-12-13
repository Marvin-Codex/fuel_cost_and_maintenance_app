// lib/widgets/pull_to_refresh.dart
import 'package:flutter/material.dart';
import '../core/app_theme.dart';

/// A consistent pull-to-refresh wrapper with customizable colors and indicators.
class PullToRefresh extends StatelessWidget {
  const PullToRefresh({
    super.key,
    required this.child,
    required this.onRefresh,
    this.color,
    this.backgroundColor,
    this.displacement = 40,
    this.triggerPullDistance = 80,
  });

  final Widget child;
  final Future<void> Function() onRefresh;
  final Color? color;
  final Color? backgroundColor;
  final double displacement;
  final double triggerPullDistance;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return RefreshIndicator(
      onRefresh: onRefresh,
      color: color ?? scheme.primary,
      backgroundColor: backgroundColor ?? scheme.surface,
      displacement: displacement,
      edgeOffset: 0,
      strokeWidth: 3,
      triggerMode: RefreshIndicatorTriggerMode.anywhere,
      child: child,
    );
  }
}

/// A scrollable list with pull-to-refresh and empty state support.
class RefreshableListView extends StatelessWidget {
  const RefreshableListView({
    super.key,
    required this.onRefresh,
    required this.items,
    required this.itemBuilder,
    this.emptyState,
    this.padding = const EdgeInsets.all(16),
    this.shrinkWrap = false,
    this.physics,
    this.controller,
    this.separatorBuilder,
  });

  final Future<void> Function() onRefresh;
  final List<dynamic> items;
  final Widget Function(BuildContext, int) itemBuilder;
  final Widget? emptyState;
  final EdgeInsetsGeometry padding;
  final bool shrinkWrap;
  final ScrollPhysics? physics;
  final ScrollController? controller;
  final Widget Function(BuildContext, int)? separatorBuilder;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return PullToRefresh(
        onRefresh: onRefresh,
        child: emptyState ?? const SizedBox.shrink(),
      );
    }

    return PullToRefresh(
      onRefresh: onRefresh,
      child: ListView.separated(
        controller: controller,
        shrinkWrap: shrinkWrap,
        physics: physics ?? const AlwaysScrollableScrollPhysics(),
        padding: padding,
        itemCount: items.length,
        separatorBuilder: separatorBuilder ??
            (context, index) => const SizedBox(height: 12),
        itemBuilder: itemBuilder,
      ),
    );
  }
}

/// Extension for common list loading patterns
extension ListViewExt on ListView {
  static Widget skeleton({
    int itemCount = 3,
    double itemHeight = 80,
    EdgeInsetsGeometry padding = const EdgeInsets.all(16),
  }) {
    return ListView.builder(
      padding: padding,
      itemCount: itemCount,
      itemBuilder: (context, index) {
        final theme = Theme.of(context);
        return Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Shimmer(
            baseColor: theme.colorScheme.surfaceContainerHighest,
            highlightColor:
                theme.colorScheme.surfaceContainerHighest.withOpacity(0.5),
            child: Container(
              height: itemHeight,
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
        );
      },
    );
  }
}