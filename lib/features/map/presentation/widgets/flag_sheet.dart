import 'package:flutter/material.dart';
import '../../domain/specialization.dart';

/// Bottom sheet for flagging content (places, reviews, reports)
class FlagSheet extends StatefulWidget {
  const FlagSheet({
    super.key,
    required this.targetType,
    required this.targetId,
    required this.contentPreview,
    required this.onSubmit,
  });

  final FlagTargetType targetType;
  final String targetId;
  final String contentPreview;
  final Future<void> Function(FlagTargetType, String, FlagReason, String?) onSubmit;

  @override
  State<FlagSheet> createState() => _FlagSheetState();
}

class _FlagSheetState extends State<FlagSheet> {
  final _formKey = GlobalKey<FormState>();
  final _detailsController = TextEditingController();
  FlagReason? _selectedReason;
  bool _isSubmitting = false;

  static const List<FlagReason> _flagReasons = [
    FlagReason.spam,
    FlagReason.wrong,
    FlagReason.abusive,
    FlagReason.unsafe,
    FlagReason.duplicate,
    FlagReason.other,
  ];

  @override
  void dispose() {
    _detailsController.dispose();
    super.dispose();
  }

  String _getContentTypeLabel() {
    switch (widget.targetType) {
      case FlagTargetType.place:
        return 'Place';
      case FlagTargetType.review:
        return 'Review';
      case FlagTargetType.report:
        return 'Report';
      case FlagTargetType.proposal:
        return 'Edit Proposal';
    }
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.5,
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
                    Text(
                      'Flag ${_getContentTypeLabel()}',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              // Content preview
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                color: Theme.of(context).colorScheme.surfaceContainerHighest.withOpacity(0.5),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          _getContentTypeIcon(),
                          size: 20,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Flagging this ${_getContentTypeLabel().toLowerCase()}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.contentPreview,
                      style: Theme.of(context).textTheme.bodyMedium,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              // Form
              Expanded(
                child: Form(
                  key: _formKey,
                  child: ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.all(16),
                    children: [
                      // Reason selection
                      const Text('Reason *',
                          style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 12),
                      ..._flagReasons.map((reason) => _ReasonTile(
                        reason: reason,
                        isSelected: _selectedReason == reason,
                        onTap: () => setState(() => _selectedReason = reason),
                      )),
                      const SizedBox(height: 16),

                      // Details
                      TextFormField(
                        controller: _detailsController,
                        decoration: const InputDecoration(
                          labelText: 'Additional Details (optional)',
                          hintText: 'Provide more context about why you are flagging this...',
                          border: OutlineInputBorder(),
                          alignLabelWithHint: true,
                        ),
                        maxLines: 4,
                      ),
                      const SizedBox(height: 24),

                      // Warning
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.errorContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              color: Theme.of(context).colorScheme.onErrorContainer,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                'False flags may affect your trust level. Only flag content that genuinely violates guidelines.',
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: Theme.of(context).colorScheme.onErrorContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Submit button
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _isSubmitting ? null : _submitFlag,
                          style: FilledButton.styleFrom(
                            backgroundColor: Theme.of(context).colorScheme.error,
                            foregroundColor: Theme.of(context).colorScheme.onError,
                          ),
                          child: _isSubmitting
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation(Colors.white),
                                  ),
                                )
                              : const Text('Submit Flag'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  IconData _getContentTypeIcon() {
    switch (widget.targetType) {
      case FlagTargetType.place:
        return Icons.place;
      case FlagTargetType.review:
        return Icons.rate_review;
      case FlagTargetType.report:
        return Icons.report;
      case FlagTargetType.proposal:
        return Icons.edit;
    }
  }

  Future<void> _submitFlag() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedReason == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a reason')),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      await widget.onSubmit(
        widget.targetType,
        widget.targetId,
        _selectedReason!,
        _detailsController.text.trim().isEmpty ? null : _detailsController.text.trim(),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }
}

class _ReasonTile extends StatelessWidget {
  const _ReasonTile({
    required this.reason,
    required this.isSelected,
    required this.onTap,
  });

  final FlagReason reason;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(
            color: isSelected
                ? colorScheme.primary
                : colorScheme.outline.withOpacity(0.3),
            width: isSelected ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(8),
          color: isSelected
              ? colorScheme.primaryContainer.withOpacity(0.3)
              : colorScheme.surface,
        ),
        child: Row(
          children: [
            Radio<FlagReason>(
              value: reason,
              groupValue: isSelected ? reason : null,
              onChanged: (_) => onTap(),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _getReasonLabel(reason),
                    style: TextStyle(
                      fontWeight: FontWeight.w500,
                      color: isSelected ? colorScheme.primary : colorScheme.onSurface,
                    ),
                  ),
                  Text(
                    _getReasonDescription(reason),
                    style: TextStyle(
                      fontSize: 12,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getReasonLabel(FlagReason reason) {
    switch (reason) {
      case FlagReason.spam:
        return 'Spam';
      case FlagReason.wrong:
        return 'Wrong Information';
      case FlagReason.abusive:
        return 'Abusive Content';
      case FlagReason.unsafe:
        return 'Unsafe/Dangerous';
      case FlagReason.duplicate:
        return 'Duplicate';
      case FlagReason.other:
        return 'Other';
    }
  }

  String _getReasonDescription(FlagReason reason) {
    switch (reason) {
      case FlagReason.spam:
        return 'This is spam or promotional content';
      case FlagReason.wrong:
        return 'The information is incorrect or outdated';
      case FlagReason.abusive:
        return 'Contains abusive language or harassment';
      case FlagReason.unsafe:
        return 'Content describes unsafe or dangerous conditions';
      case FlagReason.duplicate:
        return 'This is a duplicate entry';
      case FlagReason.other:
        return 'Another reason not listed above';
    }
  }
}