import 'package:flutter/material.dart';
import '../../domain/place.dart';

/// Filter bottom sheet
class FilterSheet extends StatelessWidget {
  const FilterSheet({
    super.key,
    required this.categories,
    required this.selectedCategoryIds,
    required this.selectedSpecializationIds,
    required this.allSpecializations,
    required this.searchRadiusKm,
    required this.showPlaces,
    required this.showReports,
    required this.onCategoryTap,
    required this.onSpecializationTap,
    required this.onRadiusChanged,
    required this.onShowPlacesChanged,
    required this.onShowReportsChanged,
    required this.onClearFilters,
    required this.onApply,
  });

  final List<MapCategory> categories;
  final Set<String> selectedCategoryIds;
  final Set<String> selectedSpecializationIds;
  final List<MapSpecialization> allSpecializations;
  final double searchRadiusKm;
  final bool showPlaces;
  final bool showReports;
  final void Function(String categoryId) onCategoryTap;
  final void Function(String specializationId) onSpecializationTap;
  final void Function(double radiusKm) onRadiusChanged;
  final void Function(bool show) onShowPlacesChanged;
  final void Function(bool show) onShowReportsChanged;
  final VoidCallback onClearFilters;
  final VoidCallback onApply;

  List<MapSpecialization> _getSpecializationsForCategory(String categoryId) {
    return allSpecializations
        .where((s) => s.categoryId == categoryId)
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.5,
      maxChildSize: 0.95,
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
                    Text(
                      'Filters',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: onClearFilters,
                      child: const Text('Clear All'),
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
                    // Show/hide layers
                    const Text('Map Layers', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    SwitchListTile(
                      title: const Text('Show Places'),
                      value: showPlaces,
                      onChanged: onShowPlacesChanged,
                      contentPadding: EdgeInsets.zero,
                    ),
                    SwitchListTile(
                      title: const Text('Show Reports'),
                      value: showReports,
                      onChanged: onShowReportsChanged,
                      contentPadding: EdgeInsets.zero,
                    ),
                    const SizedBox(height: 16),
                    // Search radius
                    const Text('Search Radius', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Slider(
                      value: searchRadiusKm,
                      min: 1,
                      max: 50,
                      divisions: 49,
                      label: '${searchRadiusKm.toStringAsFixed(1)} km',
                      onChanged: onRadiusChanged,
                    ),
                    Text(
                      'Radius: ${searchRadiusKm.toStringAsFixed(1)} km',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Categories
                    const Text('Categories', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    ...categories.map((category) {
                      final isSelected = selectedCategoryIds.contains(category.id);
                      final specializations = _getSpecializationsForCategory(category.id);
                      return ExpansionTile(
                        initiallyExpanded: isSelected,
                        title: Row(
                          children: [
                            Icon(
                              _getCategoryIcon(category.icon),
                              color: _parseColor(category.color),
                            ),
                            const SizedBox(width: 8),
                            Text(category.name),
                            const Spacer(),
                            Checkbox(
                              value: isSelected,
                              onChanged: (_) => onCategoryTap(category.id),
                            ),
                          ],
                        ),
                        children: specializations.map((spec) {
                          final isSpecSelected = selectedSpecializationIds.contains(spec.id);
                          return CheckboxListTile(
                            title: Text(spec.name),
                            subtitle: Text(spec.description),
                            value: isSpecSelected,
                            onChanged: (_) => onSpecializationTap(spec.id),
                            contentPadding: const EdgeInsets.only(left: 32),
                          );
                        }).toList(),
                      );
                    }),
                  ],
                ),
              ),
              // Apply button
              Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: onApply,
                    child: const Text('Apply Filters'),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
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