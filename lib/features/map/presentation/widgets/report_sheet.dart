import 'package:flutter/material.dart';
import '../../domain/report.dart';
import '../../domain/specialization.dart';

/// Bottom sheet for report details
class ReportSheet extends StatelessWidget {
  const ReportSheet({
    super.key,
    required this.report,
    required this.onClose,
    required this.onVote,
    required this.onFlag,
  });

  final MapReport report;
  final VoidCallback onClose;
  final Future<void> Function(ReportVoteValue) onVote;
  final Future<void> Function(FlagTargetType, String, FlagReason, String?) onFlag;

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.4,
      minChildSize: 0.3,
      maxChildSize: 0.7,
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
                      backgroundColor: _getReportColor(report.type),
                      child: Icon(
                        _getReportIcon(report.type),
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _getReportTypeLabel(report.type),
                            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Severity: ${report.severity}/3',
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context).colorScheme.onSurfaceVariant,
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
                    // Note
                    if (report.note.isNotEmpty) ...[
                      Text(
                        report.note,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 16),
                    ],
                    // Status badges
                    Row(
                      children: [
                        _StatusBadge(
                          label: report.status.name.toUpperCase(),
                          color: _getStatusColor(report.status),
                        ),
                        const SizedBox(width: 8),
                        _StatusBadge(
                          label: report.source.name.toUpperCase(),
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Voting
                    const Text('Community Verification', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => onVote(ReportVoteValue.confirm),
                            icon: const Icon(Icons.check_circle, color: Colors.green),
                            label: Text('Confirm (${report.confirmations})'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.green,
                              side: const BorderSide(color: Colors.green),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => onVote(ReportVoteValue.dismiss),
                            icon: const Icon(Icons.cancel, color: Colors.red),
                            label: Text('Dismiss (${report.dismissals})'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.red,
                              side: const BorderSide(color: Colors.red),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Expiry
                    Text(
                      'Expires: ${_formatDateTime(report.expiresAt)}',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Flag button
                    const Text('Actions', style: TextStyle(fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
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

  void _showFlagSheet(BuildContext context) {
    // TODO: Implement flag sheet
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Flag sheet coming soon')),
    );
  }

  String _getReportTypeLabel(ReportType type) {
    switch (type) {
      case ReportType.danger:
        return 'Danger';
      case ReportType.accident:
        return 'Accident';
      case ReportType.traffic:
        return 'Traffic';
      case ReportType.roadwork:
        return 'Roadwork';
      case ReportType.closure:
        return 'Road Closure';
      case ReportType.flood:
        return 'Flooding';
      case ReportType.police:
        return 'Police';
      case ReportType.hazard:
        return 'Hazard';
    }
  }

  Color _getReportColor(ReportType type) {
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

  IconData _getReportIcon(ReportType type) {
    switch (type) {
      case ReportType.danger:
        return Icons.warning;
      case ReportType.accident:
        return Icons.car_crash;
      case ReportType.traffic:
        return Icons.traffic;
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

  Color _getStatusColor(ReportStatus status) {
    switch (status) {
      case ReportStatus.active:
        return Colors.green;
      case ReportStatus.expired:
        return Colors.orange;
      case ReportStatus.hidden:
        return Colors.grey;
    }
  }

  String _formatDateTime(DateTime dateTime) {
    final now = DateTime.now();
    final diff = dateTime.difference(now);
    if (diff.inMinutes < 60) {
      return '${diff.inMinutes}m';
    } else if (diff.inHours < 24) {
      return '${diff.inHours}h ${diff.inMinutes % 60}m';
    } else {
      return '${diff.inDays}d ${diff.inHours % 24}h';
    }
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.label,
    required this.color,
  });

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}