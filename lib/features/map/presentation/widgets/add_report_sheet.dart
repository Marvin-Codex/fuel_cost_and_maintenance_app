import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import '../../domain/report.dart';

/// Bottom sheet for adding a new report
class AddReportSheet extends StatefulWidget {
  const AddReportSheet({
    super.key,
    required this.reportTypeConfigs,
    required this.initialLocation,
    required this.onSubmit,
  });

  final List<MapReportTypeConfig> reportTypeConfigs;
  final LatLng initialLocation;
  final Future<void> Function(Map<String, dynamic>) onSubmit;

  @override
  State<AddReportSheet> createState() => _AddReportSheetState();
}

class _AddReportSheetState extends State<AddReportSheet> {
  final _formKey = GlobalKey<FormState>();
  final _noteController = TextEditingController();
  String? _selectedTypeKey;
  int _severity = 1;
  int _radiusM = 200;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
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
                      'Report an Issue',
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
              // Form
              Expanded(
                child: Form(
                  key: _formKey,
                  child: ListView(
                    controller: scrollController,
                    padding: const EdgeInsets.all(16),
                    children: [
                      // Report type
                      DropdownButtonFormField<String>(
                        value: _selectedTypeKey,
                        decoration: const InputDecoration(
                          labelText: 'Report Type *',
                          border: OutlineInputBorder(),
                        ),
                        items: widget.reportTypeConfigs.map((config) => DropdownMenuItem(
                          value: config.typeKey,
                          child: Text(config.name),
                        )).toList(),
                        onChanged: (value) {
                          setState(() {
                            _selectedTypeKey = value;
                          });
                        },
                        validator: (value) =>
                            value == null ? 'Required' : null,
                      ),
                      const SizedBox(height: 16),
                      // Severity
                      const Text('Severity', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      SegmentedButton<int>(
                        segments: const [
                          ButtonSegment(value: 1, label: Text('Low'), icon: Icon(Icons.circle_outlined)),
                          ButtonSegment(value: 2, label: Text('Medium'), icon: Icon(Icons.circle)),
                          ButtonSegment(value: 3, label: Text('High'), icon: Icon(Icons.circle)),
                        ],
                        selected: {_severity},
                        onSelectionChanged: (set) {
                          setState(() => _severity = set.first);
                        },
                      ),
                      const SizedBox(height: 16),
                      // Radius
                      const Text('Radius (meters)', style: TextStyle(fontWeight: FontWeight.bold)),
                      const SizedBox(height: 8),
                      Slider(
                        value: _radiusM.toDouble(),
                        min: 50,
                        max: 1000,
                        divisions: 19,
                        label: '${_radiusM}m',
                        onChanged: (value) {
                          setState(() => _radiusM = value.round());
                        },
                      ),
                      Text('$_radiusM meters'),
                      const SizedBox(height: 16),
                      // Note
                      TextFormField(
                        controller: _noteController,
                        decoration: const InputDecoration(
                          labelText: 'Description *',
                          hintText: 'Describe what you see...',
                          border: OutlineInputBorder(),
                        ),
                        maxLines: 4,
                        validator: (value) =>
                            value?.isEmpty ?? true ? 'Required' : null,
                      ),
                      const SizedBox(height: 16),
                      // Location info
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.location_on,
                              color: Theme.of(context).colorScheme.onPrimaryContainer,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Location: ${widget.initialLocation.latitude.toStringAsFixed(6)}, ${widget.initialLocation.longitude.toStringAsFixed(6)}',
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.onPrimaryContainer,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      // Submit button
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _isSubmitting ? null : _submit,
                          child: _isSubmitting
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Text('Submit Report'),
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

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedTypeKey == null) return;

    setState(() => _isSubmitting = true);

    try {
      final payload = {
        'type': _selectedTypeKey,
        'lat': widget.initialLocation.latitude,
        'lng': widget.initialLocation.longitude,
        'radius_m': _radiusM,
        'note': _noteController.text.trim(),
        'severity': _severity,
      };

      await widget.onSubmit(payload);
      if (mounted) Navigator.pop(context);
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