import 'package:flutter/material.dart';
import '../../domain/fuel_price.dart';

/// Bottom sheet for fuel price reports - show median price and add new price
class FuelPriceSheet extends StatefulWidget {
  const FuelPriceSheet({
    super.key,
    required this.placeId,
    required this.placeName,
    required this.onSubmitPrice,
    required this.onLoadPriceReports,
  });

  final String placeId;
  final String placeName;
  final Future<void> Function(Map<String, dynamic>) onSubmitPrice;
  final Future<List<MapFuelPriceReport>> Function() onLoadPriceReports;

  @override
  State<FuelPriceSheet> createState() => _FuelPriceSheetState();
}

class _FuelPriceSheetState extends State<FuelPriceSheet> {
  final _formKey = GlobalKey<FormState>();
  final _priceController = TextEditingController();
  String? _selectedFuelType;
  bool _isSubmitting = false;
  final List<MapFuelPriceReport> _priceReports = [];
  bool _loadingPrices = true;
  final Map<String, double> _medianByFuelType = {};

  final List<String> _fuelTypes = [
    'gasoline_95',
    'gasoline_98',
    'diesel',
    'diesel_premium',
    'lpg',
    'cng',
    'electric',
    'hydrogen',
  ];

  @override
  void initState() {
    super.initState();
    _loadPriceReports();
  }

  @override
  void dispose() {
    _priceController.dispose();
    super.dispose();
  }

  Future<void> _loadPriceReports() async {
    setState(() => _loadingPrices = true);
    try {
      final reports = await widget.onLoadPriceReports();
      if (mounted) {
        setState(() {
          _priceReports
            ..clear()
            ..addAll(reports);
          _loadingPrices = false;
        });
        _calculateMedian();
      }
    } catch (e) {
      if (mounted) setState(() => _loadingPrices = false);
    }
  }

  void _calculateMedian() {
    // Group by fuel type and calculate median for each
    final grouped = <String, List<double>>{};
    for (final report in _priceReports) {
      grouped.putIfAbsent(report.fuelType, () => []).add(report.price);
    }

    _medianByFuelType.clear();
    for (final entry in grouped.entries) {
      final prices = entry.value..sort();
      final mid = prices.length ~/ 2;
      final median = prices.length % 2 == 0
          ? (prices[mid - 1] + prices[mid]) / 2
          : prices[mid];
      _medianByFuelType[entry.key] = median;
    }

    // Set the default median to show (first available fuel type)
    if (_medianByFuelType.isNotEmpty) {
      _medianFuelType = _medianByFuelType.keys.first;
    }
  }

  String? _medianFuelType;

  double? get _medianPrice => _medianFuelType != null ? _medianByFuelType[_medianFuelType] : null;

  String _formatFuelType(String type) {
    const names = {
      'gasoline_95': 'Gasoline 95',
      'gasoline_98': 'Gasoline 98',
      'diesel': 'Diesel',
      'diesel_premium': 'Premium Diesel',
      'lpg': 'LPG',
      'cng': 'CNG',
      'electric': 'Electric (per kWh)',
      'hydrogen': 'Hydrogen',
    };
    return names[type] ?? type;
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
                      'Fuel Prices: ${widget.placeName}',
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
              // Content
              Expanded(
                child: _loadingPrices
                    ? const Center(child: CircularProgressIndicator())
                    : ListView(
                        controller: scrollController,
                        padding: const EdgeInsets.all(16),
                        children: [
                          // Median price display
                          if (_medianPrice != null) ...[
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .primaryContainer,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Median Price',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onPrimaryContainer
                                              .withOpacity(0.8),
                                        ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Text(
                                        _medianFuelType != null
                                            ? '${_formatFuelType(_medianFuelType!)}: '
                                            : '',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium
                                            ?.copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onPrimaryContainer,
                                            ),
                                      ),
                                      Text(
                                        _medianPrice!.toStringAsFixed(2),
                                        style: Theme.of(context)
                                            .textTheme
                                            .headlineMedium
                                            ?.copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onPrimaryContainer,
                                              fontWeight: FontWeight.bold,
                                            ),
                                      ),
                                      Text(
                                        _medianFuelType == 'electric'
                                            ? ' / kWh'
                                            : ' / L',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium
                                            ?.copyWith(
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onPrimaryContainer
                                                  .withOpacity(0.8),
                                            ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    'Based on ${_priceReports.length} report(s)',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall
                                        ?.copyWith(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onPrimaryContainer
                                              .withOpacity(0.8),
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                          ] else ...[
                            Center(
                              child: Padding(
                                padding: const EdgeInsets.all(32),
                                child: Column(
                                  children: [
                                    Icon(
                                      Icons.local_gas_station_outlined,
                                      size: 48,
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                                    const SizedBox(height: 16),
                                    Text(
                                      'No price reports yet',
                                      style: Theme.of(context).textTheme.titleMedium,
                                    ),
                                    const SizedBox(height: 8),
                                    Text(
                                      'Be the first to report a price!',
                                      style: Theme.of(context)
                                          .textTheme.bodyMedium
                                          ?.copyWith(
                                            color: Theme.of(context)
                                                .colorScheme
                                                .onSurfaceVariant,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                          ],
                          // Show all median prices by fuel type
                          if (_medianByFuelType.isNotEmpty) ...[
                            const Text('Median Prices by Fuel Type',
                                style: TextStyle(fontWeight: FontWeight.bold)),
                            const SizedBox(height: 12),
                            ..._medianByFuelType.entries.map((entry) {
                              final fuelType = entry.key;
                              final median = entry.value;
                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        _formatFuelType(fuelType),
                                        style: Theme.of(context).textTheme.bodyMedium,
                                      ),
                                    ),
                                    Text(
                                      '\$${median.toStringAsFixed(2)}${fuelType == 'electric' ? '/kWh' : '/L'}',
                                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        color: Theme.of(context).colorScheme.primary,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                            const SizedBox(height: 16),
                          ],
                          // Recent price reports
                          if (_priceReports.isNotEmpty) ...[
                            const Text('Recent Reports',
                                style: TextStyle(fontWeight: FontWeight.bold)),
                            const SizedBox(height: 12),
                            ..._priceReports.take(10).map((report) => _PriceCard(report: report)),
                            const SizedBox(height: 24),
                          ],
                          // Add price form
                          const Text('Report a Price',
                              style: TextStyle(fontWeight: FontWeight.bold)),
                          const SizedBox(height: 12),
                          Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Fuel type
                                DropdownButtonFormField<String>(
                                  value: _selectedFuelType,
                                  decoration: const InputDecoration(
                                    labelText: 'Fuel Type *',
                                    border: OutlineInputBorder(),
                                  ),
                                  items: _fuelTypes.map((type) => DropdownMenuItem(
                                    value: type,
                                    child: Text(_formatFuelType(type)),
                                  )).toList(),
                                  onChanged: (value) {
                                    setState(() => _selectedFuelType = value);
                                  },
                                  validator: (value) =>
                                      value == null ? 'Required' : null,
                                ),
                                const SizedBox(height: 16),
                                // Price per liter
                                TextFormField(
                                  controller: _priceController,
                                  decoration: InputDecoration(
                                    labelText: 'Price per ${_selectedFuelType == 'electric' ? 'kWh' : 'Liter'} *',
                                    hintText: 'e.g., 1.45',
                                    border: const OutlineInputBorder(),
                                    prefixText: '\$ ',
                                  ),
                                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                                  validator: (value) {
                                    if (value?.isEmpty ?? true) return 'Required';
                                    final price = double.tryParse(value!);
                                    if (price == null || price <= 0) {
                                      return 'Enter a valid price';
                                    }
                                    return null;
                                  },
                                ),
                                const SizedBox(height: 24),
                                // Submit button
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton(
                                    onPressed: _isSubmitting ? null : _submitPrice,
                                    child: _isSubmitting
                                        ? const SizedBox(
                                            height: 20,
                                            width: 20,
                                            child: CircularProgressIndicator(strokeWidth: 2),
                                          )
                                        : const Text('Submit Price'),
                                  ),
                                ),
                              ],
                            ),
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

  Future<void> _submitPrice() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedFuelType == null) return;

    setState(() => _isSubmitting = true);

    try {
      final payload = {
        'fuelType': _selectedFuelType,
        'price': double.parse(_priceController.text.trim()),
      };

      await widget.onSubmitPrice(payload);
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

class _PriceCard extends StatelessWidget {
  const _PriceCard({required this.report});

  final MapFuelPriceReport report;

  String _formatFuelType(String type) {
    const names = {
      'gasoline_95': 'Gasoline 95',
      'gasoline_98': 'Gasoline 98',
      'diesel': 'Diesel',
      'diesel_premium': 'Premium Diesel',
      'lpg': 'LPG',
      'cng': 'CNG',
      'electric': 'Electric',
      'hydrogen': 'Hydrogen',
    };
    return names[type] ?? type;
  }

  String _formatReportedBy(String reportedBy) {
    // Just return the user ID for now
    return reportedBy;
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(
          Icons.local_gas_station,
          color: Theme.of(context).colorScheme.primary,
        ),
        title: Text(_formatFuelType(report.fuelType)),
        subtitle: Text('Reported by ${_formatReportedBy(report.reportedBy)} • ${_formatDate(report.reportedAt)}'),
        trailing: Text(
          '\$${report.price.toStringAsFixed(2)}${report.fuelType == 'electric' ? '/kWh' : '/L'}',
          style: Theme.of(context).textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${date.day}/${date.month}/${date.year}';
  }
}