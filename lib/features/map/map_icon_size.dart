import 'package:flutter/foundation.dart';

/// How large place pins, report badges and the "you are here" dot are drawn on the map.
enum MapIconSize {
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
      .firstWhere((s) => s.name == raw, orElse: () => MapIconSize.medium);

  /// The current choice; the map listens so changes in Settings apply immediately.
  static final ValueNotifier<MapIconSize> current =
      ValueNotifier<MapIconSize>(MapIconSize.medium);
}
