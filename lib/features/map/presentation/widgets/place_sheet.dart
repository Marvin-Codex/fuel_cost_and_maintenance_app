import 'package:flutter/material.dart';
import '../../domain/place.dart';
import '../../domain/review.dart';
import '../../domain/specialization.dart';

/// Bottom sheet for place details
class PlaceSheet extends StatelessWidget {
  const PlaceSheet({
    super.key,
    required this.place,
    required this.onClose,
    required this.onCreateReview,
    required this.onUpdateReview,
    required this.onProposeEdit,
    required this.onReportPrice,
    required this.onFlag,
  });

  final MapPlace place;
  final VoidCallback onClose;
  final Future<void> Function(MapReview) onCreateReview;
  final Future<void> Function(MapReview) onUpdateReview;
  final Future<void> Function(Map<String, dynamic>, String) onProposeEdit;
  final Future<void> Function(MapFuelPriceReport) onReportPrice;
  final Future<void> Function(FlagTargetType, String, FlagReason, String?)
      onFlag;

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.5,
      minChildSize: 0.3,
      maxChildSize: 0.9,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 10,
                offset: const Offset(0, -2),
              ),
            ],
          ),
          child: Column(
            children: [
              // Drag handle
              Container(
                margin: const EdgeInsets.only(top: 8),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.outline,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              // Header
              Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: _parseColor(place.category.color),
                      child: Icon(
                        _getCategoryIcon(place.category.icon),
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            place.name,
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                          Text(
                            place.category.name,
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: onClose,
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              // Content
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.all(16),
                  children: [
                    // Description
                    if (place.description.isNotEmpty) ...[
                      Text(
                        place.description,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 16),
                    ],
                    // Address
                    if (place.addressText != null) ...[
                      _InfoRow(
                        icon: Icons.location_on,
                        label: 'Address',
                        value: place.addressText!,
                      ),
                      const SizedBox(height: 8),
                    ],
                    // Contact info
                    if (place.phone != null) ...[
                      _InfoRow(
                        icon: Icons.phone,
                        label: 'Phone',
                        value: place.phone!,
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (place.whatsapp != null) ...[
                      _InfoRow(
                        icon: Icons.chat,
                        label: 'WhatsApp',
                        value: place.whatsapp!,
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (place.email != null) ...[
                      _InfoRow(
                        icon: Icons.email,
                        label: 'Email',
                        value: place.email!,
                      ),
                      const SizedBox(height: 8),
                    ],
                    // Hours
                    if (place.hours.isNotEmpty) ...[
                      const Text('Hours',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      ...place.hours.entries.map((entry) => Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              children: [
                                SizedBox(
                                  width: 100,
                                  child: Text(
                                    _formatDay(entry.key),
                                    style: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                                  ),
                                ),
                                Text(entry.value.toString()),
                              ],
                            ),
                          )),
                      const SizedBox(height: 16),
                    ],
                    // Specializations
                    if (place.specializations.isNotEmpty) ...[
                      const Text('Specializations',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: place.specializations
                            .map((spec) => Chip(
                                  label: Text(spec.name),
                                  backgroundColor:
                                      _parseColor(place.category.color)
                                          .withOpacity(0.1),
                                ))
                            .toList(),
                      ),
                      const SizedBox(height: 16),
                    ],
                    // Rating
                    if (place.ratingCount > 0) ...[
                      Row(
                        children: [
                          const Icon(Icons.star, color: Colors.amber, size: 20),
                          const SizedBox(width: 4),
                          Text(
                            '${place.ratingAvg.toStringAsFixed(1)} (${place.ratingCount} reviews)',
                            style: Theme.of(context).textTheme.bodyLarge,
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                    // Actions
                    const Text('Actions',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    // Review button
                    ListTile(
                      leading: const Icon(Icons.rate_review),
                      title: const Text('Write a Review'),
                      onTap: () => _showReviewSheet(context),
                      contentPadding: EdgeInsets.zero,
                    ),
                    // Report fuel price
                    ListTile(
                      leading: const Icon(Icons.local_gas_station),
                      title: const Text('Report Fuel Price'),
                      onTap: () => _showFuelPriceSheet(context),
                      contentPadding: EdgeInsets.zero,
                    ),
                    // Propose edit
                    ListTile(
                      leading: const Icon(Icons.edit),
                      title: const Text('Suggest Edit'),
                      onTap: () => _showProposeEditSheet(context),
                      contentPadding: EdgeInsets.zero,
                    ),
                    // Flag
                    ListTile(
                      leading: const Icon(Icons.flag),
                      title: const Text('Report Issue'),
                      onTap: () => _showFlagSheet(context),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showReviewSheet(BuildContext context) {
    // TODO: Implement review sheet
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Review sheet coming soon')),
    );
  }

  void _showFuelPriceSheet(BuildContext context) {
    // TODO: Implement fuel price sheet
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Fuel price sheet coming soon')),
    );
  }

  void _showProposeEditSheet(BuildContext context) {
    // TODO: Implement propose edit sheet
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Propose edit sheet coming soon')),
    );
  }

  void _showFlagSheet(BuildContext context) {
    // TODO: Implement flag sheet
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Flag sheet coming soon')),
    );
  }

  String _formatDay(String key) {
    const days = {
      'monday': 'Monday',
      'tuesday': 'Tuesday',
      'wednesday': 'Wednesday',
      'thursday': 'Thursday',
      'friday': 'Friday',
      'saturday': 'Saturday',
      'sunday': 'Sunday',
    };
    return days[key.toLowerCase()] ?? key;
  }

  IconData _getCategoryIcon(String iconName) {
    final icons = {
      'fuel': Icons.local_gas_station,
      'charging': Icons.ev_station,
      'food': Icons.restaurant,
      'rest': Icons.bed,
      'service': Icons.build,
      'parking': Icons.local_parking,
      'shopping': Icons.shopping_cart,
      'entertainment': Icons.movie,
      'mechanic': Icons.build_circle,
    };
    return icons[iconName] ?? Icons.place;
  }

  Color _parseColor(String hexColor) {
    try {
      final color = hexColor.replaceFirst('#', '');
      if (color.length == 6) {
        return Color(int.parse('0xFF$color'));
      } else if (color.length == 8) {
        return Color(int.parse('0x$color'));
      }
    } catch (_) {}
    return Colors.blue;
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon,
            size: 20, color: Theme.of(context).colorScheme.onSurfaceVariant),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              Text(value),
            ],
          ),
        ),
      ],
    );
  }
}
