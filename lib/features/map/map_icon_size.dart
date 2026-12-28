import 'package:flutter/foundation.dart';

/// How large place pins, report badges and the "you are here" dot are drawn on the map.
enum MapIconSize {
  /// Follows the zoom: small when zoomed out, full size when zoomed in.
  auto('Auto', 34, 18, 20, 34, 19),
  small('Small', 28, 15, 16, 28, 16),
  medium('Medium', 34, 18, 20, 34, 19),
  big('Big', 46, 22, 26, 40, 22);

  const MapIconSize(this.label, this.pin, this.pinIcon, this.you, this.report,
      this.reportIcon);
  final String label;
  final double pin;
  final double pinIcon;
  final double you;
  final double report;
  final double reportIcon;

  static const storageKey = 'map_icon_size';

  static MapIconSize parse(String? raw) => MapIconSize.values
      .firstWhere((s) => s.name == raw, orElse: () => MapIconSize.auto);

  /// Multiplier applied at [zoom] for [auto]: 0.55 at zoom 10 or less up to 1.15 at 17+.
  double factor(double zoom) => this == auto
      ? (0.55 + (zoom.clamp(10, 17) - 10) / 7 * 0.6)
      : 1.0;

  /// The current choice; the map listens so changes in Settings apply immediately.
  static final ValueNotifier<MapIconSize> current =
      ValueNotifier<MapIconSize>(MapIconSize.auto);
}
