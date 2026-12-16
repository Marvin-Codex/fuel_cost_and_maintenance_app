import 'package:flutter/material.dart';
import '../../domain/place.dart';

/// Bottom sheet for proposing edits to a place
class ProposeEditSheet extends StatefulWidget {
  const ProposeEditSheet({
    super.key,
    required this.place,
    required this.onSubmit,
  });

  final MapPlace place;
  final Future<void> Function(Map<String, dynamic>) onSubmit;

  @override
  State<ProposeEditSheet> createState() => _ProposeEditSheetState();
}

class _ProposeEditSheetState extends State<ProposeEditSheet> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _addressController = TextEditingController();
  final _phoneController = TextEditingController();
  final _websiteController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _openingHoursController = TextEditingController();

  String? _selectedCategory;
  bool _isSubmitting = false;

  final List<String> _categories = [
    'mechanic',
    'fuel',
    'ev_charging',
    'battery_swap',
    'lodging',
  ];

  @override
  void initState() {
    super.initState();
    _initializeFields();
  }

  void _initializeFields() {
    _nameController.text = widget.place.name;
    _addressController.text = widget.place.addressText ?? '';
    _phoneController.text = widget.place.phone ?? '';
    _websiteController.text = ''; // website not in model
    _descriptionController.text = widget.place.description;
    _openingHoursController.text = _formatHours(widget.place.hours);
    _selectedCategory = widget.place.category.id;
  }

  String _formatHours(Map<String, dynamic> hours) {
    if (hours.isEmpty) return '';
    return hours.entries.map((e) => '${_formatDay(e.key)}: ${e.value}').join(', ');
  }

  String _formatCategory(String categoryId) {
    const names = {
      'mechanic': 'Mechanic / Garage',
      'fuel': 'Fuel Station',
      'ev_charging': 'EV Charging Station',
      'battery_swap': 'Battery Swap Station',
      'lodging': 'Lodging / Hotel',
    };
    return names[categoryId] ?? categoryId;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _websiteController.dispose();
    _descriptionController.dispose();
    _openingHoursController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.6,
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
                      'Propose Edit',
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
              // Current values hint
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                color: Theme.of(context).colorScheme.primaryContainer.withOpacity(0.3),
                child: Text(
                  'Current values are shown as defaults. Only changed fields will be sent.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onPrimaryContainer,
                  ),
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
                      // Name
                      TextFormField(
                        controller: _nameController,
                        decoration: const InputDecoration(
                          labelText: 'Place Name *',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.place),
                        ),
                        validator: (value) =>
                            value?.trim().isEmpty ?? true ? 'Required' : null,
                      ),
                      const SizedBox(height: 16),

                      // Category
                      DropdownButtonFormField<String>(
                        value: _selectedCategory,
                        decoration: const InputDecoration(
                          labelText: 'Category *',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.category),
                        ),
                        items: _categories.map((cat) => DropdownMenuItem(
                          value: cat,
                          child: Text(_formatCategory(cat)),
                        )).toList(),
                        onChanged: (value) {
                          setState(() => _selectedCategory = value);
                        },
                        validator: (value) => value == null ? 'Required' : null,
                      ),
                      const SizedBox(height: 16),

                      // Address
                      TextFormField(
                        controller: _addressController,
                        decoration: const InputDecoration(
                          labelText: 'Address',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.location_on),
                        ),
                        maxLines: 2,
                      ),
                      const SizedBox(height: 16),

                      // Phone
                      TextFormField(
                        controller: _phoneController,
                        decoration: const InputDecoration(
                          labelText: 'Phone Number',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.phone),
                        ),
                        keyboardType: TextInputType.phone,
                      ),
                      const SizedBox(height: 16),

                      // Website
                      TextFormField(
                        controller: _websiteController,
                        decoration: const InputDecoration(
                          labelText: 'Website',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.language),
                        ),
                        keyboardType: TextInputType.url,
                      ),
                      const SizedBox(height: 16),

                      // Opening Hours
                      TextFormField(
                        controller: _openingHoursController,
                        decoration: const InputDecoration(
                          labelText: 'Opening Hours',
                          hintText: 'e.g., Mon-Fri 8:00-18:00, Sat 9:00-14:00',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.access_time),
                        ),
                        maxLines: 2,
                      ),
                      const SizedBox(height: 16),

                      // Description
                      TextFormField(
                        controller: _descriptionController,
                        decoration: const InputDecoration(
                          labelText: 'Description',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.description),
                          alignLabelWithHint: true,
                        ),
                        maxLines: 4,
                      ),
                      const SizedBox(height: 24),

                      // Submit button
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _isSubmitting ? null : _submitEdit,
                          child: _isSubmitting
                              ? const SizedBox(
                                  height: 20,
                                  width: 20,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Text('Submit Edit Proposal'),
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

  Future<void> _submitEdit() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);

    try {
      final changes = <String, dynamic>{};

      if (_nameController.text.trim() != widget.place.name) {
        changes['name'] = _nameController.text.trim();
      }
      if (_selectedCategory != widget.place.category.id) {
        changes['category'] = _selectedCategory;
      }
      if (_addressController.text.trim() != (widget.place.addressText ?? '')) {
        changes['addressText'] = _addressController.text.trim().isEmpty ? null : _addressController.text.trim();
      }
      if (_phoneController.text.trim() != (widget.place.phone ?? '')) {
        changes['phone'] = _phoneController.text.trim().isEmpty ? null : _phoneController.text.trim();
      }
      // website not in model
      if (_openingHoursController.text.trim() != _formatHours(widget.place.hours)) {
        // Parse hours string back to map - simplified for now
        changes['hours'] = _parseHours(_openingHoursController.text.trim());
      }
      if (_descriptionController.text.trim() != widget.place.description) {
        changes['description'] = _descriptionController.text.trim().isEmpty ? null : _descriptionController.text.trim();
      }

      if (changes.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No changes made')),
          );
        }
        return;
      }

      await widget.onSubmit(changes);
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

  Map<String, dynamic> _parseHours(String hoursStr) {
    // Simple parsing: "Mon: 8:00-18:00, Tue: 9:00-17:00"
    final result = <String, dynamic>{};
    for (final part in hoursStr.split(',')) {
      final parts = part.split(':');
      if (parts.length >= 2) {
        final day = parts[0].trim().toLowerCase();
        final time = parts.sublist(1).join(':').trim();
        result[day] = time;
      }
    }
    return result;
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
}