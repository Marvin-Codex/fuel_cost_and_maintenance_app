import 'package:flutter/material.dart';
import '../../domain/place.dart';

/// Category filter chips widget
class CategoryChips extends StatelessWidget {
  const CategoryChips({
    super.key,
    required this.categories,
    required this.selectedCategoryIds,
    required this.onCategoryTap,
    required this.onSpecializationTap,
    required this.allSpecializations,
  });

  final List<MapCategory> categories;
  final Set<String> selectedCategoryIds;
  final void Function(String categoryId) onCategoryTap;
  final void Function(String specializationId) onSpecializationTap;
  final List<MapSpecialization> allSpecializations;

  List<MapSpecialization> _getSpecializationsForCategory(String categoryId) {
    return allSpecializations.where((s) => s.categoryId == categoryId).toList();
  }

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) return const SizedBox.shrink();

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: categories.map((category) {
          final isSelected = selectedCategoryIds.contains(category.id);
          final specializations = _getSpecializationsForCategory(category.id);

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Category chip
                FilterChip(
                  label: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _getCategoryIcon(category.icon),
                        size: 16,
                        color: isSelected
                            ? Theme.of(context).colorScheme.onPrimary
                            : Theme.of(context).colorScheme.onSurface,
                      ),
                      const SizedBox(width: 4),
                      Text(category.name),
                    ],
                  ),
                  selected: isSelected,
                  onSelected: (_) => onCategoryTap(category.id),
                  selectedColor: _parseColor(category.color),
                  checkmarkColor: Theme.of(context).colorScheme.onPrimary,
                  backgroundColor: Theme.of(context).colorScheme.surface,
                  side: BorderSide(
                    color: isSelected
                        ? _parseColor(category.color)
                        : Theme.of(context).colorScheme.outline,
                  ),
                ),
                // Specialization chips (shown when category is selected)
                if (isSelected && specializations.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: specializations.map((spec) {
                        final isSpecSelected =
                            selectedCategoryIds.contains(spec.id);
                        return Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: FilterChip(
                            label: Text(
                              spec.name,
                              style: TextStyle(
                                fontSize: 12,
                                color: isSpecSelected
                                    ? Theme.of(context).colorScheme.onPrimary
                                    : Theme.of(context).colorScheme.onSurface,
                              ),
                            ),
                            selected: isSpecSelected,
                            onSelected: (_) => onSpecializationTap(spec.id),
                            selectedColor:
                                _parseColor(category.color).withOpacity(0.7),
                            backgroundColor:
                                Theme.of(context).colorScheme.surface,
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ],
            ),
          );
        }).toList(),
      ),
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
      'tire': Icons.settings,
      'car_wash': Icons.local_car_wash,
      'hotel': Icons.hotel,
      'camping': Icons.campaign_outlined,
      'wifi': Icons.wifi,
      'atm': Icons.account_balance,
      'toilet': Icons.wc,
      'shower': Icons.shower,
      'laundry': Icons.local_laundry_service,
      'gym': Icons.fitness_center,
      'pharmacy': Icons.local_pharmacy,
      'hospital': Icons.local_hospital,
      'police': Icons.local_police,
      'border': Icons.flag,
      'customs': Icons.business,
      'ferry': Icons.directions_boat,
      'tunnel': Icons.subway,
      'bridge': Icons.linear_scale,
      'viewpoint': Icons.visibility,
      'park': Icons.park,
      'beach': Icons.beach_access,
      'picnic': Icons.outdoor_grill,
      'playground': Icons.park,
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
