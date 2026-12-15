import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' as flutter_map;
import '../../domain/place.dart';

flutter_map.Marker buildPlaceMarker({
  required MapPlace place,
  required VoidCallback onTap,
}) {
  Color getCategoryColor(String categoryId) {
    final colors = [
      Colors.blue,
      Colors.green,
      Colors.orange,
      Colors.red,
      Colors.purple,
      Colors.teal,
      Colors.indigo,
      Colors.pink,
    ];
    return colors[categoryId.hashCode.abs() % colors.length];
  }

  IconData getCategoryIcon(String categoryId) {
    const icons = {
      'fuel': Icons.local_gas_station,
      'charging': Icons.ev_station,
      'food': Icons.restaurant,
      'rest': Icons.bed,
      'service': Icons.build,
      'parking': Icons.local_parking,
      'shopping': Icons.shopping_cart,
      'entertainment': Icons.movie,
    };
    return icons[categoryId] ?? Icons.place;
  }

  return flutter_map.Marker(
    point: place.location,
    width: 40,
    height: 40,
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: getCategoryColor(place.category.id),
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Center(
          child: Icon(
            getCategoryIcon(place.category.id),
            color: Colors.white,
            size: 18,
          ),
        ),
      ),
    ),
  );
}
