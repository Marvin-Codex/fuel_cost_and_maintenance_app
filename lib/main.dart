import 'dart:async';

import 'package:flutter/material.dart';

import 'database/app_database.dart' show AppDatabase;
import 'models/fuel_record.dart';
import 'models/vehicle.dart';
import 'screens/maintenance_page.dart';
import 'screens/plan_trip_page.dart';
import 'screens/trips_page.dart';
import 'services/access.dart';
import 'services/api_service.dart';
import 'services/local_fuel_store.dart';
import 'services/local_maintenance_store.dart';
import 'services/local_trip_store.dart';
import 'services/local_vehicle_store.dart';
import 'services/sync_service.dart';

const supportedCurrencies = ['UGX', 'USD', 'EUR', 'GBP', 'KES', 'TZS'];

void main() => runApp(const FuelMaintenanceApp());

class FuelMaintenanceApp extends StatelessWidget {
  const FuelMaintenanceApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Fuel and Maintenance',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0C5B55)),
          scaffoldBackgroundColor: const Color(0xFFF4F7F5),
          useMaterial3: true,
        ),
        home: const DashboardPage(),
      );
}

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  int _selectedIndex = 0;
  double _fuelPricePerLitre = 1.50;
  String _currency = 'UGX';
  String _units = 'metric';
  String _language = 'en';
  bool _notificationsEnabled = true;
  Map<String, dynamic> _alertSettings = {
    'low_fuel': true,
    'engine_overheating': true,
    'low_battery': true,
    'service_due': true,
    'fault_codes': true,
    'overspeed': true,
    'high_fuel_consumption': true,
  };
  Map<String, dynamic> _thresholds = {
    'low_fuel_percent': 20,
    'engine_temperature_c': 105,
    'overspeed_kmh': 100,
  };

  final AppDatabase _appDatabase = AppDatabase();
  late final LocalVehicleStore _vehicleStore = LocalVehicleStore(_appDatabase);
  late final LocalFuelStore _fuelStore = LocalFuelStore(_appDatabase);
  late final LocalTripStore _tripStore = LocalTripStore(_appDatabase);
  late final LocalMaintenanceStore _maintenanceStore =
      LocalMaintenanceStore(_appDatabase);

  List<Map<String, dynamic>> _workspaces = const [];
  String? _activeWorkspaceId;

  /// Rights for the workspace currently in use, from the server snapshot.
  ///
  /// Until that snapshot arrives this is `Access.unknown()`, which denies
  /// everything — we never assume a user may do something and take it back.
  Access _access = const Access.offlineLocal();

  final ApiService _api = ApiService();
  late final SyncService _sync = SyncService(_api);
  bool _syncing = false;
  bool _hasSession = false;
  String? _selectedVehicleId;
  Map<String, dynamic>? _dashboardSummary;
  List<Map<String, dynamic>> _dashboardReminders = const [];
  bool _dashboardLoading = false;
  String? _dashboardError;

  @override
  void initState() {
    super.initState();
    _restoreCachedSession();
    unawaited(_restoreCachedPreferences());
    _loadStores();
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncNow());
  }

  Future<void> _restoreCachedSession() async {
    try {
      final token = await _api.getToken();
      final snapshot = await _api.getCachedAccessSnapshot();
      if (snapshot != null) applyAccessSnapshot(snapshot);
      if (mounted) {
        setState(() {
          _hasSession = token != null && token.isNotEmpty;
          if (!_hasSession && snapshot == null) {
            _access = const Access.offlineLocal();
          }
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _hasSession = false;
          _access = const Access.offlineLocal();
        });
      }
    }
  }

  Future<void> _restoreCachedPreferences() async {
    try {
      final preferences = await _api.getCachedPreferences();
      if (preferences == null || !mounted) return;
      setState(() {
        _currency = (preferences['currency'] ?? _currency).toString();
        _units = (preferences['units'] ?? _units).toString();
        _language = (preferences['language'] ?? _language).toString();
        _notificationsEnabled = preferences['notifications_enabled'] != false;
        if (preferences['alert_settings'] is Map) {
          _alertSettings = Map<String, dynamic>.from(
            preferences['alert_settings'] as Map,
          );
        }
        if (preferences['thresholds'] is Map) {
          _thresholds = Map<String, dynamic>.from(
            preferences['thresholds'] as Map,
          );
        }
      });
    } catch (_) {
      // Preferences remain at their device defaults if secure storage is unavailable.
    }
  }

  @override
  void dispose() {
    _appDatabase.close();
    super.dispose();
  }

  Future<void> _loadStores() async {
    await _vehicleStore.load();
    await _fuelStore.load();
    await _tripStore.load();
    await _maintenanceStore.load();
    _selectedVehicleId ??=
        _vehicleStore.vehicles.isEmpty ? null : _vehicleStore.vehicles.first.id;
    if (mounted) setState(() {});
    await _loadDashboardOverview();
  }

  Future<void> _syncNow() async {
    if (_syncing) return;
    String? token;
    try {
      token = await _api.getToken();
    } catch (_) {
      return;
    }
    if (token == null || token.isEmpty || !mounted) return;
    setState(() => _syncing = true);
    try {
      await _sync.sync(
        onAccess: applyAccessSnapshot,
        vehicleStore: _vehicleStore,
        fuelStore: _fuelStore,
        tripStore: _tripStore,
        maintenanceStore: _maintenanceStore,
      );
      unawaited(_restoreRemotePreferences());
      final selectedIsRemote = _selectedVehicleId != null &&
          RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$')
              .hasMatch(_selectedVehicleId!);
      if (!selectedIsRemote) {
        final remoteVehicle = _vehicleStore.vehicles.where((vehicle) => RegExp(
                r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$')
            .hasMatch(vehicle.id));
        if (remoteVehicle.isNotEmpty) {
          _selectedVehicleId = remoteVehicle.first.id;
        }
      }
      unawaited(_loadDashboardOverview());
    } catch (_) {
      // Offline or auth missing: keep local data.
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  Future<void> _restoreRemotePreferences() async {
    try {
      final preferences = await _api.fetchPreferences();
      if (preferences == null || !mounted) return;
      unawaited(_api.cachePreferences(preferences));
      setState(() {
        _currency = (preferences['currency'] ?? _currency).toString();
        _units = (preferences['units'] ?? _units).toString();
        _language = (preferences['language'] ?? _language).toString();
        _notificationsEnabled = preferences['notifications_enabled'] != false;
        if (preferences['alert_settings'] is Map) {
          _alertSettings = Map<String, dynamic>.from(
            preferences['alert_settings'] as Map,
          );
        }
        if (preferences['thresholds'] is Map) {
          _thresholds = Map<String, dynamic>.from(
            preferences['thresholds'] as Map,
          );
        }
      });
    } catch (_) {
      // Keep local preferences while offline.
    }
  }

  Future<void> _loadDashboardOverview() async {
    final vehicleId = _selectedVehicleId;
    final isRemoteVehicle = vehicleId != null &&
        RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$')
            .hasMatch(vehicleId);
    if (!isRemoteVehicle || !_access.can(Permission.analyticsView)) {
      if (mounted) {
        setState(() {
          _dashboardSummary = null;
          _dashboardReminders = const [];
          _dashboardError = null;
        });
      }
      return;
    }
    if (mounted) setState(() => _dashboardLoading = true);
    try {
      final results = await Future.wait([
        _api.fetchDashboardSummary(vehicleId),
        _access.can(Permission.maintenanceView)
            ? _api.listMaintenanceReminders(vehicle: vehicleId)
            : Future.value(<Map<String, dynamic>>[]),
      ]);
      if (!mounted) return;
      final summary = results[0] as Map<String, dynamic>?;
      final reminders = results[1] as List<Map<String, dynamic>>;
      setState(() {
        _dashboardSummary = summary;
        _dashboardReminders = reminders
            .where((reminder) =>
                (reminder['computed_status'] ?? reminder['status']) !=
                'completed')
            .take(4)
            .toList();
        _dashboardError = summary == null
            ? 'Dashboard data is unavailable. Showing saved records.'
            : null;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _dashboardSummary = null;
          _dashboardReminders = const [];
          _dashboardError =
              'Dashboard data is unavailable. Showing saved records.';
        });
      }
    } finally {
      if (mounted) setState(() => _dashboardLoading = false);
    }
  }

  Future<void> _switchWorkspace(String id) async {
    if (id == _activeWorkspaceId) return;
    _api.setActiveWorkspace(id);
    _activeWorkspaceId = id;
    await _syncNow();
  }

  /// Applies the server's access snapshot. If it contains no workspaces,
  /// the last known rights are kept.
  void applyAccessSnapshot(Map<String, dynamic> snapshot) {
    unawaited(_api.cacheAccessSnapshot(snapshot));
    final workspaces = (snapshot['workspaces'] as List?)
            ?.whereType<Map<String, dynamic>>()
            .toList() ??
        const <Map<String, dynamic>>[];
    _workspaces = workspaces;
    _activeWorkspaceId = snapshot['active_workspace']?.toString();
    _api.setActiveWorkspace(_activeWorkspaceId);
    final activeEntry = workspaces.firstWhere(
      (w) =>
          w['workspace'] is Map &&
          (w['workspace'] as Map)['id']?.toString() == _activeWorkspaceId,
      orElse: () =>
          workspaces.isNotEmpty ? workspaces.first : <String, dynamic>{},
    );
    if (activeEntry.isNotEmpty) {
      final entry = Map<String, dynamic>.from(activeEntry);
      entry['is_superuser'] = snapshot['is_superuser'] == true;
      setState(() => _access = Access.fromSnapshot(entry));
    }
  }

  Future<void> _showAccountDialog() async {
    if (_hasSession) {
      await _api.setToken(null);
      _api.setActiveWorkspace(null);
      if (mounted) {
        setState(() {
          _hasSession = false;
          _workspaces = const [];
          _activeWorkspaceId = null;
          _access = const Access.offlineLocal();
          _dashboardSummary = null;
          _dashboardReminders = const [];
        });
      }
      return;
    }
    await showDialog<void>(
      context: context,
      builder: (context) => _AccountDialog(
        api: _api,
        onAuthenticated: () async {
          if (mounted) setState(() => _hasSession = true);
          await _syncNow();
        },
      ),
    );
  }

  Future<void> _showFuelPriceDialog() async {
    final alerts = Map<String, dynamic>.from(_alertSettings);
    final thresholds = Map<String, dynamic>.from(_thresholds);
    final controller = TextEditingController(
      text: _fuelPricePerLitre.toStringAsFixed(2),
    );
    final lowFuelController = TextEditingController(
      text: '${thresholds['low_fuel_percent'] ?? 20}',
    );
    final temperatureController = TextEditingController(
      text: '${thresholds['engine_temperature_c'] ?? 105}',
    );
    final overspeedController = TextEditingController(
      text: '${thresholds['overspeed_kmh'] ?? 100}',
    );
    var selectedCurrency = _currency;
    var selectedUnits = _units;
    var selectedLanguage = _language;
    var notificationsEnabled = _notificationsEnabled;
    showDialog<void>(
      context: context,
      builder: (context) => _OwnsControllers(
        controllers: [
          controller,
          lowFuelController,
          temperatureController,
          overspeedController,
        ],
        child: StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('Settings'),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      value: supportedCurrencies.contains(selectedCurrency)
                          ? selectedCurrency
                          : 'UGX',
                      decoration: const InputDecoration(labelText: 'Currency'),
                      items: supportedCurrencies
                          .map((currency) => DropdownMenuItem(
                                value: currency,
                                child: Text(currency),
                              ))
                          .toList(),
                      onChanged: (currency) {
                        if (currency != null) {
                          setDialogState(() => selectedCurrency = currency);
                        }
                      },
                    ),
                    DropdownButtonFormField<String>(
                      value: selectedUnits,
                      decoration: const InputDecoration(labelText: 'Units'),
                      items: const [
                        DropdownMenuItem(
                            value: 'metric', child: Text('Metric')),
                        DropdownMenuItem(
                            value: 'imperial', child: Text('Imperial')),
                      ],
                      onChanged: (units) {
                        if (units != null) {
                          setDialogState(() => selectedUnits = units);
                        }
                      },
                    ),
                    DropdownButtonFormField<String>(
                      value: selectedLanguage,
                      decoration: const InputDecoration(labelText: 'Language'),
                      items: const [
                        DropdownMenuItem(value: 'en', child: Text('English')),
                        DropdownMenuItem(value: 'sw', child: Text('Swahili')),
                      ],
                      onChanged: (language) {
                        if (language != null) {
                          setDialogState(() => selectedLanguage = language);
                        }
                      },
                    ),
                    TextField(
                      controller: controller,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Price per litre',
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Notifications'),
                      value: notificationsEnabled,
                      onChanged: (value) =>
                          setDialogState(() => notificationsEnabled = value),
                    ),
                    for (final entry in alerts.entries)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(_alertLabel(entry.key)),
                        value: entry.value == true,
                        onChanged: (value) =>
                            setDialogState(() => alerts[entry.key] = value),
                      ),
                    TextField(
                      controller: lowFuelController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Low fuel threshold (%)',
                      ),
                    ),
                    TextField(
                      controller: temperatureController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Engine temperature threshold (C)',
                      ),
                    ),
                    TextField(
                      controller: overspeedController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Overspeed threshold (km/h)',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () {
                  final price = double.tryParse(controller.text.trim());
                  final lowFuel = int.tryParse(lowFuelController.text.trim());
                  final temperature =
                      int.tryParse(temperatureController.text.trim());
                  final overspeed =
                      int.tryParse(overspeedController.text.trim());
                  if (price == null ||
                      price <= 0 ||
                      lowFuel == null ||
                      temperature == null ||
                      overspeed == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                          content: Text('Enter valid settings values.')),
                    );
                    return;
                  }
                  final patch = <String, dynamic>{
                    'currency': selectedCurrency,
                    'units': selectedUnits,
                    'language': selectedLanguage,
                    'notifications_enabled': notificationsEnabled,
                    'alert_settings': alerts,
                    'thresholds': {
                      'low_fuel_percent': lowFuel,
                      'engine_temperature_c': temperature,
                      'overspeed_kmh': overspeed,
                    },
                  };
                  unawaited(_api.cachePreferences(patch));
                  setState(() {
                    _fuelPricePerLitre = price;
                    _currency = selectedCurrency;
                    _units = selectedUnits;
                    _language = selectedLanguage;
                    _notificationsEnabled = notificationsEnabled;
                    _alertSettings = alerts;
                    _thresholds = patch['thresholds'] as Map<String, dynamic>;
                  });
                  Navigator.pop(context);
                  if (_hasSession) unawaited(_syncPreferences(patch));
                },
                child: const Text('Save'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _syncPreferences(Map<String, dynamic> patch) async {
    try {
      final saved = await _api.updatePreferences(patch);
      if (saved != null) {
        unawaited(_api.cachePreferences(saved));
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Saved on this device. Workspace settings could not be updated.'),
          ),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Saved on this device. Sync when online.')),
        );
      }
    }
  }

  String _alertLabel(String key) => switch (key) {
        'low_fuel' => 'Low fuel',
        'engine_overheating' => 'Engine overheating',
        'low_battery' => 'Low battery',
        'service_due' => 'Service due',
        'fault_codes' => 'Fault codes',
        'overspeed' => 'Overspeed',
        'high_fuel_consumption' => 'High fuel consumption',
        _ => key,
      };

  void _showAddVehicleDialog() {
    final controller = TextEditingController();
    VehiclePreset selectedPreset = vehiclePresets.first;
    showDialog<void>(
      context: context,
      builder: (context) => _OwnsControllers(
        controllers: [controller],
        child: AlertDialog(
          title: const Text('Add vehicle'),
          content: StatefulBuilder(
            builder: (context, setDialogState) => Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  width: double.maxFinite,
                  child: DropdownButtonFormField<VehiclePreset>(
                    isExpanded: true,
                    value: selectedPreset,
                    decoration:
                        const InputDecoration(labelText: 'Vehicle preset'),
                    items: vehiclePresets
                        .map((preset) => DropdownMenuItem(
                              value: preset,
                              child: Text(
                                '${preset.type.label}: ${preset.label}',
                                overflow: TextOverflow.ellipsis,
                              ),
                            ))
                        .toList(),
                    onChanged: (preset) {
                      if (preset != null) {
                        setDialogState(() => selectedPreset = preset);
                        controller.text = preset.label;
                      }
                    },
                  ),
                ),
                TextField(
                  controller: controller,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Vehicle name',
                    hintText: 'e.g. Ford Ranger',
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${selectedPreset.engine} • ${selectedPreset.fuelType} • ${selectedPreset.tankCapacityLitres.toStringAsFixed(0)} L tank',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                final name = controller.text.trim();
                if (name.isNotEmpty) {
                  await _vehicleStore.addVehicle(name, preset: selectedPreset);
                  if (!mounted || !context.mounted) return;
                  setState(() {});
                }
                Navigator.pop(context);
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddFuelDialog() {
    if (_vehicleStore.vehicles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add a vehicle first.')),
      );
      return;
    }
    final litres = TextEditingController();
    final cost = TextEditingController();
    final odometer = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (context) => _OwnsControllers(
        controllers: [litres, cost, odometer],
        child: AlertDialog(
          title: const Text('Log fuel purchase'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: litres,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Litres')),
            TextField(
                controller: cost,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Cost')),
            TextField(
                controller: odometer,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Odometer')),
          ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                final litresValue = double.tryParse(litres.text);
                final costValue = double.tryParse(cost.text);
                final odometerValue = double.tryParse(odometer.text);
                if (litresValue != null &&
                    litresValue > 0 &&
                    costValue != null &&
                    costValue >= 0 &&
                    odometerValue != null &&
                    odometerValue >= 0) {
                  await _fuelStore.addRecord(
                      vehicleId:
                          _selectedVehicleId ?? _vehicleStore.vehicles.first.id,
                      litres: litresValue,
                      cost: costValue,
                      odometer: odometerValue);
                  if (!mounted || !context.mounted) return;
                  setState(() {});
                  Navigator.pop(context);
                }
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      _DashboardContent(
        vehicleCount: _vehicleStore.vehicles.length,
        fuelCount: _fuelStore.records
            .where((record) => record.vehicleId == _selectedVehicleId)
            .length,
        totalFuelCost: FuelRecord.totalCost(_fuelStore.records
            .where((record) => record.vehicleId == _selectedVehicleId)),
        averageFuelCostPerLitre: FuelRecord.averageCostPerLitre(_fuelStore
            .records
            .where((record) => record.vehicleId == _selectedVehicleId)),
        currency: _currency,
        vehicles: _vehicleStore.vehicles,
        selectedVehicleId: _selectedVehicleId,
        onVehicleSelected: (id) {
          setState(() => _selectedVehicleId = id);
          _loadDashboardOverview();
        },
        summary: _dashboardSummary,
        reminders: _dashboardReminders,
        loading: _dashboardLoading,
        error: _dashboardError,
      ),
      _VehiclesContent(
        vehicles: _vehicleStore.vehicles,
        fuelPricePerLitre: _fuelPricePerLitre,
        currency: _currency,
        access: _access,
        onAdd: _access.canAddVehicle ? _showAddVehicleDialog : null,
      ),
      _FuelContent(
        records: _fuelStore.records,
        currency: _currency,
        access: _access,
        onAdd: _access.canLogFuel ? _showAddFuelDialog : null,
      ),
      PlanTripPage(api: _api),
      TripsPage(
        store: _tripStore,
        vehicles: _vehicleStore.vehicles,
        access: _access,
        onChanged: () => setState(() {}),
      ),
      MaintenancePage(
        store: _maintenanceStore,
        vehicles: _vehicleStore.vehicles,
        vehicleId: _selectedVehicleId,
        api: _api,
        access: _access,
        onChanged: () => setState(() {}),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Fuel and Maintenance'),
        actions: [
          if (_workspaces.length > 1)
            PopupMenuButton<String>(
              tooltip: 'Workspace',
              icon: const Icon(Icons.workspaces_outlined),
              onSelected: _switchWorkspace,
              itemBuilder: (context) => _workspaces.map((w) {
                final ws = (w['workspace'] as Map?) ?? {};
                final id = ws['id']?.toString() ?? '';
                final name = ws['name']?.toString() ?? 'Workspace';
                return PopupMenuItem<String>(
                  value: id,
                  child: Text(name),
                );
              }).toList(),
            ),
          IconButton(
              tooltip: 'Sync',
              onPressed: _syncing ? null : _syncNow,
              icon: _syncing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.sync_outlined)),
          IconButton(
            tooltip: _hasSession ? 'Sign out' : 'Sign in',
            onPressed: _showAccountDialog,
            icon: Icon(
                _hasSession ? Icons.logout_outlined : Icons.login_outlined),
          ),
          IconButton(
              tooltip: 'Settings',
              onPressed: _showFuelPriceDialog,
              icon: const Icon(Icons.settings_outlined))
        ],
      ),
      body: SafeArea(child: pages[_selectedIndex]),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.dashboard_outlined),
              selectedIcon: Icon(Icons.dashboard),
              label: 'Overview'),
          NavigationDestination(
              icon: Icon(Icons.directions_car_outlined),
              selectedIcon: Icon(Icons.directions_car),
              label: 'Vehicles'),
          NavigationDestination(
              icon: Icon(Icons.local_gas_station_outlined),
              selectedIcon: Icon(Icons.local_gas_station),
              label: 'Fuel'),
          NavigationDestination(
              icon: Icon(Icons.route_outlined),
              selectedIcon: Icon(Icons.route),
              label: 'Plan trip'),
          NavigationDestination(
              icon: Icon(Icons.alt_route_outlined),
              selectedIcon: Icon(Icons.alt_route),
              label: 'Trips'),
          NavigationDestination(
              icon: Icon(Icons.build_outlined),
              selectedIcon: Icon(Icons.build),
              label: 'Maintenance'),
        ],
      ),
      floatingActionButton: _selectedIndex == 1
          ? (_access.canAddVehicle
              ? FloatingActionButton.extended(
                  onPressed: _showAddVehicleDialog,
                  icon: const Icon(Icons.add),
                  label: const Text('Vehicle'))
              : null)
          : _selectedIndex == 2
              ? (_access.canLogFuel
                  ? FloatingActionButton.extended(
                      onPressed: _showAddFuelDialog,
                      icon: const Icon(Icons.add),
                      label: const Text('Fuel'))
                  : null)
              : null,
    );
  }
}

/// Disposes controllers when the dialog is really unmounted (after its exit
/// animation), not when showDialog's future completes.
class _OwnsControllers extends StatefulWidget {
  const _OwnsControllers({required this.controllers, required this.child});
  final List<TextEditingController> controllers;
  final Widget child;

  @override
  State<_OwnsControllers> createState() => _OwnsControllersState();
}

class _OwnsControllersState extends State<_OwnsControllers> {
  @override
  void dispose() {
    for (final c in widget.controllers) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _AccountDialog extends StatefulWidget {
  const _AccountDialog({required this.api, required this.onAuthenticated});

  final ApiService api;
  final Future<void> Function() onAuthenticated;

  @override
  State<_AccountDialog> createState() => _AccountDialogState();
}

class _AccountDialogState extends State<_AccountDialog> {
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _registering = false;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _email.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final username = _username.text.trim();
    final email = _email.text.trim();
    final password = _password.text;
    if (username.isEmpty || password.isEmpty) {
      setState(() => _error = 'Enter your username and password.');
      return;
    }
    if (_registering &&
        (email.isEmpty ||
            password.length < 8 ||
            password != _confirmation.text)) {
      setState(() => _error =
          'Enter an email, use at least 8 password characters, and confirm the password.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      if (_registering) {
        final registered = await widget.api.register(username, email, password);
        if (!registered) {
          throw Exception(
              'Account creation failed. Check your details and try again.');
        }
      }
      final result = await widget.api.login(username, password);
      if (result == null) {
        throw Exception('Sign in failed. Check your username and password.');
      }
      if (!mounted) return;
      Navigator.pop(context);
      await widget.onAuthenticated();
    } catch (error) {
      if (mounted) {
        setState(
            () => _error = error.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(_registering ? 'Create account' : 'Sign in'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: _username,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Username'),
              ),
              if (_registering)
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(labelText: 'Email'),
                ),
              TextField(
                controller: _password,
                obscureText: true,
                textInputAction:
                    _registering ? TextInputAction.next : TextInputAction.done,
                decoration: const InputDecoration(labelText: 'Password'),
                onSubmitted: (_) => _registering ? null : _submit(),
              ),
              if (_registering)
                TextField(
                  controller: _confirmation,
                  obscureText: true,
                  decoration:
                      const InputDecoration(labelText: 'Confirm password'),
                  onSubmitted: (_) => _submit(),
                ),
              if (_error != null) ...[
                const SizedBox(height: 8),
                Text(_error!,
                    style:
                        TextStyle(color: Theme.of(context).colorScheme.error)),
              ],
              TextButton(
                onPressed: _submitting
                    ? null
                    : () => setState(() {
                          _registering = !_registering;
                          _error = null;
                        }),
                child: Text(_registering
                    ? 'Already have an account? Sign in'
                    : 'Create an account'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _submitting ? null : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _submitting ? null : _submit,
            child: _submitting
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : Text(_registering ? 'Create account' : 'Sign in'),
          ),
        ],
      );
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent(
      {required this.vehicleCount,
      required this.fuelCount,
      required this.totalFuelCost,
      required this.averageFuelCostPerLitre,
      required this.currency,
      required this.vehicles,
      required this.selectedVehicleId,
      required this.onVehicleSelected,
      required this.summary,
      required this.reminders,
      required this.loading,
      required this.error});

  final int vehicleCount;
  final int fuelCount;
  final double totalFuelCost;
  final double averageFuelCostPerLitre;
  final String currency;
  final List<Vehicle> vehicles;
  final String? selectedVehicleId;
  final ValueChanged<String?> onVehicleSelected;
  final Map<String, dynamic>? summary;
  final List<Map<String, dynamic>> reminders;
  final bool loading;
  final String? error;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Good morning',
              style: Theme.of(context)
                  .textTheme
                  .headlineMedium
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text('Your vehicle costs at a glance',
              style: Theme.of(context).textTheme.bodyLarge),
          if (vehicles.isNotEmpty) ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              isExpanded: true,
              value: vehicles.any((v) => v.id == selectedVehicleId)
                  ? selectedVehicleId
                  : vehicles.first.id,
              decoration: const InputDecoration(labelText: 'Vehicle'),
              items: vehicles
                  .map((vehicle) => DropdownMenuItem(
                        value: vehicle.id,
                        child:
                            Text(vehicle.name, overflow: TextOverflow.ellipsis),
                      ))
                  .toList(),
              onChanged: onVehicleSelected,
            ),
          ],
          if (error != null) ...[
            const SizedBox(height: 8),
            Text(error!, style: Theme.of(context).textTheme.bodySmall),
          ],
          const SizedBox(height: 20),
          Card(
            color: Theme.of(context).colorScheme.primary,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(children: [
                const Icon(Icons.insights, color: Colors.white, size: 34),
                const SizedBox(width: 16),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text(
                          '$vehicleCount vehicle${vehicleCount == 1 ? '' : 's'} tracked',
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold)),
                      const SizedBox(height: 4),
                      Text(
                          loading
                              ? 'Refreshing vehicle summary…'
                              : fuelCount == 0
                                  ? 'Add your first fuel record to start seeing trends.'
                                  : '$fuelCount fuel record${fuelCount == 1 ? '' : 's'} stored offline.',
                          style: const TextStyle(color: Colors.white70)),
                    ])),
              ]),
            ),
          ),
          const SizedBox(height: 20),
          Row(children: [
            Expanded(
              child: _MetricCard(
                label: summary == null
                    ? 'Recorded fuel cost'
                    : 'Fuel cost this month',
                value:
                    '$currency ${_summaryNumber(summary?['fuel']?['this_month_cost'], totalFuelCost).toStringAsFixed(2)}',
                icon: Icons.payments_outlined,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MetricCard(
                label: 'Average cost/litre',
                value: averageFuelCostPerLitre == 0
                    ? '--'
                    : '$currency ${averageFuelCostPerLitre.toStringAsFixed(2)}',
                icon: Icons.speed_outlined,
              ),
            ),
          ]),
          if (summary != null) ...[
            const SizedBox(height: 12),
            Row(children: [
              Expanded(
                child: _MetricCard(
                  label: 'Trips this month',
                  value: '${summary?['trips']?['month_count'] ?? 0}',
                  icon: Icons.route_outlined,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _MetricCard(
                  label: 'Maintenance this month',
                  value:
                      '$currency ${_summaryNumber(summary?['maintenance']?['this_month_cost'], 0).toStringAsFixed(2)}',
                  icon: Icons.build_outlined,
                ),
              ),
            ]),
          ],
          const SizedBox(height: 24),
          Text('Next actions',
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          const ListTile(
              leading: Icon(Icons.local_gas_station_outlined),
              title: Text('Log a fuel purchase'),
              subtitle: Text('Keep your consumption history accurate.')),
          if (reminders.isEmpty)
            const ListTile(
                leading: Icon(Icons.event_note_outlined),
                title: Text('Schedule maintenance'),
                subtitle: Text('No open reminders for this vehicle.'))
          else
            for (final reminder in reminders)
              ListTile(
                leading: const Icon(Icons.event_note_outlined),
                title: Text((reminder['service_type'] ?? 'Service reminder')
                    .toString()),
                subtitle: Text(_reminderSummary(reminder)),
              ),
        ],
      );
}

double _summaryNumber(dynamic value, double fallback) =>
    double.tryParse('$value') ?? fallback;

String _reminderSummary(Map<String, dynamic> reminder) {
  final status =
      (reminder['computed_status'] ?? reminder['status'] ?? 'upcoming')
          .toString();
  final remainingKm = reminder['km_remaining'];
  if (remainingKm != null) return '$status • $remainingKm km remaining';
  final dueDate = reminder['due_date'];
  return dueDate == null ? status : '$status • due $dueDate';
}

class _FuelContent extends StatelessWidget {
  const _FuelContent({
    required this.records,
    required this.currency,
    required this.access,
    this.onAdd,
  });
  final List<FuelRecord> records;
  final String currency;
  final Access access;

  /// Null when this user's role lacks `fuel.add` — the button is not rendered
  /// at all rather than shown and disabled.
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Fuel records',
              style: Theme.of(context)
                  .textTheme
                  .headlineMedium
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(records.isEmpty
              ? 'No fuel purchases recorded yet.'
              : '${records.length} purchase${records.length == 1 ? '' : 's'} stored locally.'),
          const SizedBox(height: 16),
          ...records.reversed.map(
            (record) => Card(
              child: ListTile(
                leading: const CircleAvatar(
                  child: Icon(Icons.local_gas_station_outlined),
                ),
                title: Text(
                  '${record.litres.toStringAsFixed(1)} L • $currency ${record.cost.toStringAsFixed(2)}',
                ),
                subtitle: Text(
                  'Odometer: ${record.odometer.toStringAsFixed(0)} km • '
                  '$currency ${record.costPerLitre.toStringAsFixed(2)} per litre',
                ),
              ),
            ),
          ),
          if (records.isNotEmpty) const SizedBox(height: 8),
          if (onAdd != null)
            OutlinedButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add),
                label: const Text('Log a fuel purchase'))
          else
            const _ReadOnlyMessage(
              message: 'Your role can view fuel records but not log new ones.',
            ),
        ],
      );
}

class _MetricCard extends StatelessWidget {
  const _MetricCard(
      {required this.label, required this.value, required this.icon});
  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 12),
            Text(value,
                style: Theme.of(context)
                    .textTheme
                    .headlineSmall
                    ?.copyWith(fontWeight: FontWeight.bold)),
            Text(label),
          ]),
        ),
      );
}

class _VehiclesContent extends StatelessWidget {
  const _VehiclesContent({
    required this.vehicles,
    required this.fuelPricePerLitre,
    required this.currency,
    required this.access,
    this.onAdd,
  });
  final List<Vehicle> vehicles;
  final double fuelPricePerLitre;
  final String currency;
  final Access access;

  /// Null when this user's role lacks `vehicles.add`.
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text('Vehicles',
              style: Theme.of(context)
                  .textTheme
                  .headlineMedium
                  ?.copyWith(fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          const Text('Your locally available vehicle records.'),
          const SizedBox(height: 16),
          ...vehicles.map((vehicle) => Card(
                child: ListTile(
                  leading: CircleAvatar(
                    child: Icon(_vehicleIcon(vehicle.type)),
                  ),
                  title: Text(vehicle.name),
                  subtitle: Text(
                    '${vehicle.type.label} • ${vehicle.engine}\n'
                    '${vehicle.specificationSummary}\n'
                    'Estimated range: ${vehicle.estimatedRangeKm.toStringAsFixed(0)} km '
                    '• Full tank: $currency ${vehicle.fullTankCost(fuelPricePerLitre).toStringAsFixed(2)}',
                  ),
                  isThreeLine: true,
                  trailing: const Icon(Icons.chevron_right),
                ),
              )),
          const SizedBox(height: 12),
          if (onAdd != null)
            OutlinedButton.icon(
                onPressed: onAdd,
                icon: const Icon(Icons.add),
                label: const Text('Add another vehicle'))
          else
            const _ReadOnlyMessage(
              message: 'Your role can view vehicles but not add new ones.',
            ),
        ],
      );
}

/// Shown in place of an add button when the role lacks the permission, so the
/// absence of a button reads as a rule rather than a bug.
class _ReadOnlyMessage extends StatelessWidget {
  const _ReadOnlyMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(Icons.lock_outline,
                size: 16, color: Theme.of(context).colorScheme.outline),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.outline,
                    ),
              ),
            ),
          ],
        ),
      );
}

IconData _vehicleIcon(VehicleType type) => switch (type) {
      VehicleType.motorcycle => Icons.two_wheeler,
      VehicleType.bus => Icons.directions_bus_outlined,
      VehicleType.truck || VehicleType.pickup => Icons.local_shipping_outlined,
      VehicleType.van => Icons.airport_shuttle_outlined,
      _ => Icons.directions_car_outlined,
    };
