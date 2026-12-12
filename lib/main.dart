import 'dart:async';

import 'package:flutter/material.dart';

import 'core/app_theme.dart';
import 'database/app_database.dart' show AppDatabase;
import 'models/fuel_record.dart';
import 'models/maintenance_record.dart';
import 'models/trip.dart';
import 'models/vehicle.dart';
import 'screens/maintenance_page.dart';
import 'screens/plan_trip_page.dart';
import 'screens/telemetry_page.dart';
import 'screens/trips_page.dart';
import 'services/access.dart';
import 'services/api_service.dart';
import 'services/local_fuel_store.dart';
import 'services/local_gps_store.dart';
import 'services/local_maintenance_store.dart';
import 'services/local_trip_store.dart';
import 'services/local_vehicle_store.dart';
import 'services/sync_service.dart';

const supportedCurrencies = ['UGX', 'USD', 'EUR', 'GBP', 'KES', 'TZS'];

String _timeBasedGreeting(DateTime localTime) {
  if (localTime.hour < 12) return 'Good morning';
  if (localTime.hour < 17) return 'Good afternoon';
  return 'Good evening';
}

String? _displayName(Map<String, dynamic>? profile) {
  if (profile == null) return null;
  final name = [profile['first_name'], profile['last_name']]
      .map((part) => part?.toString().trim() ?? '')
      .where((part) => part.isNotEmpty)
      .join(' ');
  if (name.isNotEmpty) return name;
  final username = profile['username']?.toString().trim();
  return username == null || username.isEmpty ? null : username;
}

void main() => runApp(const FuelMaintenanceApp());

class FuelMaintenanceApp extends StatelessWidget {
  const FuelMaintenanceApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Fuel and Maintenance',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.system,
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
  late final LocalGpsStore _gpsStore = LocalGpsStore(_appDatabase);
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
  String? _userName;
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
      final cachedUser = await _api.getCachedUserProfile();
      if (snapshot != null) applyAccessSnapshot(snapshot);
      if (mounted) {
        setState(() {
          _hasSession = token != null && token.isNotEmpty;
          _userName = _hasSession ? _displayName(cachedUser) : null;
          if (!_hasSession && snapshot == null) {
            _access = const Access.offlineLocal();
          }
        });
      }
      if (token != null && token.isNotEmpty) {
        unawaited(_restoreRemoteUserProfile());
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _hasSession = false;
          _userName = null;
          _access = const Access.offlineLocal();
        });
      }
    }
  }

  Future<void> _restoreRemoteUserProfile() async {
    try {
      final profile = await _api.fetchUserProfile();
      if (profile == null) return;
      await _api.cacheUserProfile(profile);
      if (mounted && _hasSession) {
        setState(() => _userName = _displayName(profile));
      }
    } catch (_) {
      // Keep the cached profile when the account endpoint is unavailable.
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
    final activeVehicles = _vehicleStore.vehicles.where((v) => v.isActive);
    if (!_vehicleStore.vehicles.any(
        (vehicle) => vehicle.id == _selectedVehicleId && vehicle.isActive)) {
      _selectedVehicleId = activeVehicles.firstOrNull?.id;
    }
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
        gpsStore: _gpsStore,
        maintenanceStore: _maintenanceStore,
      );
      unawaited(_restoreRemotePreferences());
      final selectedIsActive = _vehicleStore.vehicles.any(
          (vehicle) => vehicle.id == _selectedVehicleId && vehicle.isActive);
      if (!selectedIsActive) {
        _selectedVehicleId = _vehicleStore.vehicles
            .where((vehicle) => vehicle.isActive)
            .firstOrNull
            ?.id;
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

  void _showMoreDestinations() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text('More'),
              titleTextStyle: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            ListTile(
              leading: const Icon(Icons.build_outlined),
              title: const Text('Maintenance'),
              selected: _selectedIndex == 4,
              onTap: () {
                Navigator.pop(sheetContext);
                setState(() => _selectedIndex = 4);
              },
            ),
            ListTile(
              leading: const Icon(Icons.route_outlined),
              title: const Text('Plan trip'),
              selected: _selectedIndex == 5,
              onTap: () {
                Navigator.pop(sheetContext);
                setState(() => _selectedIndex = 5);
              },
            ),
            ListTile(
              leading: const Icon(Icons.sensors_outlined),
              title: const Text('Telemetry'),
              selected: _selectedIndex == 6,
              onTap: () {
                Navigator.pop(sheetContext);
                setState(() => _selectedIndex = 6);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavDestination({
    required int pageIndex,
    required String label,
    required IconData icon,
  }) {
    final selected = _selectedIndex == pageIndex;
    final colors = Theme.of(context).colorScheme;
    final foreground = selected ? colors.primary : colors.onSurfaceVariant;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          onTap: () => setState(() => _selectedIndex = pageIndex),
          child: SizedBox(
            height: 72,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: foreground, size: 24),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: foreground,
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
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
          _userName = null;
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
        onAuthenticated: (profile) async {
          await _api.cacheUserProfile(profile);
          if (mounted) {
            setState(() {
              _hasSession = true;
              _userName = _displayName(profile);
            });
          }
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
    Timer? searchDebounce;
    var selectedType = 'all';
    var searchQuery = '';
    VehiclePreset? selectedPreset = vehiclePresets.first;
    var presets = List<VehiclePreset>.from(vehiclePresets);
    var page = 1;
    var hasMore = true;
    var loading = false;
    var requestStarted = false;
    var dialogOpen = true;
    var requestGeneration = 0;

    List<VehiclePreset> filterLocalPresets() {
      final query = searchQuery.trim().toLowerCase();
      return vehiclePresets.where((preset) {
        final matchesType =
            selectedType == 'all' || preset.type.name == selectedType;
        final text =
            '${preset.manufacturer} ${preset.model} ${preset.year} ${preset.engine}'
                .toLowerCase();
        return matchesType && (query.isEmpty || text.contains(query));
      }).toList();
    }

    String? categoryForSelectedType() => switch (selectedType) {
          'car' || 'suv' || 'van' => 'car',
          'truck' || 'pickup' => 'truck',
          'motorcycle' => 'bike',
          'bus' => 'bus',
          'utility' => 'other',
          _ => null,
        };

    Future<void> loadPresets(
      StateSetter setDialogState, {
      bool reset = true,
    }) async {
      final generation = ++requestGeneration;
      final requestedPage = reset ? 1 : page + 1;
      final localPresets = filterLocalPresets();
      setDialogState(() {
        loading = true;
        if (reset) {
          presets = localPresets;
          selectedPreset = presets.isEmpty ? null : presets.first;
        }
      });
      try {
        final rows = await _api.listVehiclePresets(
          category: categoryForSelectedType(),
          search: searchQuery,
          page: requestedPage,
        );
        if (!dialogOpen || generation != requestGeneration) return;
        final remotePresets = rows
            .map(VehiclePreset.fromJson)
            .where((preset) =>
                selectedType == 'all' || preset.type.name == selectedType)
            .toList();
        final pagePresets =
            remotePresets.isEmpty && reset ? localPresets : remotePresets;
        final existingIds =
            reset ? <String>{} : presets.map((preset) => preset.id).toSet();
        final nextPresets = reset
            ? pagePresets
            : [
                ...presets,
                ...pagePresets
                    .where((preset) => !existingIds.contains(preset.id)),
              ];
        setDialogState(() {
          presets = nextPresets;
          if (selectedPreset == null ||
              !presets.any((preset) => preset.id == selectedPreset!.id)) {
            selectedPreset = presets.isEmpty ? null : presets.first;
          }
          page = requestedPage;
          hasMore = rows.length >= 20;
        });
      } catch (_) {
        if (!dialogOpen || generation != requestGeneration) return;
        setDialogState(() {
          presets = reset ? localPresets : presets;
          if (selectedPreset == null ||
              !presets.any((preset) => preset.id == selectedPreset!.id)) {
            selectedPreset = presets.isEmpty ? null : presets.first;
          }
          hasMore = false;
        });
      } finally {
        if (dialogOpen && generation == requestGeneration) {
          setDialogState(() => loading = false);
        }
      }
    }

    showDialog<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          if (!requestStarted) {
            requestStarted = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (dialogOpen) loadPresets(setDialogState);
            });
          }
          return AlertDialog(
            title: const Text('Add vehicle'),
            content: SizedBox(
              width: 440,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: double.maxFinite,
                      child: DropdownButtonFormField<String>(
                        isExpanded: true,
                        value: selectedType,
                        decoration:
                            const InputDecoration(labelText: 'Vehicle type'),
                        items: [
                          const DropdownMenuItem(
                            value: 'all',
                            child: Text('All types'),
                          ),
                          ...VehicleType.values.map((type) => DropdownMenuItem(
                                value: type.name,
                                child: Text(type.label),
                              )),
                        ],
                        onChanged: (type) {
                          if (type != null) {
                            setDialogState(() => selectedType = type);
                            loadPresets(setDialogState);
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      decoration: const InputDecoration(
                        labelText: 'Search presets',
                        prefixIcon: Icon(Icons.search),
                      ),
                      onChanged: (value) {
                        searchQuery = value;
                        searchDebounce?.cancel();
                        searchDebounce = Timer(
                          const Duration(milliseconds: 350),
                          () => loadPresets(setDialogState),
                        );
                      },
                    ),
                    const SizedBox(height: 8),
                    DropdownButtonFormField<VehiclePreset>(
                      isExpanded: true,
                      value: presets
                              .any((preset) => preset.id == selectedPreset?.id)
                          ? selectedPreset
                          : null,
                      decoration: InputDecoration(
                        labelText: 'Vehicle preset',
                        helperText: '${presets.length} loaded',
                      ),
                      items: presets
                          .map((preset) => DropdownMenuItem(
                                value: preset,
                                child: Text(
                                  '${preset.label} · ${preset.type.label}',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ))
                          .toList(),
                      onChanged: (preset) =>
                          setDialogState(() => selectedPreset = preset),
                    ),
                    if (loading) ...[
                      const SizedBox(height: 8),
                      const Text('Loading presets…'),
                    ],
                    if (presets.isEmpty && !loading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                            'No presets match. Try another type or search.'),
                      ),
                    if (selectedPreset != null) ...[
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          '${selectedPreset!.engine} • ${selectedPreset!.fuelType} • '
                          '${selectedPreset!.tankCapacityLitres.toStringAsFixed(0)} L tank',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ],
                    if (hasMore && presets.isNotEmpty)
                      TextButton.icon(
                        onPressed: loading
                            ? null
                            : () => loadPresets(setDialogState, reset: false),
                        icon: const Icon(Icons.expand_more),
                        label: const Text('Load more presets'),
                      ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel')),
              TextButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    _showVehicleEditorDialog();
                  });
                },
                icon: const Icon(Icons.edit_note_outlined),
                label: const Text('Custom vehicle'),
              ),
              FilledButton(
                onPressed: selectedPreset == null
                    ? null
                    : () async {
                        final preset = selectedPreset;
                        if (preset == null) return;
                        await _vehicleStore.addVehicle(preset: preset);
                        if (!mounted) return;
                        setState(() {});
                        Navigator.of(this.context).pop();
                      },
                child: const Text('Add vehicle'),
              ),
            ],
          );
        },
      ),
    ).whenComplete(() {
      dialogOpen = false;
      searchDebounce?.cancel();
    });
  }

  void _showVehicleEditorDialog({Vehicle? vehicle}) {
    showDialog<void>(
      context: context,
      builder: (context) => _VehicleEditorDialog(
        vehicle: vehicle,
        onSave: (updated) => _saveVehicle(updated, original: vehicle),
      ),
    );
  }

  Future<void> _saveVehicle(Vehicle vehicle, {Vehicle? original}) async {
    await _vehicleStore.upsertVehicle(vehicle);
    String? notice;
    final isRemoteVehicle = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    ).hasMatch(vehicle.id);
    if (original != null && _hasSession && isRemoteVehicle) {
      try {
        final response = await _api.updateVehicle(vehicle.id, {
          'name': vehicle.name,
          'make': vehicle.manufacturer,
          'model': vehicle.model,
          'year': vehicle.year,
          'body_type': switch (vehicle.type) {
            VehicleType.car => 'sedan',
            VehicleType.suv => 'suv',
            VehicleType.pickup => 'pickup',
            VehicleType.van => 'van',
            VehicleType.bus => 'bus',
            VehicleType.truck ||
            VehicleType.motorcycle ||
            VehicleType.utility =>
              'other',
          },
          'fuel_type': vehicle.fuelType.toLowerCase(),
          'tank_capacity_liters': vehicle.tankCapacityLitres,
          'combined_fuel_consumption_l_100km': vehicle.referenceConsumption,
          'seats': vehicle.seatingCapacity,
          'gross_weight_kg': vehicle.payloadCapacityKg,
        });
        if (response == null) {
          notice = 'Saved on this device. Server update was not accepted.';
        }
      } catch (_) {
        notice = 'Saved on this device. Sync when online.';
      }
    }
    if (!mounted) return;
    setState(() {});
    if (notice != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(notice)));
    }
  }

  Future<void> _setVehicleActive(Vehicle vehicle, bool isActive) async {
    final canChangeLifecycle = isActive
        ? _access.can(Permission.edit) || _access.can(Permission.delete)
        : _access.can(Permission.delete);
    if (!canChangeLifecycle) return;
    final isRemoteVehicle = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    ).hasMatch(vehicle.id);
    try {
      if (isRemoteVehicle) {
        if (!_hasSession) {
          throw Exception('Sign in to change this workspace vehicle.');
        }
        final updated = isActive
            ? await _api.reactivateVehicle(vehicle.id)
            : await _api.deactivateVehicle(vehicle.id);
        if (!updated) {
          throw Exception('The server did not update this vehicle.');
        }
      }
      await _vehicleStore.setVehicleActive(vehicle.id, isActive);
      if (_selectedVehicleId == vehicle.id && !isActive) {
        _selectedVehicleId = _vehicleStore.vehicles
            .where((item) => item.isActive)
            .firstOrNull
            ?.id;
      } else if (_selectedVehicleId == null && isActive) {
        _selectedVehicleId = vehicle.id;
      }
      if (mounted) {
        setState(() {});
        unawaited(_loadDashboardOverview());
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isActive
                ? 'Vehicle reactivated. Existing logs were preserved.'
                : 'Vehicle deactivated. Existing logs were preserved.'),
          ),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  Future<void> _confirmVehicleDeactivation(Vehicle vehicle) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Deactivate vehicle?'),
        content: Text(
          '${vehicle.name} will be removed from active vehicle lists. Fuel, trip, and maintenance logs will be kept, and you can reactivate it later.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Deactivate'),
          ),
        ],
      ),
    );
    if (confirmed == true) await _setVehicleActive(vehicle, false);
  }

  Future<void> _confirmPermanentVehicleDelete(Vehicle vehicle) async {
    final identifier = vehicle.name.trim().isNotEmpty
        ? vehicle.name.trim()
        : '${vehicle.manufacturer} ${vehicle.model}';
    final controller = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => _OwnsControllers(
        controllers: [controller],
        child: StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('Permanently delete vehicle?'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'This permanently deletes the vehicle and all attached fuel logs, trips, maintenance records, and reminders. This cannot be undone.',
                  ),
                  const SizedBox(height: 12),
                  Text('Type "$identifier" to confirm.'),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    // Rebuild so the Delete button enables as the name matches.
                    onChanged: (_) => setDialogState(() {}),
                    decoration:
                        const InputDecoration(labelText: 'Vehicle name'),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: Theme.of(context).colorScheme.error,
                ),
                onPressed: controller.text.trim().toLowerCase() ==
                        identifier.toLowerCase()
                    ? () => Navigator.pop(context, true)
                    : null,
                child: const Text('Delete all data'),
              ),
            ],
          ),
        ),
      ),
    );
    // Read before any frame runs; _OwnsControllers disposes the controller
    // after the dialog's exit animation.
    final confirmation = controller.text.trim();
    if (confirmed != true) return;
    final isRemoteVehicle = RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    ).hasMatch(vehicle.id);
    try {
      if (isRemoteVehicle) {
        if (!_hasSession) {
          throw Exception(
              'Sign in to permanently delete this workspace vehicle.');
        }
        final deleted = await _api.permanentlyDeleteVehicle(
          vehicle.id,
          confirmation,
        );
        if (!deleted) {
          throw Exception('The server did not delete this vehicle.');
        }
      }
      await _vehicleStore.permanentlyDeleteVehicle(vehicle.id);
      await _fuelStore.load();
      await _tripStore.load();
      await _maintenanceStore.load();
      if (_selectedVehicleId == vehicle.id) {
        _selectedVehicleId = _vehicleStore.vehicles
            .where((item) => item.isActive)
            .firstOrNull
            ?.id;
      }
      if (mounted) {
        setState(() {});
        unawaited(_loadDashboardOverview());
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Vehicle and attached data were deleted.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text(error.toString().replaceFirst('Exception: ', ''))),
        );
      }
    }
  }

  void _showAddFuelDialog() {
    final vehicles =
        _vehicleStore.vehicles.where((vehicle) => vehicle.isActive).toList();
    if (vehicles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add a vehicle first.')),
      );
      return;
    }
    var selectedVehicleId =
        vehicles.any((vehicle) => vehicle.id == _selectedVehicleId)
            ? _selectedVehicleId
            : vehicles.first.id;
    final litres = TextEditingController();
    final cost = TextEditingController();
    final odometer = TextEditingController();
    showDialog<void>(
      context: context,
      builder: (context) => _OwnsControllers(
        controllers: [litres, cost, odometer],
        child: StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            title: const Text('Log fuel purchase'),
            content: Column(mainAxisSize: MainAxisSize.min, children: [
              DropdownButtonFormField<String>(
                value: selectedVehicleId,
                isExpanded: true,
                items: vehicles
                    .map((vehicle) => DropdownMenuItem(
                          value: vehicle.id,
                          child: Text(vehicle.name),
                        ))
                    .toList(),
                onChanged: (id) => setDialogState(() => selectedVehicleId = id),
                decoration: const InputDecoration(labelText: 'Vehicle'),
              ),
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
                onPressed: selectedVehicleId == null
                    ? null
                    : () async {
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
                            vehicleId: selectedVehicleId!,
                            litres: litresValue,
                            cost: costValue,
                            odometer: odometerValue,
                          );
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
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeVehicles =
        _vehicleStore.vehicles.where((vehicle) => vehicle.isActive).toList();
    final pages = [
      // 0: Overview (Dashboard)
      _DashboardContent(
        vehicleCount: activeVehicles.length,
        fuelCount: _fuelStore.records
            .where((record) => record.vehicleId == _selectedVehicleId)
            .length,
        totalFuelCost: FuelRecord.totalCost(_fuelStore.records
            .where((record) => record.vehicleId == _selectedVehicleId)),
        averageFuelCostPerLitre: FuelRecord.averageCostPerLitre(_fuelStore
            .records
            .where((record) => record.vehicleId == _selectedVehicleId)),
        currency: _currency,
        userName: _hasSession ? _userName : null,
        vehicles: activeVehicles,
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
      // 1: Vehicles
      _VehiclesContent(
        vehicles: _vehicleStore.vehicles,
        fuelPricePerLitre: _fuelPricePerLitre,
        currency: _currency,
        access: _access,
        onAdd: _access.canAddVehicle ? _showAddVehicleDialog : null,
        onEdit: _access.can(Permission.edit)
            ? (vehicle) => _showVehicleEditorDialog(vehicle: vehicle)
            : null,
        onDeactivate:
            _access.can(Permission.delete) ? _confirmVehicleDeactivation : null,
        onReactivate:
            _access.can(Permission.edit) || _access.can(Permission.delete)
                ? (vehicle) => _setVehicleActive(vehicle, true)
                : null,
        onPermanentDelete: _access.can(Permission.delete)
            ? _confirmPermanentVehicleDelete
            : null,
      ),
      // 2: Fuel
      _FuelPage(
        store: _fuelStore,
        vehicles: activeVehicles,
        selectedVehicleId: _selectedVehicleId,
        currency: _currency,
        access: _access,
        onAdd: _access.canLogFuel ? _showAddFuelDialog : null,
      ),
      // 3: Trips
      TripsPage(
        store: _tripStore,
        gpsStore: _gpsStore,
        vehicles: activeVehicles,
        selectedVehicleId: _selectedVehicleId,
        access: _access,
        onChanged: () => setState(() {}),
      ),
      // 4: More - Maintenance
      MaintenancePage(
        store: _maintenanceStore,
        vehicles: activeVehicles,
        vehicleId: _selectedVehicleId,
        api: _api,
        access: _access,
        onChanged: () => setState(() {}),
      ),
      // 5: More - Plan trip
      PlanTripPage(api: _api),
      // 6: More - Telemetry
      TelemetryPage(
        api: _api,
        vehicle: _vehicleStore.vehicles
            .where((vehicle) =>
                vehicle.id == _selectedVehicleId && vehicle.isActive)
            .firstOrNull,
        access: _access,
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
              icon: SyncPill(
                state: _syncing
                    ? SyncState.syncing
                    : _hasSession
                        ? SyncState.synced
                        : SyncState.offline,
              ),
            ),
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
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            border: Border(
              top: BorderSide(color: Theme.of(context).dividerColor),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: SizedBox(
            height: 72,
            child: Row(
              children: [
                _buildNavDestination(
                  pageIndex: 0,
                  label: 'Overview',
                  icon: Icons.dashboard_outlined,
                ),
                _buildNavDestination(
                  pageIndex: 1,
                  label: 'Vehicles',
                  icon: Icons.directions_car_outlined,
                ),
                _buildNavDestination(
                  pageIndex: 2,
                  label: 'Fuel',
                  icon: Icons.local_gas_station_outlined,
                ),
                _buildNavDestination(
                  pageIndex: 3,
                  label: 'Trips',
                  icon: Icons.alt_route_outlined,
                ),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 42,
                        height: 42,
                        child: IconButton.filledTonal(
                          tooltip: 'More',
                          onPressed: _showMoreDestinations,
                          icon: const Icon(Icons.more_horiz),
                          padding: EdgeInsets.zero,
                        ),
                      ),
                      const Text('More', style: TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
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

  }
}

/// Dashboard overview tab content
class _DashboardContent extends StatelessWidget {
  const _DashboardContent({
    required this.vehicleCount,
    required this.fuelCount,
    required this.totalFuelCost,
    required this.averageFuelCostPerLitre,
    required this.currency,
    required this.userName,
    required this.vehicles,
    required this.selectedVehicleId,
    required this.onVehicleSelected,
    this.summary,
    this.reminders,
    this.loading,
    this.error,
  });

  final int vehicleCount;
  final int fuelCount;
  final double totalFuelCost;
  final double? averageFuelCostPerLitre;
  final String currency;
  final String? userName;
  final List<Vehicle> vehicles;
  final String? selectedVehicleId;
  final void Function(String) onVehicleSelected;
  final Map<String, dynamic>? summary;
  final List<Map<String, dynamic>>? reminders;
  final bool? loading;
  final String? error;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          HeroCard(
            eyebrow: 'Fuel cost this month',
            title: '${currency} ${totalFuelCost.toStringAsFixed(2)}',
            caption: '$vehicleCount vehicle${vehicleCount == 1 ? '' : 's'} tracked',
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: StatTile(
                  label: 'Total Fuel',
                  value: fuelCount.toString(),
                  icon: Icons.local_gas_station,
                  tint: Theme.of(context).colorScheme.primary,
                ),
              ),
              Expanded(
                child: StatTile(
                  label: 'Avg Cost/L',
                  value: averageFuelCostPerLitre != null
                      ? '${currency} ${averageFuelCostPerLitre!.toStringAsFixed(2)}'
                      : '—',
                  icon: Icons.attach_money,
                  tint: Theme.of(context).colorScheme.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (reminders != null && reminders!.isNotEmpty) ...[
            SectionHeader('Upcoming Maintenance'),
            for (final reminder in reminders!.take(3))
              AppCard(
                child: ListTile(
                  leading: Icon(
                    (reminder['computed_status'] ?? reminder['status']) == 'overdue'
                        ? Icons.warning_amber_outlined
                        : Icons.event_note_outlined,
                    color: (reminder['computed_status'] ?? reminder['status']) == 'overdue'
                        ? AppColors.warn
                        : null,
                  ),
                  title: Text((reminder['service_type'] ?? 'Service').toString()),
                  subtitle: Text(_reminderDetail(reminder)),
                  trailing: IconButton(
                    tooltip: 'Mark complete',
                    onPressed: () {},
                    icon: const Icon(Icons.check_circle_outline),
                  ),
                ),
              ),
            const SizedBox(height: 16),
          ],
          if (summary != null) ...[
            SectionHeader('Summary'),
            Row(
              children: [
                Expanded(
                  child: StatTile(
                    label: 'Distance',
                    value: '${summary!['distance_km']?.toStringAsFixed(1) ?? 0} km',
                    icon: Icons.route,
                  ),
                ),
                Expanded(
                  child: StatTile(
                    label: 'Fuel Cost',
                    value: '${currency} ${summary!['fuel_cost']?.toStringAsFixed(2) ?? 0}',
                    icon: Icons.attach_money,
                  ),
                ),
                Expanded(
                  child: StatTile(
                    label: 'Trips',
                    value: summary!['trip_count']?.toString() ?? '0',
                    icon: Icons.alt_route,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
          ],
          SectionHeader('Vehicles', action: TextButton(
            onPressed: () {},
            child: const Text('Manage'),
          )),
          if (vehicles.isEmpty)
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(height: 48),
                  const Icon(Icons.directions_car_outlined, size: 64, color: Colors.grey),
                  const SizedBox(height: 16),
                  const Text('No vehicles yet', style: TextStyle(fontSize: 18, color: Colors.grey)),
                  const SizedBox(height: 8),
                  const Text('Add a vehicle to start tracking.'),
                ],
              )
          else
            Column(
              children: [
                for (final vehicle in vehicles)
                  _VehicleItemTile(
                    vehicle: vehicle,
                    isSelected: vehicle.id == selectedVehicleId,
                    onTap: () => onVehicleSelected(vehicle.id),
                    onEdit: null,
                    onDeactivate: null,
                    onReactivate: null,
                    onPermanentDelete: null,
                    access: Access.offlineLocal(),
                  ),
              ],
            ),
        ],
      );
  }

  String _reminderDetail(Map<String, dynamic> reminder) {
    final status = (reminder['computed_status'] ?? reminder['status'] ?? 'upcoming')
        .toString()
        .replaceAll('_', ' ');
    final km = reminder['km_remaining'];
    final dueDate = reminder['due_date'];
    final due = km != null ? '$km km remaining' : 'Due ${dueDate ?? 'soon'}';
    return '$status • $due';
  }
}

};
      );
    }
  }

  /// Simple fuel record item tile for the Fuel tab
  class _FuelRecordItemTile extends StatelessWidget {
    const _FuelRecordItemTile({
      required this.record,
      required this.currency,
    });

    final FuelRecord record;
    final String currency;

    @override
    Widget build(BuildContext context) => AppCard(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Theme.of(context).colorScheme.primaryContainer,
              child: Icon(Icons.local_gas_station,
                  color: Theme.of(context).colorScheme.onPrimaryContainer),
            ),
            title: Text('${record.litres.toStringAsFixed(1)} L'),
            subtitle: Text(
                '${_formatCurrency(record.cost, currency)} • ${record.odometer.toStringAsFixed(0)} km'),
            trailing: Text(
              '${record.costPerLitre.toStringAsFixed(2)} $currency/L',
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
        );

    String _formatCurrency(double value, String currency) {
      final formatted = value.toStringAsFixed(2);
      return '$currency $formatted';
    }
  }

  /// Vehicles tab content (inline in main.dart)
class _VehiclesContent extends StatelessWidget {
  const _VehiclesContent({
    required this.vehicles,
    required this.selectedVehicleId,
    required this.access,
    this.onAddVehicle,
    this.onEditVehicle,
    this.onDeactivateVehicle,
    this.onReactivateVehicle,
    this.onPermanentDeleteVehicle,
  });

  final List<Vehicle> vehicles;
  final String? selectedVehicleId;
  final Access access;
  final VoidCallback? onAddVehicle;
  final void Function(Vehicle)? onEditVehicle;
  final void Function(Vehicle)? onDeactivateVehicle;
  final void Function(Vehicle)? onReactivateVehicle;
  final void Function(Vehicle)? onPermanentDeleteVehicle;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Vehicles',
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          const Text('Manage your vehicles and track their details.'),
          const SizedBox(height: 12),
          SectionHeader('Vehicles'),
          if (vehicles.isEmpty)
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(height: 48),
                  const Icon(Icons.directions_car_outlined,
                      size: 64, color: Colors.grey),
                  const SizedBox(height: 16),
                  const Text('No vehicles yet',
                      style: TextStyle(fontSize: 18, color: Colors.grey)),
                  const SizedBox(height: 8),
                  const Text('Add a vehicle to start tracking.'),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: onAddVehicle,
                    icon: const Icon(Icons.add),
                    label: const Text('Add vehicle'),
                  ),
                ],
              )
          else
            Column(
              children: [
                for (final vehicle in vehicles)
                  _VehicleItemTile(
                    vehicle: vehicle,
                    isSelected: vehicle.id == selectedVehicleId,
                    onTap: () {
                      // Selection handled by parent
                    },
                    onEdit: onEditVehicle,
                    onDeactivate: onDeactivateVehicle,
                    onReactivate: onReactivateVehicle,
                    onPermanentDelete: onPermanentDeleteVehicle,
                    access: access,
                  ),
                const SizedBox(height: 12),
                if (onAddVehicle != null)
                  FilledButton.icon(
                    onPressed: onAddVehicle,
                    icon: const Icon(Icons.add),
                    label: const Text('Add vehicle'),
                  ),
              ],
            ),
        ],
      );
}

/// Fuel tab content
class _FuelPage extends StatelessWidget {
  const _FuelPage({
    required this.store,
    required this.vehicles,
    required this.selectedVehicleId,
    required this.currency,
    required this.access,
    this.onAdd,
  });

  final LocalFuelStore store;
  final List<Vehicle> vehicles;
  final String? selectedVehicleId;
  final String currency;
  final Access access;
  final VoidCallback? onAdd;

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Fuel',
            style: Theme.of(context)
                .textTheme
                .headlineSmall
                ?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          const Text('Log fuel purchases and track consumption.'),
          const SizedBox(height: 12),
          SectionHeader('Fuel Records'),
          if (store.records.isEmpty)
            Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const SizedBox(height: 48),
                  const Icon(Icons.local_gas_station_outlined,
                      size: 64, color: Colors.grey),
                  const SizedBox(height: 16),
                  const Text('No fuel records yet',
                      style: TextStyle(fontSize: 18, color: Colors.grey)),
                  const SizedBox(height: 8),
                  const Text('Add a fuel purchase to start tracking.'),
                  const SizedBox(height: 24),
                  if (onAdd != null)
                    FilledButton.icon(
                      onPressed: onAdd,
                      icon: const Icon(Icons.add),
                      label: const Text('Log fuel'),
                    ),
                ],
              )
          else
            Column(
              children: [
                for (final record in store.records)
                  _FuelRecordItemTile(record: record, currency: currency),
                const SizedBox(height: 12),
                if (onAdd != null)
                  FilledButton.icon(
                    onPressed: onAdd,
                    icon: const Icon(Icons.add),
                    label: const Text('Log fuel'),
                  ),
              ],
            ),
        ],
      );
      );
    }
  }

  /// Simple vehicle item tile for the Vehicles tab
  class _VehicleItemTile extends StatelessWidget {
    const _VehicleItemTile({
      required this.vehicle,
      required this.isSelected,
      required this.onTap,
      required this.onEdit,
      required this.onDeactivate,
      required this.onReactivate,
      required this.onPermanentDelete,
      required this.access,
    });

    final Vehicle vehicle;
    final bool isSelected;
    final VoidCallback onTap;
    final void Function(Vehicle)? onEdit;
    final void Function(Vehicle)? onDeactivate;
    final void Function(Vehicle)? onReactivate;
    final void Function(Vehicle)? onPermanentDelete;
    final Access access;

    @override
    Widget build(BuildContext context) => AppCard(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Theme.of(context).colorScheme.primaryContainer,
              child: Icon(Icons.directions_car,
                  color: Theme.of(context).colorScheme.onPrimaryContainer),
            ),
            title: Text(vehicle.name),
            subtitle: Text(
                '${vehicle.manufacturer} ${vehicle.model} (${vehicle.year})'),
            trailing: PopupMenuButton<String>(
              onSelected: (value) {
                switch (value) {
                  case 'edit':
                    onEdit?.call(vehicle);
                    break;
                  case 'deactivate':
                    onDeactivate?.call(vehicle);
                    break;
                  case 'reactivate':
                    onReactivate?.call(vehicle);
                    break;
                  case 'delete':
                    onPermanentDelete?.call(vehicle);
                    break;
                }
              },
              itemBuilder: (context) => [
                if (onEdit != null)
                  const PopupMenuItem(
                      value: 'edit', child: Text('Edit')),
                if (vehicle.isActive && onDeactivate != null)
                  const PopupMenuItem(
                      value: 'deactivate', child: Text('Deactivate')),
                if (!vehicle.isActive && onReactivate != null)
                  const PopupMenuItem(
                      value: 'reactivate', child: Text('Reactivate')),
                if (onPermanentDelete != null)
                  const PopupMenuItem(
                      value: 'delete', child: Text('Delete')),
              ],
            ),
          ),
        );
  }

  /// Simple fuel record item tile for the Fuel tab
  class _FuelRecordItemTile extends StatelessWidget {
    const _FuelRecordItemTile({
      required this.record,
      required this.currency,
    });

    final FuelRecord record;
    final String currency;

    @override
    Widget build(BuildContext context) => Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: Theme.of(context).colorScheme.primaryContainer,
              child: Icon(Icons.local_gas_station,
                  color: Theme.of(context).colorScheme.onPrimaryContainer),
            ),
            title: Text('${record.litres.toStringAsFixed(1)} L'),
            subtitle: Text(
                '${_formatCurrency(record.cost, currency)} • ${record.odometer.toStringAsFixed(0)} km'),
            trailing: Text(
              '${record.costPerLitre.toStringAsFixed(2)} $currency/L',
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
        );

    String _formatCurrency(double value, String currency) {
      final formatted = value.toStringAsFixed(2);
      return '$currency $formatted';
    }
  }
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
  final Future<void> Function(Map<String, dynamic> profile) onAuthenticated;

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
      final user = result['user'];
      await widget.onAuthenticated(
        user is Map
            ? Map<String, dynamic>.from(user)
            : <String, dynamic>{'username': username},
      );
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

class _VehicleEditorDialog extends StatefulWidget {
  const _VehicleEditorDialog({required this.vehicle, required this.onSave});

  final Vehicle? vehicle;
  final Future<void> Function(Vehicle) onSave;

  @override
  State<_VehicleEditorDialog> createState() => _VehicleEditorDialogState();
}

class _VehicleEditorDialogState extends State<_VehicleEditorDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _makeController;
  late final TextEditingController _modelController;
  late final TextEditingController _yearController;
  late final TextEditingController _engineController;
  late final TextEditingController _tankController;
  late final TextEditingController _consumptionController;
  late final TextEditingController _seatsController;
  late final TextEditingController _payloadController;
  late VehicleType _type;
  late String _fuelType;
  bool _saving = false;
  String? _error;

  static const _fuelTypes = [
    'petrol',
    'diesel',
    'electric',
    'hybrid',
    'lpg',
    'cng',
    'other',
  ];

  @override
  void initState() {
    super.initState();
    final vehicle = widget.vehicle;
    _nameController = TextEditingController(text: vehicle?.name ?? '');
    _makeController = TextEditingController(text: vehicle?.manufacturer ?? '');
    _modelController = TextEditingController(text: vehicle?.model ?? '');
    _yearController = TextEditingController(
      text: '${vehicle?.year ?? DateTime.now().year}',
    );
    _engineController = TextEditingController(text: vehicle?.engine ?? '');
    _tankController = TextEditingController(
      text: '${vehicle?.tankCapacityLitres ?? 50}',
    );
    _consumptionController = TextEditingController(
      text: '${vehicle?.referenceConsumption ?? 8}',
    );
    _seatsController = TextEditingController(
      text: vehicle?.seatingCapacity?.toString() ?? '',
    );
    _payloadController = TextEditingController(
      text: vehicle?.payloadCapacityKg?.toString() ?? '',
    );
    _type = vehicle?.type ?? VehicleType.car;
    _fuelType = vehicle?.fuelType.toLowerCase() ?? 'petrol';
    if (!_fuelTypes.contains(_fuelType)) _fuelType = 'other';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _makeController.dispose();
    _modelController.dispose();
    _yearController.dispose();
    _engineController.dispose();
    _tankController.dispose();
    _consumptionController.dispose();
    _seatsController.dispose();
    _payloadController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameController.text.trim();
    final tank = double.tryParse(_tankController.text.trim());
    final consumption = double.tryParse(_consumptionController.text.trim());
    if (name.isEmpty) {
      setState(() => _error = 'Enter a vehicle name.');
      return;
    }
    if (tank == null || tank <= 0 || consumption == null || consumption <= 0) {
      setState(() => _error =
          'Advanced tank and consumption values must be greater than zero.');
      return;
    }
    final existing = widget.vehicle;
    final vehicle = Vehicle(
      id: existing?.id ?? 'custom-${DateTime.now().microsecondsSinceEpoch}',
      name: name,
      type: _type,
      manufacturer: _makeController.text.trim(),
      model: _modelController.text.trim(),
      year: int.tryParse(_yearController.text.trim()) ?? DateTime.now().year,
      engine: _engineController.text.trim(),
      fuelType: _fuelType,
      tankCapacityLitres: tank,
      referenceConsumption: consumption,
      seatingCapacity: int.tryParse(_seatsController.text.trim()),
      payloadCapacityKg: double.tryParse(_payloadController.text.trim()),
    );
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(vehicle);
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Could not save this vehicle: $error');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(widget.vehicle == null ? 'Custom vehicle' : 'Edit vehicle'),
        content: SizedBox(
          width: 440,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'Name'),
                  textCapitalization: TextCapitalization.words,
                ),
                DropdownButtonFormField<VehicleType>(
                  value: _type,
                  decoration: const InputDecoration(labelText: 'Type'),
                  items: VehicleType.values
                      .map((type) => DropdownMenuItem(
                            value: type,
                            child: Text(type.label),
                          ))
                      .toList(),
                  onChanged: _saving
                      ? null
                      : (type) {
                          if (type != null) setState(() => _type = type);
                        },
                ),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: const Text('Advanced'),
                  children: [
                    TextField(
                      controller: _makeController,
                      decoration: const InputDecoration(labelText: 'Make'),
                    ),
                    TextField(
                      controller: _modelController,
                      decoration: const InputDecoration(labelText: 'Model'),
                    ),
                    TextField(
                      controller: _yearController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Year'),
                    ),
                    TextField(
                      controller: _engineController,
                      decoration: const InputDecoration(labelText: 'Engine'),
                    ),
                    DropdownButtonFormField<String>(
                      value: _fuelType,
                      decoration: const InputDecoration(labelText: 'Fuel type'),
                      items: _fuelTypes
                          .map((type) => DropdownMenuItem(
                                value: type,
                                child: Text(type.toUpperCase()),
                              ))
                          .toList(),
                      onChanged: _saving
                          ? null
                          : (type) {
                              if (type != null) {
                                setState(() => _fuelType = type);
                              }
                            },
                    ),
                    TextField(
                      controller: _tankController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration:
                          const InputDecoration(labelText: 'Tank capacity (L)'),
                    ),
                    TextField(
                      controller: _consumptionController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                          labelText: 'Consumption (L/100 km)'),
                    ),
                    TextField(
                      controller: _seatsController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Seats'),
                    ),
                    TextField(
                      controller: _payloadController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                          labelText: 'Payload capacity (kg)'),
                    ),
                  ],
                ),
                if (_error != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _error!,
                      style:
                          TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(widget.vehicle == null ? 'Add vehicle' : 'Save changes'),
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
      required this.userName,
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
  final String? userName;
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
          Text(
              userName == null
                  ? _timeBasedGreeting(DateTime.now())
                  : '${_timeBasedGreeting(DateTime.now())}, $userName',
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

class _FuelContent extends StatefulWidget {
  const _FuelContent({
    required this.records,
    required this.vehicles,
    required this.selectedVehicleId,
    required this.currency,
    required this.access,
    this.onAdd,
  });
  final List<FuelRecord> records;
  final List<Vehicle> vehicles;
  final String? selectedVehicleId;
  final String currency;
  final Access access;

  /// Null when this user's role lacks `fuel.add` — the button is not rendered
  /// at all rather than shown and disabled.
  final VoidCallback? onAdd;

  @override
  State<_FuelContent> createState() => _FuelContentState();
}

class _FuelContentState extends State<_FuelContent> {
  static const _allVehicles = '__all_vehicles__';
  late String _vehicleFilter;
  String _periodFilter = 'all';

  @override
  void initState() {
    super.initState();
    _vehicleFilter = widget.selectedVehicleId ?? _allVehicles;
  }

  @override
  void didUpdateWidget(covariant _FuelContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedVehicleId != widget.selectedVehicleId) {
      _vehicleFilter = widget.selectedVehicleId ?? _allVehicles;
    }
  }

  @override
  Widget build(BuildContext context) {
    final days = int.tryParse(_periodFilter);
    final cutoff =
        days == null ? null : DateTime.now().subtract(Duration(days: days));
    final records = widget.records.where((record) {
      final matchesVehicle =
          _vehicleFilter == _allVehicles || record.vehicleId == _vehicleFilter;
      final matchesPeriod = cutoff == null ||
          (record.filledAt != null && !record.filledAt!.isBefore(cutoff));
      return matchesVehicle && matchesPeriod;
    }).toList()
      ..sort((a, b) => (b.filledAt ?? DateTime.fromMillisecondsSinceEpoch(0))
          .compareTo(a.filledAt ?? DateTime.fromMillisecondsSinceEpoch(0)));

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Fuel records',
            style: Theme.of(context)
                .textTheme
                .headlineMedium
                ?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text(records.isEmpty
            ? 'No fuel purchases match these filters.'
            : '${records.length} purchase${records.length == 1 ? '' : 's'} shown.'),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          value: widget.vehicles.any((vehicle) => vehicle.id == _vehicleFilter)
              ? _vehicleFilter
              : _allVehicles,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Vehicle'),
          items: [
            const DropdownMenuItem(
              value: _allVehicles,
              child: Text('All vehicles'),
            ),
            ...widget.vehicles.map((vehicle) => DropdownMenuItem(
                  value: vehicle.id,
                  child: Text(vehicle.name),
                )),
          ],
          onChanged: (value) {
            if (value != null) setState(() => _vehicleFilter = value);
          },
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          value: _periodFilter,
          decoration: const InputDecoration(labelText: 'Period'),
          items: const [
            DropdownMenuItem(value: '7', child: Text('Last 7 days')),
            DropdownMenuItem(value: '30', child: Text('Last 30 days')),
            DropdownMenuItem(value: '60', child: Text('Last 60 days')),
            DropdownMenuItem(value: 'all', child: Text('All time')),
          ],
          onChanged: (value) {
            if (value != null) setState(() => _periodFilter = value);
          },
        ),
        const SizedBox(height: 16),
        ...records.map(
          (record) => Card(
            child: ListTile(
              leading: const CircleAvatar(
                child: Icon(Icons.local_gas_station_outlined),
              ),
              title: Text(
                '${record.litres.toStringAsFixed(1)} L • ${widget.currency} ${record.cost.toStringAsFixed(2)}',
              ),
              subtitle: Text(
                '${widget.vehicles.where((vehicle) => vehicle.id == record.vehicleId).firstOrNull?.name ?? 'Vehicle'} • '
                '${record.filledAt?.toLocal().toString().split('.').first ?? 'Date unavailable'} • '
                'Odometer: ${record.odometer.toStringAsFixed(0)} km • '
                '${widget.currency} ${record.costPerLitre.toStringAsFixed(2)} per litre',
              ),
            ),
          ),
        ),
        if (records.isNotEmpty) const SizedBox(height: 8),
        if (widget.onAdd != null)
          OutlinedButton.icon(
              onPressed: widget.onAdd,
              icon: const Icon(Icons.add),
              label: const Text('Log a fuel purchase'))
        else
          const _ReadOnlyMessage(
            message: 'Your role can view fuel records but not log new ones.',
          ),
      ],
    );
  }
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
    this.onEdit,
    this.onDeactivate,
    this.onReactivate,
    this.onPermanentDelete,
  });
  final List<Vehicle> vehicles;
  final double fuelPricePerLitre;
  final String currency;
  final Access access;

  /// Null when this user's role lacks `vehicles.add`.
  final VoidCallback? onAdd;
  final ValueChanged<Vehicle>? onEdit;
  final Future<void> Function(Vehicle)? onDeactivate;
  final Future<void> Function(Vehicle)? onReactivate;
  final Future<void> Function(Vehicle)? onPermanentDelete;

  @override
  Widget build(BuildContext context) {
    final activeVehicles = vehicles.where((vehicle) => vehicle.isActive);
    final inactiveVehicles = vehicles.where((vehicle) => !vehicle.isActive);
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Vehicles',
            style: Theme.of(context)
                .textTheme
                .headlineMedium
                ?.copyWith(fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        const Text('Your vehicle records.'),
        const SizedBox(height: 16),
        ...activeVehicles.map((vehicle) => Card(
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
                trailing: onEdit == null && onDeactivate == null
                    ? const Icon(Icons.chevron_right)
                    : PopupMenuButton<String>(
                        tooltip: 'Vehicle actions',
                        onSelected: (action) {
                          switch (action) {
                            case 'edit':
                              onEdit?.call(vehicle);
                            case 'deactivate':
                              if (onDeactivate != null) {
                                unawaited(onDeactivate!(vehicle));
                              }
                            case 'delete':
                              if (onPermanentDelete != null) {
                                unawaited(onPermanentDelete!(vehicle));
                              }
                          }
                        },
                        itemBuilder: (context) => [
                          if (onEdit != null)
                            const PopupMenuItem(
                              value: 'edit',
                              child: Text('Edit vehicle'),
                            ),
                          if (onDeactivate != null)
                            const PopupMenuItem(
                              value: 'deactivate',
                              child: Text('Deactivate'),
                            ),
                          if (onPermanentDelete != null)
                            const PopupMenuItem(
                              value: 'delete',
                              child: Text('Permanently delete'),
                            ),
                        ],
                      ),
              ),
            )),
        if (inactiveVehicles.isNotEmpty) ...[
          const SizedBox(height: 20),
          Text('Inactive vehicles',
              style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          const Text(
            'Their logs are kept. Reactivate a vehicle to use it again.',
          ),
          const SizedBox(height: 8),
          ...inactiveVehicles.map((vehicle) => Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    child: Icon(Icons.directions_car_outlined),
                  ),
                  title: Text(vehicle.name),
                  subtitle: Text(
                    '${vehicle.type.label} • Inactive • history preserved',
                  ),
                  trailing: PopupMenuButton<String>(
                    tooltip: 'Inactive vehicle actions',
                    onSelected: (action) {
                      if (action == 'restore' && onReactivate != null) {
                        unawaited(onReactivate!(vehicle));
                      } else if (action == 'delete' &&
                          onPermanentDelete != null) {
                        unawaited(onPermanentDelete!(vehicle));
                      }
                    },
                    itemBuilder: (context) => [
                      if (onReactivate != null)
                        const PopupMenuItem(
                          value: 'restore',
                          child: Text('Reactivate'),
                        ),
                      if (onPermanentDelete != null)
                        const PopupMenuItem(
                          value: 'delete',
                          child: Text('Permanently delete'),
                        ),
                    ],
                  ),
                ),
              )),
        ],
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
