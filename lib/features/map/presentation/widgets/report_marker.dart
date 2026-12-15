import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart' as flutter_map;
import '../../domain/report.dart';

flutter_map.Marker buildReportMarker({
  required MapReport report,
  required VoidCallback onTap,
}) {
  Color getReportColor(ReportType type) {
    switch (type) {
      case ReportType.danger:
        return Colors.red;
      case ReportType.accident:
        return Colors.orange;
      case ReportType.traffic:
        return Colors.blue;
      case ReportType.roadwork:
        return Colors.amber;
      case ReportType.closure:
        return Colors.purple;
      case ReportType.flood:
        return Colors.lightBlue;
      case ReportType.police:
        return Colors.deepOrange;
      case ReportType.hazard:
        return Colors.redAccent;
    }
  }

  IconData getReportIcon(ReportType type) {
    switch (type) {
      case ReportType.danger:
        return Icons.warning;
      case ReportType.accident:
        return Icons.car_crash;
      case ReportType.traffic:
        return Icons.traffic_outlined;
      case ReportType.roadwork:
        return Icons.construction;
      case ReportType.closure:
        return Icons.block;
      case ReportType.flood:
        return Icons.water_drop;
      case ReportType.police:
        return Icons.local_police;
      case ReportType.hazard:
        return Icons.report_problem;
    }
  }

  return flutter_map.Marker(
    point: report.location,
    width: 36,
    height: 36,
    child: GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        decoration: BoxDecoration(
          color: getReportColor(report.type),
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
            getReportIcon(report.type),
            color: Colors.white,
            size: 16,
          ),
        ),
      ),
    ),
  );
}
