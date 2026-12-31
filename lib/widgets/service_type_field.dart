import 'package:flutter/material.dart';

/// Service types offered everywhere (same list as the web app). "Other" lets the person type their own.
const kServiceTypes = <String>[
  'Oil Change',
  'Brake Inspection',
  'Air Filter Replacement',
  'Battery Service',
  'Tyre Service',
  'Timing Belt',
  'Full Service',
];

/// Dropdown of [kServiceTypes] plus "Other". The chosen/typed value always lives in [controller].
class ServiceTypeField extends StatefulWidget {
  const ServiceTypeField({
    super.key,
    required this.controller,
    this.label = 'Service type',
    this.errorText,
    this.onChanged,
  });

  final TextEditingController controller;
  final String label;
  final String? errorText;
  final VoidCallback? onChanged;

  @override
  State<ServiceTypeField> createState() => _ServiceTypeFieldState();
}

class _ServiceTypeFieldState extends State<ServiceTypeField> {
  static const _other = '__other__';
  late String? _selected;

  @override
  void initState() {
    super.initState();
    final text = widget.controller.text.trim();
    _selected = text.isEmpty
        ? null
        : (kServiceTypes.contains(text) ? text : _other);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        DropdownButtonFormField<String>(
          isExpanded: true,
          value: _selected,
          decoration: InputDecoration(
            labelText: widget.label,
            errorText: _selected == _other ? null : widget.errorText,
            prefixIcon: const Icon(Icons.build_outlined),
          ),
          items: [
            for (final type in kServiceTypes)
              DropdownMenuItem(value: type, child: Text(type)),
            const DropdownMenuItem(value: _other, child: Text('Other…')),
          ],
          onChanged: (value) {
            setState(() => _selected = value);
            if (value == _other) {
              widget.controller.text = '';
            } else if (value != null) {
              widget.controller.text = value;
            }
            widget.onChanged?.call();
          },
        ),
        if (_selected == _other) ...[
          const SizedBox(height: 12),
          TextField(
            controller: widget.controller,
            maxLength: 120,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (_) => widget.onChanged?.call(),
            decoration: InputDecoration(
              labelText: 'Specify the service',
              errorText: widget.errorText,
            ),
          ),
        ],
      ],
    );
  }
}
