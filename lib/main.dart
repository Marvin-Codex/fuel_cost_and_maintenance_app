// lib/main.dart
import 'dart:async';
import 'dart:io';
import 'package:http/http.dart' as http;

import 'package:image_picker/image_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

import 'core/app_theme.dart';
import 'screens/profile_page.dart';
import 'services/device_integrity.dart';
import 'services/trusted_clock.dart';
import 'features/map/map_api.dart';
import 'features/map/media_outbox.dart';
import 'features/map/map_icon_size.dart';
import 'services/danger_watch.dart';
import 'services/vehicle_photos.dart';
import 'features/map/map_moderation_page.dart';
import 'features/map/map_page.dart';
import 'features/tracking/tracker_api.dart';
import 'screens/analytics_page.dart';
import 'features/tracking/tracking_page.dart';
import 'features/map/map_cache.dart';
import 'database/app_database.dart' show AppDatabase;
import 'models/fuel_record.dart';
import 'models/trip.dart' as domain;
import 'models/vehicle.dart';
import 'screens/maintenance_page.dart';
import 'screens/plan_trip_page.dart';
import 'screens/telemetry_page.dart';
import 'screens/trips_page.dart';
import 'services/background_sync.dart';
import 'services/fuel_price_book.dart';
import 'services/units.dart';
import 'services/access.dart';
import 'services/api_service.dart';
import 'services/local_fuel_store.dart';
import 'services/local_gps_store.dart';
import 'services/local_maintenance_store.dart';
import 'services/local_trip_store.dart';
import 'services/local_vehicle_store.dart';
import 'features/analytics/fuel_anomalies.dart';
import 'services/push_service.dart';
import 'services/reminder_notifications.dart';
import 'services/sync_service.dart';
import 'screens/notifications_page.dart';
import 'widgets/sync_status_button.dart';
import 'widgets/force_password_dialog.dart';
import 'screens/legal_page.dart';
import 'services/local_wipe.dart';
import 'screens/contributions_page.dart';
import 'services/notification_inbox.dart';
import 'widgets/cost_dashboard.dart';
import 'widgets/pull_to_refresh.dart';
import 'widgets/details_sheet.dart';
import 'widgets/upgrade_prompt.dart';
import 'screens/billing_page.dart';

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

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final compromised = await DeviceIntegrity.compromisedReason();
  if (compromised != null) {
    // Rooted / jailbroken: refuse to run. No push, no background sync.
    runApp(const _BlockedApp());
    return;
  }
  await PushService.init();
  unawaited(scheduleBackgroundSync());
  runApp(const FuelMaintenanceApp());
}

class FuelMaintenanceApp extends StatefulWidget {
  const FuelMaintenanceApp({super.key});

  @override
  State<FuelMaintenanceApp> createState() => _FuelMaintenanceAppState();
}

class _FuelMaintenanceAppState extends State<FuelMaintenanceApp> {
  ThemeMode _themeMode = ThemeMode.system;

  void _setThemeMode(ThemeMode mode) {
    setState(() => _themeMode = mode);
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Fuel and Maintenance',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: _themeMode,
        home: DashboardPage(
          themeMode: _themeMode,
          onThemeModeChanged: _setThemeMode,
        ),
      );
}

class DashboardPage extends StatefulWidget {
  const DashboardPage({
    super.key,
    required this.themeMode,
    required this.onThemeModeChanged,
  });

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  int _selectedIndex = 0;
  bool _moreSheetOpen = false;
  double _fuelPricePerLitre = 1.50;
  FuelPriceBook _priceBook = FuelPriceBook();

  /// Going price per litre for a vehicle's own fuel type (petrol and diesel differ).
  /// Number as typed in forms: up to 3 decimals, no trailing zeros.
  String _shown(double v) {
    final t = v.toStringAsFixed(3);
    return t.contains('.') ? t.replaceFirst(RegExp(r'\.?0+$'), '') : t;
  }

  double _priceFor(Vehicle vehicle) =>
      _priceBook.current(vehicle.fuelType) ?? _fuelPricePerLitre;

  Future<void> _rememberFuelPrice(String fuelType, double price) async {
    if (!_priceBook.set(fuelType, price)) return;
    await _vehicleStore.putSetting(
        FuelPriceBook.storageKey, _priceBook.toJsonString());
    if (_hasSession) unawaited(_api.setFuelPrice(fuelType, price));
  }
  String _currency = 'UGX';
  String _units = 'metric';
  String _language = 'en';
  bool _notificationsEnabled = true;
  List<String> _mutedKinds = const [];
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
  late final MapCache _mapCache = MapCache(_appDatabase);
  late final LocalVehicleStore _vehicleStore = LocalVehicleStore(_appDatabase);
  final PushService _push = PushService();
  late final ReminderNotifications _reminderNotifications =
      ReminderNotifications(_vehicleStore);
  late final LocalFuelStore _fuelStore = LocalFuelStore(_appDatabase);
  late final LocalTripStore _tripStore = LocalTripStore(_appDatabase);
  late final LocalGpsStore _gpsStore = LocalGpsStore(_appDatabase);
  late final LocalMaintenanceStore _maintenanceStore =
      LocalMaintenanceStore(_appDatabase);

  List<Map<String, dynamic>> _workspaces = const [];
  String? _activeWorkspaceId;
  Access _access = const Access.offlineLocal();

  final ApiService _api = ApiService();
  late final SyncService _sync = SyncService(_api, _appDatabase);
  bool _syncing = false;
  List<String> _syncProblems = const [];
  bool _hasSession = false;
  int _inboxTicks = 0;
  String? _userName;
  String? _selectedVehicleId;
  Map<String, dynamic>? _dashboardSummary;
  List<Map<String, dynamic>> _dashboardReminders = const [];
  bool _dashboardLoading = false;
  String? _dashboardError;

  // Connectivity and sync monitoring
  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  bool _isOnline = true;
  int _pendingSyncCount = 0;
  DateTime? _lastSyncedAt;
  bool _planBlockShown = false;
  Timer? _pendingSyncTimer;

  @override
  void initState() {
    super.initState();
    _api.suspended.addListener(_onSuspended);
    _api.passwordChangeRequired.addListener(_onPasswordChangeRequired);
    PushService.onForeground = () {
      if (_hasSession && _isOnline) unawaited(NotificationInbox.instance.refresh(_api));
    };
    UpgradeHub.openBilling = _openBilling;
    UpgradeHub.isSignedIn = () => _hasSession;
    _restoreCachedSession();
    unawaited(_restoreCachedPreferences());
    MediaOutbox.instance.lastRejected.addListener(_showRejectedUploads);
    _loadStores();
    _initConnectivity();
    _startPendingSyncMonitor();
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncNow());
  }

  void _showRejectedUploads() {
    final reasons = MediaOutbox.instance.lastRejected.value;
    if (reasons.isEmpty || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(reasons.length == 1
          ? 'A saved upload was refused: ${reasons.first}'
          : '${reasons.length} saved uploads were refused: ${reasons.first}'),
    ));
    MediaOutbox.instance.lastRejected.value = const [];
  }

  void _initConnectivity() {
    // Check initial connectivity
    _connectivity.checkConnectivity().then((results) {
      if (mounted) {
        setState(() {
          _isOnline = results.any((r) => r != ConnectivityResult.none);
        });
        if (_isOnline) {
          _syncNow();
        }
      }
    });

    // Listen for connectivity changes
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen((results) {
      final wasOnline = _isOnline;
      final isNowOnline = results.any((r) => r != ConnectivityResult.none);
      if (mounted) {
        setState(() => _isOnline = isNowOnline);
      }
      // Trigger sync when coming online
      if (!wasOnline && isNowOnline) {
        _syncNow();
      }
    });
  }

  void _startPendingSyncMonitor() {
    _pendingSyncTimer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(_tickClock);
      _updatePendingSyncCount();
      // Every ~2 minutes while signed in, so the bell badge stays current.
      if (_hasSession && _isOnline && ++_inboxTicks % 4 == 0) {
        unawaited(NotificationInbox.instance.refresh(_api));
      }
    });
    _updatePendingSyncCount();
  }

  Future<void> _updatePendingSyncCount() async {
    try {
      final count = await _sync.getPendingSyncCount();
      if (mounted) {
        setState(() => _pendingSyncCount = count);
      }
    } catch (_) {}
  }

  Future<void> _restoreCachedSession() async {
    try {
      final token = await _api.getToken();
      final snapshot = await _api.getCachedAccessSnapshot();
      final cachedUser = await _api.getCachedUserProfile();
      // A cached snapshot only counts if it belongs to the cached signed-in user; one from
      // another account (or an old one without user_id) must never grant staff UI.
      final snapshotUser = snapshot?['user_id']?.toString();
      final cachedUserId = cachedUser?['id']?.toString();
      final snapshotUsable = snapshot != null &&
          snapshotUser != null &&
          snapshotUser.isNotEmpty &&
          snapshotUser == cachedUserId;
      if (snapshotUsable) applyAccessSnapshot(snapshot, fromServer: false);
      if (mounted) {
        setState(() {
          _hasSession = token != null && token.isNotEmpty;
          _userName = _hasSession ? _displayName(cachedUser) : null;
          if (!_hasSession && !snapshotUsable) {
            _access = const Access.offlineLocal();
          }
        });
      }
      if (token != null && token.isNotEmpty) {
        unawaited(_restoreRemoteUserProfile());
        unawaited(_push.register(_api));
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
    } catch (_) {}
  }

  Future<void> _restoreCachedPreferences() async {
    try {
      final preferences = await _api.getCachedPreferences();
      if (preferences == null || !mounted) return;
      final savedTheme = preferences['theme_mode']?.toString();
      if (savedTheme != null) {
        final mode =
            ThemeMode.values.where((m) => m.name == savedTheme).firstOrNull;
        if (mode != null) widget.onThemeModeChanged(mode);
      }
      setState(() {
        _currency = (preferences['currency'] ?? _currency).toString();
        _units = (preferences['units'] ?? _units).toString();
        Units.current = Units.fromName(_units);
        _language = (preferences['language'] ?? _language).toString();
        _notificationsEnabled = preferences['notifications_enabled'] != false;
        _mutedKinds = [
          for (final k in (preferences['muted_notification_kinds'] as List? ?? const [])) '$k'
        ];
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
    } catch (_) {}
  }

  @override
  void dispose() {
    MediaOutbox.instance.lastRejected.removeListener(_showRejectedUploads);
    _connectivitySubscription?.cancel();
    _pendingSyncTimer?.cancel();
    _api.suspended.removeListener(_onSuspended);
    _api.passwordChangeRequired.removeListener(_onPasswordChangeRequired);
    PushService.onForeground = null;
    _push.dispose();
    _appDatabase.close();
    super.dispose();
  }

  Future<void> _loadStores() async {
    await _vehicleStore.load();
    unawaited(_loadCheckIn());
    _priceBook = FuelPriceBook.fromJsonString(
        await _vehicleStore.setting(FuelPriceBook.storageKey));
    MapIconSize.current.value =
        MapIconSize.parse(await _vehicleStore.setting(MapIconSize.storageKey));
    await VehiclePhotos.instance.bind(_vehicleStore);
    await MediaOutbox.instance.bind(_vehicleStore);
    if ((await _vehicleStore.setting(DangerWatch.storageKey)) == 'on') {
      unawaited(DangerWatch.instance.start(_api, cache: _mapCache));
    }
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
      _lastSyncedAt = DateTime.now();
      _syncProblems = List.of(_sync.problems);
      if (_sync.planBlockedVehicles > 0 && !_planBlockShown && mounted) {
        _planBlockShown = true;
        unawaited(showUpgradePrompt(
          context,
          title: 'Some vehicles were not uploaded',
          message:
              '${_sync.planBlockedVehicles} vehicle(s) created offline are above your package limit. They stay on this phone and upload after you upgrade or free a slot.',
        ));
      }
      _selectedVehicleId =
          _vehicleStore.rekeyed[_selectedVehicleId] ?? _selectedVehicleId;
      unawaited(VehiclePhotos.instance.sync(_api));
      unawaited(MediaOutbox.instance.flush(_api));
      unawaited(NotificationInbox.instance.refresh(_api));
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
      unawaited(_refreshReminderNotifications());
    } catch (e) {
      // Offline is expected; anything else is shown on the sync icon instead of vanishing.
      if (e is! SocketException && e is! TimeoutException && e is! http.ClientException) {
        _syncProblems = ['Sync stopped: ${e.toString().length > 140 ? e.toString().substring(0, 140) : e}'];
      }
    } finally {
      if (mounted) setState(() => _syncing = false);
    }
  }

  /// Phone notifications for service reminders (scheduled for dates, shown when distance is due).
  Future<void> _refreshReminderNotifications() async {
    if (!_hasSession || !_access.can(Permission.maintenanceView)) return;
    try {
      final reminders = await _api.listMaintenanceReminders();
      await _reminderNotifications.refresh(
        reminders,
        enabled: _notificationsEnabled,
        labelFor: (id) =>
            _vehicleStore.vehicles.where((v) => v.id == id).firstOrNull?.label ?? '',
      );
    } catch (_) {
      // Offline: the notifications already scheduled stay as they are.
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
        Units.current = Units.fromName(_units);
        _language = (preferences['language'] ?? _language).toString();
        _notificationsEnabled = preferences['notifications_enabled'] != false;
        _mutedKinds = [
          for (final k in (preferences['muted_notification_kinds'] as List? ?? const [])) '$k'
        ];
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
    } catch (_) {}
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

  bool get _canModerateMap => _hasSession && _access.isMapModerator;
  bool get _canViewAnalytics => _access.can(Permission.analyticsView);
  bool get _canViewTracking => _hasSession && _access.can(Permission.analyticsView);

  void _showMoreDestinations() {
    HapticFeedback.lightImpact();
    setState(() => _moreSheetOpen = true);
    final scheme = Theme.of(context).colorScheme;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Text(
                  'More tools',
                  style: Theme.of(sheetContext).textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: 6),
              _MoreSheetTile(
                icon: Icons.alt_route_rounded,
                title: 'Trips',
                subtitle: 'Logged journeys & GPS tracks',
                selected: _selectedIndex == 3,
                scheme: scheme,
                onTap: () {
                  Navigator.pop(sheetContext);
                  setState(() => _selectedIndex = 3);
                },
              ),
              _MoreSheetTile(
                icon: Icons.route_rounded,
                title: 'Plan trip',
                subtitle: 'Compare routes & estimate fuel cost',
                selected: _selectedIndex == 5,
                scheme: scheme,
                onTap: () {
                  Navigator.pop(sheetContext);
                  setState(() => _selectedIndex = 5);
                },
              ),
              _MoreSheetTile(
                icon: Icons.sensors_rounded,
                title: 'Telemetry',
                subtitle: 'Live vehicle sensors & OBD gateways',
                selected: _selectedIndex == 6,
                scheme: scheme,
                onTap: () {
                  Navigator.pop(sheetContext);
                  setState(() => _selectedIndex = 6);
                },
              ),
              _MoreSheetTile(
                icon: Icons.map_rounded,
                title: 'Community map',
                subtitle: 'Fuel stations, garages & places near you',
                selected: _selectedIndex == 7,
                scheme: scheme,
                onTap: () {
                  Navigator.pop(sheetContext);
                  setState(() => _selectedIndex = 7);
                },
              ),
              if (_canViewAnalytics)
                _MoreSheetTile(
                  icon: Icons.insights_rounded,
                  title: 'Analytics',
                  subtitle: 'Expenses, trips, distance & more with filters',
                  selected: _selectedIndex == 10,
                  scheme: scheme,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    setState(() => _selectedIndex = 10);
                  },
                ),
              if (_canViewTracking)
                _MoreSheetTile(
                  icon: Icons.satellite_alt_rounded,
                  title: 'Vehicle tracking',
                  subtitle: 'Live GPS tracker positions & routes',
                  selected: _selectedIndex == 9,
                  scheme: scheme,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    setState(() => _selectedIndex = 9);
                  },
                ),
              // Staff only: never even listed for regular users.
              if (_canModerateMap)
                _MoreSheetTile(
                  icon: Icons.fact_check_rounded,
                  title: 'Map review',
                  subtitle: 'Approve or reject submitted places',
                  selected: _selectedIndex == 8,
                  scheme: scheme,
                  onTap: () {
                    Navigator.pop(sheetContext);
                    setState(() => _selectedIndex = 8);
                  },
                ),
            ],
          ),
        ),
      ),
    ).whenComplete(() {
      if (mounted) setState(() => _moreSheetOpen = false);
    });
  }

  Widget _buildNavDestination({
    required int pageIndex,
    required String label,
    required IconData outlinedIcon,
    required IconData filledIcon,
  }) {
    final selected = _selectedIndex == pageIndex;
    final scheme = Theme.of(context).colorScheme;
    final foreground = selected ? scheme.primary : scheme.onSurfaceVariant;

    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        label: label,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () {
            if (_selectedIndex != pageIndex) {
              HapticFeedback.selectionClick();
              setState(() => _selectedIndex = pageIndex);
            }
          },
          child: SizedBox(
            height: 68,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 240),
                  curve: Curves.easeOutCubic,
                  padding: EdgeInsets.symmetric(
                    horizontal: selected ? 14 : 8,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? scheme.primary.withOpacity(0.14)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(99),
                  ),
                  child: AnimatedScale(
                    scale: selected ? 1.1 : 1.0,
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutBack,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      transitionBuilder: (child, anim) => ScaleTransition(
                        scale: anim,
                        child: FadeTransition(opacity: anim, child: child),
                      ),
                      child: Icon(
                        selected ? filledIcon : outlinedIcon,
                        key: ValueKey(selected),
                        color: foreground,
                        size: 22,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 200),
                  style: TextStyle(
                    fontFamily: 'Inter',
                    color: foreground,
                    fontSize: 11.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCenterMoreDestination() {
    final isMoreRoute =
        const {3, 5, 6, 7, 8, 9, 10}.contains(_selectedIndex);
    final active = _moreSheetOpen || isMoreRoute;
    final scheme = Theme.of(context).colorScheme;

    return Expanded(
      child: Semantics(
        button: true,
        selected: active,
        label: 'More destinations',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _showMoreDestinations,
          child: SizedBox(
            height: 68,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedScale(
                  scale: _moreSheetOpen ? 0.92 : (active ? 1.06 : 1.0),
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutBack,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    width: 46,
                    height: 34,
                    decoration: BoxDecoration(
                      color: active ? scheme.primary : scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: active
                          ? [
                              BoxShadow(
                                color: scheme.primary.withOpacity(0.32),
                                blurRadius: 10,
                                offset: const Offset(0, 3),
                              ),
                            ]
                          : null,
                    ),
                    child: AnimatedRotation(
                      turns: _moreSheetOpen ? 0.125 : 0.0,
                      duration: const Duration(milliseconds: 240),
                      curve: Curves.easeOutCubic,
                      child: Icon(
                        Icons.grid_view_rounded,
                        size: 20,
                        color: active
                            ? scheme.onPrimary
                            : scheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'More',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 11.5,
                    fontWeight: active ? FontWeight.w700 : FontWeight.w600,
                    color: active ? scheme.primary : scheme.onSurfaceVariant,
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

  static const _checkInKey = 'last_online_check';
  static const _markKey = 'clock_high_water';
  static const _tamperKey = 'clock_tampered';
  final TrustedClock _clock = TrustedClock();

  /// Advance the never-backwards clock and persist it when it moved or was caught going back.
  void _tickClock() {
    _clock.now();
    if (!_clock.needsSave) return;
    _clock.needsSave = false;
    final mark = _clock.highWater;
    if (mark != null) {
      unawaited(_vehicleStore.putSetting(_markKey, mark.toIso8601String()));
    }
    unawaited(_vehicleStore.putSetting(_tamperKey, _clock.tampered ? '1' : ''));
  }

  DateTime? _lastOnlineCheck;

  Future<void> _loadCheckIn() async {
    _clock.restore(await _vehicleStore.setting(_markKey),
        wasTampered: (await _vehicleStore.setting(_tamperKey)) == '1');
    Access.clock = _clock.now;
    _tickClock();
    final raw = await _vehicleStore.setting(_checkInKey);
    var at = raw == null ? null : DateTime.tryParse(raw);
    if (at == null) {
      // First run of this version: the 30 days start now.
      at = DateTime.now();
      await _vehicleStore.putSetting(_checkInKey, at.toIso8601String());
    }
    if (mounted) setState(() => _lastOnlineCheck = at);
  }

  int get _daysSinceCheckIn => _lastOnlineCheck == null
      ? 0
      : Access.clock().difference(_lastOnlineCheck!).inDays;

  bool get _checkInOverdue =>
      _hasSession && _daysSinceCheckIn >= Access.checkInDays;

  /// Paid packages are locked until the phone syncs; Free ones only get a reminder.
  bool get _mustGoOnline =>
      (_checkInOverdue || _clock.tampered) && _access.isPaid;

  void applyAccessSnapshot(Map<String, dynamic> snapshot, {bool fromServer = true}) {
    if (fromServer) {
      // Anchor to the server's clock when it gave one, so a wrong phone clock can't skew it.
      final now = DateTime.tryParse('${snapshot['server_time'] ?? ''}')?.toLocal() ??
          DateTime.now();
      _clock.anchor(now);
      _tickClock();
      _lastOnlineCheck = now;
      unawaited(_vehicleStore.putSetting(_checkInKey, now.toIso8601String()));
    }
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
      entry['is_staff'] = snapshot['is_staff'] == true;
      setState(() => _access = Access.fromSnapshot(entry));
    }
  }

  /// The account icon: the profile page when signed in (where sign out lives), else sign in.
  Future<void> _openAccount() async {
    if (!_hasSession) return _showAccountDialog();
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ProfilePage(
        api: _api,
        access: _access,
        onSignOut: _signOut,
        onOpenBilling: _openBilling,
        onAccountDeleted: _onAccountDeleted,
      ),
    ));
  }

  /// The server deleted this account: erase what is stored on this phone, then sign out.
  Future<void> _onAccountDeleted() async {
    await _signOut();
    try {
      await MediaOutbox.instance.clear();
      await wipeLocalData(_appDatabase);
      await _vehicleStore.load();
      await _fuelStore.load();
      await _tripStore.load();
      await _maintenanceStore.load();
    } catch (_) {}
    if (!mounted) return;
    setState(() => _selectedIndex = 0);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Your account and its data were deleted.')),
    );
  }

  bool _passwordPromptOpen = false;

  /// A temporary password is in use: make the person choose their own before anything else.
  Future<void> _onPasswordChangeRequired() async {
    if (!_api.passwordChangeRequired.value || _passwordPromptOpen || !mounted) return;
    _passwordPromptOpen = true;
    final changed = await showForcePasswordDialog(context, _api);
    _passwordPromptOpen = false;
    _api.passwordChangeRequired.value = false;
    if (!changed) {
      await _signOut();
    } else if (mounted) {
      unawaited(_syncNow());
    }
  }

  bool _suspendedShown = false;

  /// The server suspended this account: sign out and say why (shown once).
  Future<void> _onSuspended() async {
    final message = _api.suspended.value;
    if (message == null || _suspendedShown) return;
    _suspendedShown = true;
    await _signOut();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.block),
        title: const Text('Account suspended'),
        content: Text(message),
        actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
      ),
    );
    _api.suspended.value = null;
    _suspendedShown = false;
  }

  Future<void> _signOut() async {
    if (_hasSession) {
      await _push.unregister(_api);
      await _api.setToken(null);
      _api.setActiveWorkspace(null);
      NotificationInbox.instance.clear();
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
    }
  }

  Future<void> _showAccountDialog() async {
    if (_hasSession) return _signOut();
    await showDialog<void>(
      context: context,
      builder: (context) => _AccountDialog(
        api: _api,
        onAuthenticated: (profile, registered) async {
          await _api.cacheUserProfile(profile);
          if (profile['must_change_password'] == true) _api.passwordChangeRequired.value = true;
          unawaited(_push.register(_api));
          if (mounted) {
            setState(() {
              _hasSession = true;
              _userName = _displayName(profile);
            });
          }
          await _syncNow();
          // New accounts start on Free; show the packages straight away (they can skip).
          if (registered && mounted) _openBilling(welcome: true);
        },
      ),
    );
  }

  /// Overview shortcuts, most-used first. Each one is offered only if the role may do it.
  List<_QuickAction> _quickActions() {
    void go(int index) => setState(() => _selectedIndex = index);
    return [
      if (_access.canRecordTrip)
        _QuickAction(Icons.play_circle_outline_rounded, 'Record a trip',
            'Start GPS or odometer trip', () => go(3)),
      _QuickAction(Icons.route_rounded, 'Plan a trip',
          'Compare routes, estimate fuel', () => go(5)),
      if (_access.canLogFuel)
        _QuickAction(Icons.local_gas_station_outlined, 'Log fuel',
            'Keep consumption accurate', _showAddFuelDialog),
      if (_access.can(Permission.maintenanceView))
        _QuickAction(Icons.build_outlined, 'Service',
            'Reminders and history', () => go(4)),
      if (!_access.canRecordTrip && _access.can(Permission.tripsView))
        _QuickAction(Icons.history_rounded, 'Trip history',
            'Trails, replay, share', () => go(3)),
      _QuickAction(Icons.map_rounded, 'Community map',
          'Stations, garages, places', () => go(7)),
    ];
  }

  Future<void> _showSettingsDialog() async {
    final alerts = Map<String, dynamic>.from(_alertSettings);
    final thresholds = Map<String, dynamic>.from(_thresholds);
    // One price per fuel type the person's vehicles use (petrol and diesel differ).
    // Every fuel type, so a price can be set before a vehicle of that type exists.
    const standardFuelTypes = [
      'petrol',
      'diesel',
      'electric',
      'hybrid',
      'lpg',
      'cng',
      'other',
    ];
    final fuelTypes = <String>{
      ...standardFuelTypes,
      for (final v in _vehicleStore.vehicles.where((v) => v.isActive))
        v.fuelType.trim().toLowerCase(),
      ..._priceBook.knownTypes,
    }.where((t) => t.isNotEmpty).toList();
    final priceControllers = {
      for (final t in fuelTypes)
        t: TextEditingController(
            text: _priceBook.current(t) == null
                ? ''
                : _plain(Units.current
                    .pricePerVolumeValue(_priceBook.current(t)!))),
    };
    final lowFuelController = TextEditingController(
      text: '${thresholds['low_fuel_percent'] ?? 20}',
    );
    final temperatureController = TextEditingController(
      text: '${thresholds['engine_temperature_c'] ?? 105}',
    );
    final overspeedController = TextEditingController(
      text: Units.current
          .speedValue(((thresholds['overspeed_kmh'] ?? 100) as num).toDouble())
          .round()
          .toString(),
    );
    var selectedCurrency = _currency;
    var selectedUnits = _units;
    var selectedLanguage = _language;
    var notificationsEnabled = _notificationsEnabled;
    final mutedKinds = {..._mutedKinds};
    var selectedThemeMode = widget.themeMode;

    var askOdometer = await _vehicleStore.askForOdometer;
    var mapIcons = MapIconSize.current.value;
    var dangerWatch = DangerWatch.instance.running;
    if (!mounted) return;

    showDialog<void>(
      context: context,
      builder: (context) => _OwnsControllers(
        controllers: [
          ...priceControllers.values,
          lowFuelController,
          temperatureController,
          overspeedController,
        ],
        child: StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            insetPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
            title: const Text('Settings'),
            content: SizedBox(
              width: double.maxFinite,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Appearance',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<ThemeMode>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(
                            value: ThemeMode.system,
                            icon: Icon(Icons.brightness_auto_outlined),
                            tooltip: 'Auto',
                          ),
                          ButtonSegment(
                            value: ThemeMode.light,
                            icon: Icon(Icons.light_mode_outlined),
                            tooltip: 'Light',
                          ),
                          ButtonSegment(
                            value: ThemeMode.dark,
                            icon: Icon(Icons.dark_mode_outlined),
                            tooltip: 'Dark',
                          ),
                        ],
                        selected: {selectedThemeMode},
                        onSelectionChanged: (selection) {
                          final mode = selection.first;
                          setDialogState(() => selectedThemeMode = mode);
                          widget.onThemeModeChanged(mode);
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text('Map icon size',
                        style: Theme.of(context).textTheme.labelLarge),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<MapIconSize>(
                        showSelectedIcon: false,
                        style: const ButtonStyle(
                          visualDensity: VisualDensity.compact,
                          padding: WidgetStatePropertyAll(
                              EdgeInsets.symmetric(horizontal: 4)),
                          textStyle:
                              WidgetStatePropertyAll(TextStyle(fontSize: 12)),
                        ),
                        segments: [
                          for (final size in MapIconSize.values)
                            ButtonSegment(
                              value: size,
                              label: Text(size.label,
                                  maxLines: 1,
                                  softWrap: false,
                                  overflow: TextOverflow.ellipsis),
                            ),
                        ],
                        selected: {mapIcons},
                        onSelectionChanged: (selection) {
                          setDialogState(() => mapIcons = selection.first);
                          MapIconSize.current.value = selection.first;
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      value: supportedCurrencies.contains(selectedCurrency)
                          ? selectedCurrency
                          : 'UGX',
                      decoration: const InputDecoration(
                        labelText: 'Currency',
                        prefixIcon: Icon(Icons.payments_outlined),
                      ),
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
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      value: selectedUnits,
                      decoration: const InputDecoration(
                        labelText: 'Units',
                        prefixIcon: Icon(Icons.straighten_outlined),
                      ),
                      items: const [
                        DropdownMenuItem(
                            value: 'metric', child: Text('Metric (km, L, km/h)')),
                        DropdownMenuItem(
                            value: 'imperial',
                            child: Text('Imperial (mi, gal, mph)')),
                      ],
                      onChanged: (units) {
                        if (units != null) {
                          setDialogState(() {
                            // Re-express the figures already typed in the new units.
                            final from = Units.fromName(selectedUnits);
                            final to = Units.fromName(units);
                            priceControllers.forEach((_, c) {
                              final v = double.tryParse(c.text.trim());
                              if (v != null) {
                                c.text = _plain(to.pricePerVolumeValue(
                                    from.toPricePerLitre(v)));
                              }
                            });
                            final sp =
                                double.tryParse(overspeedController.text.trim());
                            if (sp != null) {
                              overspeedController.text = to
                                  .speedValue(from.toKmh(sp))
                                  .round()
                                  .toString();
                            }
                            selectedUnits = units;
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      value: selectedLanguage,
                      decoration: const InputDecoration(
                        labelText: 'Language',
                        prefixIcon: Icon(Icons.translate_outlined),
                      ),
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
                    const SizedBox(height: 12),
                    Text(
                        'Fuel price per ${Units.fromName(selectedUnits).imperial ? 'gallon' : 'litre'}',
                        style: Theme.of(context).textTheme.labelLarge),
                    const SizedBox(height: 4),
                    Text(
                      'Changing a price only affects new logs. Earlier logs keep the price they were saved with.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    for (final type in fuelTypes) ...[
                      const SizedBox(height: 8),
                      TextField(
                        controller: priceControllers[type],
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: InputDecoration(
                          labelText:
                              '${type[0].toUpperCase()}${type.substring(1)} price',
                          prefixText: '$selectedCurrency ',
                          prefixIcon:
                              const Icon(Icons.local_gas_station_outlined),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Notifications'),
                      value: notificationsEnabled,
                      onChanged: (value) =>
                          setDialogState(() => notificationsEnabled = value),
                    ),
                    if (notificationsEnabled)
                      for (final (kind, label) in const [
                        ('welcome', 'Welcome messages'),
                        ('plan', 'Plan expiry notices'),
                        ('reminder', 'Maintenance reminders'),
                        ('moderation', 'Community moderation notices'),
                        ('system', 'Announcements'),
                      ])
                        SwitchListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.only(left: 16),
                          title: Text(label),
                          value: !mutedKinds.contains(kind),
                          onChanged: (on) => setDialogState(() {
                            if (on) {
                              mutedKinds.remove(kind);
                            } else {
                              mutedKinds.add(kind);
                            }
                          }),
                        ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Danger zone alerts'),
                      subtitle: const Text(
                          'Warn me when I enter an area with reported theft or robbery, even when no trip is recording. Uses some battery.'),
                      value: dangerWatch,
                      onChanged: (value) async {
                        if (value) {
                          final ok = await DangerWatch.instance.start(_api, cache: _mapCache);
                          if (!ok && mounted) {
                            ScaffoldMessenger.of(this.context).showSnackBar(
                                const SnackBar(
                                    content: Text(
                                        'Allow location access to turn this on.')));
                            return;
                          }
                        } else {
                          await DangerWatch.instance.stop();
                        }
                        unawaited(_vehicleStore.putSetting(
                            DangerWatch.storageKey, value ? 'on' : 'off'));
                        setDialogState(() => dangerWatch = value);
                      },
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Odometer check around trips'),
                      subtitle: const Text(
                          'Optional prompt that keeps service reminders accurate.'),
                      value: askOdometer,
                      onChanged: (value) =>
                          setDialogState(() => askOdometer = value),
                    ),
                    for (final entry in alerts.entries)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: Text(_alertLabel(entry.key)),
                        value: entry.value == true,
                        onChanged: (value) =>
                            setDialogState(() => alerts[entry.key] = value),
                      ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: lowFuelController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Low fuel threshold',
                        suffixText: '%',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: temperatureController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Engine temperature threshold',
                        suffixText: '°C',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: overspeedController,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Overspeed threshold',
                        suffixText: Units.fromName(selectedUnits).speedUnit,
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
                  final newPrices = <String, double>{};
                  var pricesValid = true;
                  priceControllers.forEach((type, c) {
                    final text = c.text.trim();
                    if (text.isEmpty) return;
                    final value = double.tryParse(text);
                    if (value == null || value <= 0) {
                      pricesValid = false;
                    } else {
                      newPrices[type] =
                          Units.fromName(selectedUnits).toPricePerLitre(value);
                    }
                  });
                  final lowFuel = int.tryParse(lowFuelController.text.trim());
                  final temperature =
                      int.tryParse(temperatureController.text.trim());
                  final shownSpeed =
                      int.tryParse(overspeedController.text.trim());
                  final overspeed = shownSpeed == null
                      ? null
                      : Units.fromName(selectedUnits).toKmh(shownSpeed.toDouble()).round();
                  if (!pricesValid ||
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
                    'theme_mode': selectedThemeMode.name,
                    'currency': selectedCurrency,
                    'units': selectedUnits,
                    'language': selectedLanguage,
                    'notifications_enabled': notificationsEnabled,
                    'muted_notification_kinds': mutedKinds.toList(),
                    'alert_settings': alerts,
                    'thresholds': {
                      'low_fuel_percent': lowFuel,
                      'engine_temperature_c': temperature,
                      'overspeed_kmh': overspeed,
                    },
                  };
                  unawaited(_api.cachePreferences(patch));
                  unawaited(_vehicleStore.setAskForOdometer(askOdometer));
                  unawaited(_vehicleStore.putSetting(
                      MapIconSize.storageKey, mapIcons.name));
                  widget.onThemeModeChanged(selectedThemeMode);
                  newPrices.forEach(
                      (type, value) => unawaited(_rememberFuelPrice(type, value)));
                  setState(() {
                    if (newPrices.isNotEmpty) {
                      _fuelPricePerLitre = newPrices.values.first;
                    }
                    _currency = selectedCurrency;
                    _units = selectedUnits;
                    Units.current = Units.fromName(selectedUnits);
                    _language = selectedLanguage;
                    _notificationsEnabled = notificationsEnabled;
                    _mutedKinds = mutedKinds.toList();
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

  /// Opens Billing, or asks the person to sign in first (billing belongs to an account).
  void _openContributions() {
    if (!_hasSession) return;
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ContributionsPage(api: _api)));
  }

  void _openNotifications() {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => NotificationsPage(
        api: _api,
        onOpen: (screen) {
          switch (screen) {
            case 'billing':
              _openBilling();
              break;
            case 'maintenance':
              setState(() => _selectedIndex = 4);
              break;
            case 'contributions':
              _openContributions();
              break;
            case 'map':
            case 'appeals':
              setState(() => _selectedIndex = 7);
              break;
            case 'moderation':
              // Only moderators have the Map review screen; everyone else stays on the map.
              setState(() => _selectedIndex = _canModerateMap ? 8 : 7);
              break;
          }
        },
      ),
    ));
  }

  void _openBilling({bool welcome = false}) {
    if (!mounted) return;
    if (!_hasSession) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Sign in to see packages and upgrade.')));
      unawaited(_showAccountDialog());
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
          builder: (_) => BillingPage(api: _api, welcome: welcome)),
    );
  }

  List<String> get _activeVehicleIds => [
        for (final v in _vehicleStore.vehicles)
          if (v.isActive) v.id,
      ];

  int get _activeVehicleCount =>
      _vehicleStore.vehicles.where((v) => v.isActive).length;

  /// True (after showing the upgrade prompt) when the package allows no more vehicles.
  bool _vehicleLimitBlocks() {
    if (!_access.limitReached('vehicles', _activeVehicleCount)) return false;
    showUpgradePrompt(
      context,
      title: 'Vehicle limit reached',
      message:
          'Your ${_access.planName ?? 'current'} package allows ${_access.limitOf('vehicles')} vehicle(s) and they are all in use. Upgrade for more, or deactivate one you no longer use.',
    );
    return true;
  }

  void _showReadOnlyPrompt() => showUpgradePrompt(
        context,
        title: 'This vehicle is read-only',
        message:
            'Your package allows fewer vehicles than you have. Your data is safe, but you cannot add or change records for this vehicle until you upgrade or deactivate another one.',
      );

  void _showAddVehicleDialog() {
    if (_vehicleLimitBlocks()) return;
    Timer? searchDebounce;
    var searchQuery = '';
    String? selectedMake;
    var makes = <String>[];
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
        final text =
            '${preset.manufacturer} ${preset.model} ${preset.year} ${preset.engine}'
                .toLowerCase();
        return query.isEmpty || text.contains(query);
      }).toList();
    }

    // No type filter: every preset is offered, whatever its kind.
    String? categoryForSelectedType() => null;

    Future<void> loadMakes(StateSetter setDialogState) async {
      final list =
          await _api.listPresetMakes(category: categoryForSelectedType());
      if (!dialogOpen) return;
      setDialogState(() {
        makes = list;
        if (!makes.contains(selectedMake)) selectedMake = null;
      });
    }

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
          make: selectedMake,
          page: requestedPage,
        );
        if (!dialogOpen || generation != requestGeneration) return;
        final remotePresets = rows
            .map(VehiclePreset.fromJson)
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
              if (dialogOpen) {
                loadPresets(setDialogState);
                loadMakes(setDialogState);
              }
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
                    if (makes.isNotEmpty) ...[
                      DropdownButtonFormField<String?>(
                        isExpanded: true,
                        value: selectedMake,
                        decoration: const InputDecoration(
                          labelText: 'Make',
                          prefixIcon: Icon(Icons.factory_outlined),
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('All makes'),
                          ),
                          ...makes.map((m) => DropdownMenuItem<String?>(
                                value: m,
                                child: Text(m, overflow: TextOverflow.ellipsis),
                              )),
                        ],
                        onChanged: (m) {
                          setDialogState(() => selectedMake = m);
                          loadPresets(setDialogState);
                        },
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextField(
                      decoration: const InputDecoration(
                        labelText: 'Search presets',
                        hintText: 'Make, model, year, or engine',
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
                    const SizedBox(height: 12),
                    DropdownButtonFormField<VehiclePreset>(
                      isExpanded: true,
                      value: presets
                              .any((preset) => preset.id == selectedPreset?.id)
                          ? selectedPreset
                          : null,
                      decoration: InputDecoration(
                        labelText: 'Vehicle preset',
                        helperText: '${presets.length} presets available',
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
                      const SizedBox(height: 10),
                      const LinearProgressIndicator(),
                    ],
                    if (presets.isEmpty && !loading)
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                            'No presets match. Try another type or search.'),
                      ),
                    if (selectedPreset != null) ...[
                      const SizedBox(height: 12),
                      AppCard(
                        margin: EdgeInsets.zero,
                        padding: const EdgeInsets.all(12),
                        child: Row(
                          children: [
                            Icon(
                              Icons.info_outline,
                              size: 18,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '${selectedPreset!.engine} • ${selectedPreset!.fuelType} • '
                                '${Units.current.volume(selectedPreset!.tankCapacityLitres, digits: 0)} tank',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                          ],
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
                        if (_vehicleLimitBlocks()) return;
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
    if (vehicle == null && _vehicleLimitBlocks()) return;
    showDialog<void>(
      context: context,
      builder: (context) => _VehicleEditorDialog(
        vehicle: vehicle,
        onSave: (updated) => _saveVehicle(updated, original: vehicle),
      ),
    );
  }

  Future<void> _saveVehicle(Vehicle vehicle, {Vehicle? original}) async {
    if (original == null && _vehicleLimitBlocks()) return;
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
          if (vehicle.licensePlate != null) 'license_plate': vehicle.licensePlate,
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
    if (isActive && _vehicleLimitBlocks()) return;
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
                  const SizedBox(height: 8),
                  TextField(
                    controller: controller,
                    autofocus: true,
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

  static String _plain(double value) => value == value.roundToDouble()
      ? value.toStringAsFixed(0)
      : value.toStringAsFixed(2);

  void _showAddFuelDialog() => _showFuelDialog();

  /// Add (or, with [editing], change) a fuel purchase. Litres, price per litre and total are
  /// linked: changing litres or price recalculates the total (previewed live); typing a total
  /// works the price back out. The odometer reading is optional.
  void _showFuelDialog({FuelRecord? editing}) {
    if (editing != null &&
        _access.isVehicleReadOnly(editing.vehicleId,
            activeIdsOldestFirst: _activeVehicleIds)) {
      _showReadOnlyPrompt();
      return;
    }
    final activeVehicles =
        _vehicleStore.vehicles.where((vehicle) => vehicle.isActive).toList();
    final vehicles = activeVehicles
        .where((vehicle) => !_access.isVehicleReadOnly(vehicle.id,
            activeIdsOldestFirst: _activeVehicleIds))
        .toList();
    if (vehicles.isEmpty) {
      if (activeVehicles.isNotEmpty) {
        _showReadOnlyPrompt();
        return;
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add a vehicle first.')),
      );
      return;
    }
    String? selectedVehicleId = editing != null
        ? editing.vehicleId
        : (vehicles.any((vehicle) => vehicle.id == _selectedVehicleId)
            ? _selectedVehicleId
            : vehicles.first.id);
    final stationCtl = TextEditingController(text: editing?.station ?? '');
    final receiptCtl =
        TextEditingController(text: editing?.receiptReference ?? '');
    final fuelNotesCtl = TextEditingController(text: editing?.notes ?? '');
    final litres = TextEditingController(
        text: editing == null ? '' : _shown(Units.current.volumeValue(editing.litres)));
    double priceForSelected() {
      final v = vehicles.firstWhere((v) => v.id == selectedVehicleId,
          orElse: () => vehicles.first);
      return _priceFor(v);
    }

    final price = TextEditingController(
        text: editing != null
            ? _plain(Units.current.pricePerVolumeValue(editing.costPerLitre))
            : _plain(Units.current.pricePerVolumeValue(priceForSelected())));
    final cost =
        TextEditingController(text: editing == null ? '' : _plain(editing.cost));
    final odometer = TextEditingController(
        text: editing != null && editing.hasOdometer
            ? Units.current.distanceValue(editing.odometer).toStringAsFixed(0)
            : '');
    String? litresError;
    String? costError;
    String? priceError;
    String? odometerError;

    void recalcTotal() {
      final l = double.tryParse(litres.text.trim());
      final p = double.tryParse(price.text.trim());
      if (l != null && p != null && l > 0 && p >= 0) {
        cost.text = _plain(l * p);
      }
    }

    void recalcPrice() {
      final l = double.tryParse(litres.text.trim());
      final t = double.tryParse(cost.text.trim());
      if (l != null && t != null && l > 0 && t >= 0) {
        price.text = _plain(t / l);
      }
    }

    showDialog<void>(
      context: context,
      builder: (context) => _OwnsControllers(
        controllers: [litres, price, cost, odometer],
        child: StatefulBuilder(
          builder: (context, setDialogState) {
            final l = double.tryParse(litres.text.trim());
            final t = double.tryParse(cost.text.trim());
            final p = double.tryParse(price.text.trim());
            final preview = (l != null && l > 0 && t != null)
                ? '${l.toStringAsFixed(l == l.roundToDouble() ? 0 : 2)} ${Units.current.volumeUnit}'
                    ' × $_currency ${_plain(p ?? (t / l))}${Units.current.pricePerVolumeUnit}'
                    ' = $_currency ${_plain(t)}'
                : 'Enter the litres to see the total.';
            return AlertDialog(
              title: Text(editing == null ? 'Log fuel purchase' : 'Edit fuel purchase'),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DropdownButtonFormField<String>(
                      value: selectedVehicleId,
                      isExpanded: true,
                      items: vehicles
                          .map((vehicle) => DropdownMenuItem(
                                value: vehicle.id,
                                child: Text(vehicle.label),
                              ))
                          .toList(),
                      onChanged: (id) => setDialogState(() {
                        selectedVehicleId = id;
                        // A new log follows the chosen vehicle's fuel price; an edit
                        // keeps the price it was saved with.
                        if (editing == null) {
                          price.text = _plain(Units.current
                              .pricePerVolumeValue(priceForSelected()));
                          recalcTotal();
                        }
                      }),
                      decoration: const InputDecoration(
                        labelText: 'Vehicle',
                        prefixIcon: Icon(Icons.directions_car_outlined),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: litres,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Volume',
                        suffixText: Units.current.volumeUnit,
                        prefixIcon: const Icon(Icons.local_gas_station_outlined),
                        errorText: litresError,
                      ),
                      onChanged: (_) => setDialogState(() {
                        litresError = null;
                        costError = null;
                        recalcTotal();
                      }),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: price,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText:
                            'Price per ${Units.current.imperial ? 'gallon' : 'litre'}',
                        prefixText: '$_currency ',
                        helperText: 'Starts from this fuel\'s price in Settings',
                        prefixIcon: const Icon(Icons.price_change_outlined),
                        errorText: priceError,
                      ),
                      onChanged: (_) => setDialogState(() {
                        priceError = null;
                        costError = null;
                        recalcTotal();
                      }),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: cost,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Total cost',
                        prefixText: '$_currency ',
                        helperText: 'Calculated for you. Change it if the receipt differs.',
                        prefixIcon: const Icon(Icons.payments_outlined),
                        errorText: costError,
                      ),
                      onChanged: (_) => setDialogState(() {
                        costError = null;
                        recalcPrice();
                      }),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(preview,
                          style: Theme.of(context).textTheme.bodySmall),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: odometer,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Odometer reading (optional)',
                        suffixText: Units.current.distanceUnit,
                        prefixIcon: const Icon(Icons.speed_outlined),
                        errorText: odometerError,
                      ),
                      onChanged: (_) =>
                          setDialogState(() => odometerError = null),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: stationCtl,
                      maxLength: 150,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Station (optional)',
                        prefixIcon: Icon(Icons.local_gas_station_outlined),
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextField(
                      controller: receiptCtl,
                      maxLength: 120,
                      decoration: const InputDecoration(
                        labelText: 'Receipt reference (optional)',
                        prefixIcon: Icon(Icons.receipt_long_outlined),
                      ),
                    ),
                    const SizedBox(height: 4),
                    TextField(
                      controller: fuelNotesCtl,
                      maxLines: 2,
                      maxLength: 500,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Notes (optional)',
                        prefixIcon: Icon(Icons.notes_outlined),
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
                  onPressed: selectedVehicleId == null
                      ? null
                      : () async {
                          final shownLitres = double.tryParse(litres.text.trim());
                          final litresValue = shownLitres == null
                              ? null
                              : Units.current.toLitres(shownLitres);
                          final costValue = double.tryParse(cost.text.trim());
                          final odometerText = odometer.text.trim();
                          final shownOdo = odometerText.isEmpty
                              ? null
                              : double.tryParse(odometerText);
                          final odometerValue =
                              shownOdo == null ? null : Units.current.toKm(shownOdo).roundToDouble();

                          var hasError = false;
                          if (litresValue == null || litresValue <= 0) {
                            litresError = 'Enter a valid volume greater than 0';
                            hasError = true;
                          } else if (litresValue > 5000) {
                            litresError = 'Volume seems too high';
                            hasError = true;
                          }
                          if (costValue == null || costValue < 0) {
                            costError = 'Enter a valid cost (0 or greater)';
                            hasError = true;
                          } else if (!costValue.isFinite || costValue > 99999999999) {
                            costError = 'Cost is too large';
                            hasError = true;
                          }
                          if (odometerText.isNotEmpty &&
                              (odometerValue == null || odometerValue < 0)) {
                            odometerError = 'Enter a valid odometer reading';
                            hasError = true;
                          } else if (odometerValue != null && odometerValue > 9999999) {
                            odometerError = 'Odometer reading seems too high';
                            hasError = true;
                          }
                          if (hasError) {
                            setDialogState(() {});
                            return;
                          }

                          if (editing == null) {
                            await _fuelStore.addRecord(
                              vehicleId: selectedVehicleId!,
                              litres: litresValue!,
                              cost: costValue!,
                              odometer: odometerValue,
                              station: stationCtl.text.trim(),
                              receiptReference: receiptCtl.text.trim(),
                              notes: fuelNotesCtl.text.trim(),
                            );
                            // The price used becomes this fuel's going price from now on;
                            // earlier logs keep their own.
                            final shownPrice = double.tryParse(price.text.trim());
                            final usedPrice = shownPrice == null
                                ? null
                                : Units.current.toPricePerLitre(shownPrice);
                            final chosen = vehicles.firstWhere(
                                (v) => v.id == selectedVehicleId,
                                orElse: () => vehicles.first);
                            if (usedPrice != null && usedPrice > 0) {
                              unawaited(
                                  _rememberFuelPrice(chosen.fuelType, usedPrice));
                            }
                          } else {
                            await _fuelStore.updateRecord(editing.copyWith(
                              vehicleId: selectedVehicleId,
                              litres: litresValue,
                              cost: costValue,
                              odometer: odometerValue ?? 0,
                              station: stationCtl.text.trim(),
                              receiptReference: receiptCtl.text.trim(),
                              notes: fuelNotesCtl.text.trim(),
                            ));
                          }
                          unawaited(_syncNow());
                          if (!mounted || !context.mounted) return;
                          setState(() {});
                          Navigator.pop(context);
                        },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Future<void> _confirmDeleteFuel(FuelRecord record) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete fuel purchase?'),
        content: Text(
            '${Units.current.volume(record.litres)} for $_currency ${_plain(record.cost)} will be removed. This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    await _fuelStore.deleteRecord(record.id);
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Fuel purchase deleted.')));
    unawaited(_syncNow());
  }

  @override
  Widget build(BuildContext context) {
    final activeVehicles =
        _vehicleStore.vehicles.where((vehicle) => vehicle.isActive).toList();
    final pages = [
      _DashboardContent(
        actions: _quickActions(),
        onOpenService: _access.can(Permission.maintenanceView)
            ? () => setState(() => _selectedIndex = 4)
            : null,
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
        onRefresh: _loadDashboardOverview,
      ),
      _VehiclesContent(
        vehicles: _vehicleStore.vehicles,
        priceFor: _priceFor,
        currency: _currency,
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
        onRefresh: _vehicleStore.load,
      ),
      _FuelContent(
        records: _fuelStore.records,
        trips: _tripStore.trips,
        vehicles: activeVehicles,
        selectedVehicleId: _selectedVehicleId,
        currency: _currency,
        onAdd: _access.canLogFuel ? _showAddFuelDialog : null,
        onEdit: _access.can(Permission.fuelEdit)
            ? (record) => _showFuelDialog(editing: record)
            : null,
        onDelete:
            _access.can(Permission.fuelDelete) ? _confirmDeleteFuel : null,
        onRefresh: _fuelStore.load,
      ),
      TripsPage(
        store: _tripStore,
        gpsStore: _gpsStore,
        vehicles: activeVehicles,
        selectedVehicleId: _selectedVehicleId,
        access: _access,
        api: _api,
        vehicleStore: _vehicleStore,
        mapCache: _mapCache,
        fuelStore: _fuelStore,
        priceFor: _priceFor,
        onChanged: () => setState(() {}),
      ),
      MaintenancePage(
        store: _maintenanceStore,
        vehicles: activeVehicles,
        vehicleId: _selectedVehicleId,
        api: _api,
        access: _access,
        onSync: _syncNow,
        onChanged: () => setState(() {}),
      ),
      PlanTripPage(api: _api, cache: _mapCache),
      TelemetryPage(
        api: _api,
        vehicle: _vehicleStore.vehicles
            .where((vehicle) =>
                vehicle.id == _selectedVehicleId && vehicle.isActive)
            .firstOrNull,
        access: _access,
      ),
      CommunityMapPage(
          api: _api,
          signedIn: _hasSession,
          isModerator: _canModerateMap,
          cache: _mapCache),
      _canModerateMap
          ? MapModerationPage(api: _api, isModerator: true)
          : const SizedBox.shrink(),
      _canViewTracking
          ? TrackingPage(api: TrackerApi(MapApi(_api)))
          : const SizedBox.shrink(),
      _canViewAnalytics
          ? AnalyticsPage(
              fuel: _fuelStore.records,
              services: _maintenanceStore.records,
              trips: _tripStore.trips,
              vehicles: _vehicleStore.vehicles,
              currency: _currency,
              api: _hasSession ? _api : null,
              canExport: _access.can(Permission.analyticsExport),
              canCosts: _access.can(Permission.costsView),
              canFuelAlerts: _access.can(Permission.fuelAlerts),
            )
          : const SizedBox.shrink(),
    ];
    // A staff-only page index is never shown to a non-moderator (e.g. after sign-out).
    final safeIndex = ((_selectedIndex == 8 && !_canModerateMap) ||
            (_selectedIndex == 9 && !_canViewTracking) ||
            (_selectedIndex == 10 && !_canViewAnalytics))
        ? 0
        : _selectedIndex;

    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          // WhatsApp-style: the app name only on Overview, otherwise the page name.
          const {
                1: 'Vehicles',
                2: 'Fuel',
                3: 'Trips',
                4: 'Service',
                5: 'Plan trip',
                6: 'Telemetry',
                7: 'Community map',
                8: 'Map review',
                9: 'Vehicle tracking',
                10: 'Analytics',
              }[safeIndex] ??
              'Fuel & Maintenance',
          overflow: TextOverflow.ellipsis,
        ),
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
          ValueListenableBuilder<int>(
            valueListenable: MediaOutbox.instance.waiting,
            builder: (_, uploads, __) => SyncStatusButton(
              problems: _syncProblems,
              state: _syncing
                  ? SyncState.syncing
                  : !_isOnline
                      ? SyncState.offline
                      : _syncProblems.isNotEmpty
                          ? SyncState.problem
                          : (_pendingSyncCount > 0 || uploads > 0)
                          ? SyncState.pending
                          : SyncState.synced,
              pendingRecords: _pendingSyncCount,
              pendingUploads: uploads,
              lastSynced: _lastSyncedAt,
              signedIn: _hasSession,
              onSync: _syncNow,
            ),
          ),
          if (_hasSession)
            IconButton(
              tooltip: 'Notifications',
              onPressed: _openNotifications,
              icon: ValueListenableBuilder<int>(
                valueListenable: NotificationInbox.instance.unread,
                builder: (_, count, __) => Badge(
                  isLabelVisible: count > 0,
                  label: Text(count > 9 ? '9+' : '$count'),
                  child: const Icon(Icons.notifications_outlined),
                ),
              ),
            ),
          // Everything else lives behind the kebab at the far right.
          PopupMenuButton<String>(
            tooltip: 'Menu',
            icon: const Icon(Icons.more_vert),
            onSelected: (value) {
              switch (value) {
                case 'billing':
                  _openBilling();
                  break;
                case 'contributions':
                  _openContributions();
                  break;
                case 'account':
                  _openAccount();
                  break;
                case 'settings':
                  _showSettingsDialog();
                  break;
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(
                value: 'billing',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.workspace_premium_outlined),
                  title: Text('Billing and packages'),
                ),
              ),
              if (_hasSession)
                const PopupMenuItem(
                  value: 'contributions',
                  child: ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(Icons.collections_outlined),
                    title: Text('My contributions'),
                  ),
                ),
              PopupMenuItem(
                value: 'account',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: _hasSession
                      ? ValueListenableBuilder<String?>(
                          valueListenable: ApiService.avatarUrl,
                          builder: (_, url, __) => url == null
                              ? const Icon(Icons.account_circle_outlined)
                              : CircleAvatar(
                                  radius: 12,
                                  backgroundImage: NetworkImage(url)),
                        )
                      : const Icon(Icons.login_outlined),
                  title: Text(_hasSession ? 'Profile' : 'Sign in / Sign up'),
                ),
              ),
              const PopupMenuItem(
                value: 'settings',
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.settings_outlined),
                  title: Text('Settings'),
                ),
              ),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: _mustGoOnline
            ? _CheckInRequired(
                days: _daysSinceCheckIn,
                clockIssue: _clock.tampered,
                syncing: _syncing,
                online: _isOnline,
                onSync: _syncNow)
            : Column(children: [
          if (_checkInOverdue)
            MaterialBanner(
              content: Text(
                  "You haven't synced in $_daysSinceCheckIn days. Connect to the internet and sync to keep your data backed up."),
              leading: const Icon(Icons.cloud_off_outlined),
              actions: [
                TextButton(
                    onPressed: _syncing ? null : _syncNow,
                    child: const Text('Sync now')),
              ],
            ),
          Expanded(child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          switchInCurve: Curves.easeOutCubic,
          child: KeyedSubtree(
            key: ValueKey(safeIndex),
            child: pages[safeIndex],
          ),
        )),
        ]),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          decoration: BoxDecoration(
            color: scheme.surface,
            border: Border(
              top: BorderSide(color: scheme.outlineVariant),
            ),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: SizedBox(
            height: 68,
            child: Row(
              children: [
                _buildNavDestination(
                  pageIndex: 0,
                  label: 'Overview',
                  outlinedIcon: Icons.dashboard_outlined,
                  filledIcon: Icons.dashboard_rounded,
                ),
                _buildNavDestination(
                  pageIndex: 1,
                  label: 'Vehicles',
                  outlinedIcon: Icons.directions_car_outlined,
                  filledIcon: Icons.directions_car_rounded,
                ),
                _buildCenterMoreDestination(),
                _buildNavDestination(
                  pageIndex: 2,
                  label: 'Fuel',
                  outlinedIcon: Icons.local_gas_station_outlined,
                  filledIcon: Icons.local_gas_station_rounded,
                ),
                _buildNavDestination(
                  pageIndex: 4,
                  label: 'Service',
                  outlinedIcon: Icons.build_outlined,
                  filledIcon: Icons.build_rounded,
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

class _MoreSheetTile extends StatelessWidget {
  const _MoreSheetTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.scheme,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final ColorScheme scheme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      margin: const EdgeInsets.only(bottom: 10),
      padding: EdgeInsets.zero,
      color: selected ? scheme.primaryContainer : scheme.surface,
      borderColor: selected ? scheme.primary : scheme.outlineVariant,
      onTap: onTap,
      child: ListTile(
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: selected
                ? scheme.primary
                : scheme.primary.withOpacity(0.12),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            icon,
            color: selected ? scheme.onPrimary : scheme.primary,
          ),
        ),
        title: Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            color: selected ? scheme.onPrimaryContainer : scheme.onSurface,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: TextStyle(
            color: selected
                ? scheme.onPrimaryContainer.withOpacity(0.85)
                : scheme.onSurfaceVariant,
          ),
        ),
        trailing: Icon(
          selected ? Icons.check_circle_rounded : Icons.chevron_right_rounded,
          color: selected ? scheme.primary : scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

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
  final Future<void> Function(Map<String, dynamic> profile, bool registered)
      onAuthenticated;

  @override
  State<_AccountDialog> createState() => _AccountDialogState();
}

class _AccountDialogState extends State<_AccountDialog> {
  final _username = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _registering = false;
  Uint8List? _pictureBytes;
  bool _acceptedTerms = false;
  String _pictureName = 'avatar.jpg';
  bool _submitting = false;
  bool _obscurePassword = true;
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
    if (_registering && !_acceptedTerms) {
      setState(() => _error =
          'Please accept the Terms of Service, Privacy Policy and Community Guidelines to continue.');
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
      var profile = user is Map
          ? Map<String, dynamic>.from(user)
          : <String, dynamic>{'username': username};
      if (_registering && _pictureBytes != null) {
        try {
          profile['avatar_url'] =
              await widget.api.uploadAvatar(_pictureBytes!, _pictureName);
        } catch (_) {} // the picture is optional; they can add it later from the profile
      }
      await widget.onAuthenticated(
        profile,
        _registering,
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
                decoration: const InputDecoration(
                  labelText: 'Username',
                  prefixIcon: Icon(Icons.person_outline),
                ),
              ),
              if (_registering) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              TextField(
                controller: _password,
                obscureText: _obscurePassword,
                textInputAction:
                    _registering ? TextInputAction.next : TextInputAction.done,
                decoration: InputDecoration(
                  labelText: 'Password',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(_obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined),
                    onPressed: () =>
                        setState(() => _obscurePassword = !_obscurePassword),
                  ),
                ),
                onSubmitted: (_) => _registering ? null : _submit(),
              ),
              if (_registering) ...[
                const SizedBox(height: 12),
                TextField(
                  controller: _confirmation,
                  obscureText: _obscurePassword,
                  decoration: const InputDecoration(
                    labelText: 'Confirm password',
                    prefixIcon: Icon(Icons.lock_outline),
                  ),
                  onSubmitted: (_) => _submit(),
                ),
              ],
              if (_registering) ...[
                const SizedBox(height: 12),
                Row(children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundImage:
                        _pictureBytes == null ? null : MemoryImage(_pictureBytes!),
                    child: _pictureBytes == null
                        ? const Icon(Icons.person_outline)
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _submitting
                          ? null
                          : () async {
                              final file = await ImagePicker().pickImage(
                                  source: ImageSource.gallery,
                                  maxWidth: 1024,
                                  imageQuality: 85);
                              if (file == null) return;
                              final bytes = await file.readAsBytes();
                              if (mounted) {
                                setState(() {
                                  _pictureBytes = bytes;
                                  _pictureName = file.name;
                                });
                              }
                            },
                      child: Text(_pictureBytes == null
                          ? 'Add a profile picture (optional)'
                          : 'Change picture'),
                    ),
                  ),
                ]),
                const SizedBox(height: 12),
                Text(
                  'New accounts start on the Free package. You can upgrade any time.',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  dense: true,
                  value: _acceptedTerms,
                  onChanged: _submitting ? null : (v) => setState(() => _acceptedTerms = v ?? false),
                  title: const Text('I have read and accept the documents below.'),
                ),
                Wrap(spacing: 4, children: [
                  for (final (slug, title) in legalDocuments)
                    TextButton(
                      style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
                      onPressed: () => openLegal(context, widget.api, slug),
                      child: Text(title),
                    ),
                ]),
              ],
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              const SizedBox(height: 6),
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
  final String _newId = 'custom-${DateTime.now().microsecondsSinceEpoch}';
  final List<(XFile, Uint8List)> _newPhotos = [];
  final Set<String> _removedPhotoIds = {};

  String get _vehicleId => widget.vehicle?.id ?? _newId;

  Future<void> _pickPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.photo_camera_outlined),
            title: const Text('Take a photo'),
            onTap: () => Navigator.pop(ctx, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined),
            title: const Text('Choose from gallery'),
            onTap: () => Navigator.pop(ctx, ImageSource.gallery),
          ),
        ]),
      ),
    );
    if (source == null) return;
    final file = await ImagePicker()
        .pickImage(source: source, maxWidth: 1400, imageQuality: 85);
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (mounted) setState(() => _newPhotos.add((file, bytes)));
  }

  Widget _photoPicker() {
    final saved = [
      for (final e in VehiclePhotos.instance.of(_vehicleId))
        if (!_removedPhotoIds.contains(e.id)) e
    ];
    final total = saved.length + _newPhotos.length;
    Widget thumb(Widget image, VoidCallback onRemove) => Stack(children: [
          ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: SizedBox(width: 72, height: 72, child: image)),
          Positioned(
            right: 0,
            top: 0,
            child: GestureDetector(
              onTap: onRemove,
              child: const CircleAvatar(
                  radius: 10,
                  backgroundColor: Colors.black54,
                  child: Icon(Icons.close, size: 14, color: Colors.white)),
            ),
          ),
        ]);
    return Wrap(spacing: 8, runSpacing: 8, children: [
      for (final e in saved)
        thumb(Image.file(File(e.path), fit: BoxFit.cover),
            () => setState(() => _removedPhotoIds.add(e.id))),
      for (final (i, p) in _newPhotos.indexed)
        thumb(Image.memory(p.$2, fit: BoxFit.cover),
            () => setState(() => _newPhotos.removeAt(i))),
      if (total < VehiclePhotos.maxPerVehicle)
        OutlinedButton.icon(
          onPressed: _pickPhoto,
          icon: const Icon(Icons.add_a_photo_outlined),
          label: Text(total == 0 ? 'Add photos' : 'Add another'),
        ),
    ]);
  }

  late final TextEditingController _nameController;
  late final TextEditingController _plateController;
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
    _plateController = TextEditingController(text: vehicle?.licensePlate ?? '');
    _makeController = TextEditingController(text: vehicle?.manufacturer ?? '');
    _modelController = TextEditingController(text: vehicle?.model ?? '');
    _yearController = TextEditingController(
      text: '${vehicle?.year ?? DateTime.now().year}',
    );
    _engineController = TextEditingController(text: vehicle?.engine ?? '');
    _tankController = TextEditingController(
      text: _unitText(Units.current.volumeValue(vehicle?.tankCapacityLitres ?? 50)),
    );
    _consumptionController = TextEditingController(
      text: _unitText(Units.current.consumptionValue(vehicle?.referenceConsumption ?? 8) ?? 0),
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
    _plateController.dispose();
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
    // Sanitize and validate all inputs
    final name = _nameController.text.trim();
    final plate = LocalVehicleStore.normalizePlate(_plateController.text);
    final make = _makeController.text.trim();
    final model = _modelController.text.trim();
    final yearText = _yearController.text.trim();
    final engine = _engineController.text.trim();
    final tankText = _tankController.text.trim();
    final consumptionText = _consumptionController.text.trim();
    final seatsText = _seatsController.text.trim();
    final payloadText = _payloadController.text.trim();

    String? error;

    // Name validation
    if (name.isEmpty) {
      error = 'Enter a vehicle name.';
    } else if (name.length > 100) {
      error = 'Vehicle name is too long (max 100 characters).';
    }

    // Year validation
    final currentYear = DateTime.now().year;
    int? year;
    if (yearText.isNotEmpty) {
      year = int.tryParse(yearText);
      if (year == null || year < 1900 || year > currentYear + 1) {
        error = 'Enter a valid year (1900-${currentYear + 1}).';
      }
    } else {
      year = currentYear;
    }

    // Tank validation
    final shownTank = double.tryParse(tankText);
    final tank = shownTank == null ? null : Units.current.toLitres(shownTank);
    if (tank == null || tank <= 0) {
      error = 'Tank capacity must be greater than 0.';
    } else if (tank > 500) {
      error = 'Tank capacity seems too high.';
    }

    // Consumption validation
    final shownConsumption = double.tryParse(consumptionText);
    final consumption = shownConsumption == null
        ? null
        : Units.current.toLPer100Km(shownConsumption);
    if (consumption == null || consumption <= 0) {
      error = 'Reference consumption must be greater than 0.';
    } else if (consumption > 100) {
      error = 'Consumption seems too high.';
    }

    // Seats validation
    int? seats;
    if (seatsText.isNotEmpty) {
      seats = int.tryParse(seatsText);
      if (seats == null || seats < 1 || seats > 20) {
        error = 'Seats must be between 1 and 20.';
      }
    }

    // Payload validation
    double? payload;
    if (payloadText.isNotEmpty) {
      payload = double.tryParse(payloadText);
      if (payload == null || payload < 0) {
        error = 'Payload capacity must be 0 or greater.';
      } else if (payload > 50000) {
        error = 'Payload capacity seems too high (max 50000 kg).';
      }
    }

    // Sanitize text fields (limit length, remove control chars)
    final sanitizedName = _sanitizeInput(name, 100);
    final sanitizedMake = _sanitizeInput(make, 50);
    final sanitizedModel = _sanitizeInput(model, 50);
    final sanitizedEngine = _sanitizeInput(engine, 50);

    if (error != null) {
      setState(() => _error = error);
      return;
    }

    final existing = widget.vehicle;
    final vehicle = Vehicle(
      id: existing?.id ?? _newId,
      name: sanitizedName,
      type: _type,
      manufacturer: sanitizedMake,
      model: sanitizedModel,
      year: year!,
      engine: sanitizedEngine,
      fuelType: _fuelType,
      tankCapacityLitres: tank!,
      referenceConsumption: consumption!,
      seatingCapacity: seats,
      payloadCapacityKg: payload,
      isActive: existing?.isActive ?? true,
      licensePlate: plate,
    );
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(vehicle);
      for (final id in _removedPhotoIds) {
        await VehiclePhotos.instance.remove(vehicle.id, id);
      }
      for (final p in _newPhotos) {
        await VehiclePhotos.instance.add(vehicle.id, p.$1);
      }
      if (mounted) Navigator.of(context).pop();
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Could not save this vehicle: $error');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String _sanitizeInput(String input, int maxLength) {
    // Remove control characters and limit length
    final sanitized = input.replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '');
    return sanitized.length > maxLength ? sanitized.substring(0, maxLength) : sanitized;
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
                _photoPicker(),
                const SizedBox(height: 16),
                TextField(
                  controller: _nameController,
                  decoration: const InputDecoration(labelText: 'Vehicle name'),
                  textCapitalization: TextCapitalization.words,
                  maxLength: 100,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _plateController,
                  decoration: const InputDecoration(
                    labelText: 'Number plate',
                    hintText: 'e.g. UAA 001A',
                  ),
                  textCapitalization: TextCapitalization.characters,
                  maxLength: 20,
                ),
                const SizedBox(height: 12),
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
                const SizedBox(height: 8),
                ExpansionTile(
                  tilePadding: EdgeInsets.zero,
                  title: const Text('Specifications'),
                  children: [
                    const SizedBox(height: 8),
                    TextField(
                      controller: _makeController,
                      decoration: const InputDecoration(labelText: 'Make'),
                      maxLength: 50,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _modelController,
                      decoration: const InputDecoration(labelText: 'Model'),
                      maxLength: 50,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _yearController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Year'),
                      maxLength: 4,
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _engineController,
                      decoration: const InputDecoration(labelText: 'Engine'),
                      maxLength: 50,
                    ),
                    const SizedBox(height: 12),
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
                    const SizedBox(height: 12),
                    TextField(
                      controller: _tankController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Tank capacity',
                        suffixText: Units.current.volumeUnit,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _consumptionController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: InputDecoration(
                        labelText: 'Reference consumption',
                        suffixText: Units.current.consumptionUnit,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _seatsController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(labelText: 'Seats'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _payloadController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Payload capacity',
                        suffixText: 'kg',
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ),
                if (_error != null) ...[
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _error!,
                      style:
                          TextStyle(color: Theme.of(context).colorScheme.error),
                    ),
                  ),
                ],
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

/// A one-tap shortcut on the Overview. Built from the user's rights, so a role that cannot do
/// something never sees a tile for it.
class _QuickAction {
  const _QuickAction(this.icon, this.title, this.subtitle, this.onTap);
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
}

class _DashboardContent extends StatelessWidget {
  const _DashboardContent({
    required this.actions,
    required this.onOpenService,
    required this.vehicleCount,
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
    required this.error,
    required this.onRefresh,
  });

  final List<_QuickAction> actions;
  final VoidCallback? onOpenService;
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
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final fuelCost = _summaryNumber(
      summary?['fuel']?['this_month_cost'],
      totalFuelCost,
    );

    // Show skeleton while loading
    if (loading) {
      return PullToRefresh(
        onRefresh: onRefresh,
        child: ListView(
          padding: const EdgeInsets.all(20),
          physics: const AlwaysScrollableScrollPhysics(),
          children: const [
            SkeletonDashboard(),
          ],
        ),
      );
    }

    return PullToRefresh(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.all(20),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          Text(
            userName == null
                ? _timeBasedGreeting(DateTime.now())
                : '${_timeBasedGreeting(DateTime.now())}, $userName',
            style: Theme.of(context).textTheme.headlineMedium,
          ),
          const SizedBox(height: 4),
          Text(
            'Your vehicle costs at a glance',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          if (vehicles.isNotEmpty) ...[
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              isExpanded: true,
              value: vehicles.any((v) => v.id == selectedVehicleId)
                  ? selectedVehicleId
                  : vehicles.first.id,
              decoration: const InputDecoration(
                labelText: 'Active vehicle',
                prefixIcon: Icon(Icons.directions_car_outlined),
              ),
              items: vehicles
                  .map((vehicle) => DropdownMenuItem(
                        value: vehicle.id,
                        child: Text(vehicle.label, overflow: TextOverflow.ellipsis),
                      ))
                  .toList(),
              onChanged: onVehicleSelected,
            ),
          ],
          if (error != null) ...[
            const SizedBox(height: 8),
            Text(error!, style: Theme.of(context).textTheme.bodySmall),
          ],
          const SizedBox(height: 18),
          HeroCard(
            eyebrow: summary == null ? 'Recorded fuel spend' : 'Fuel this month',
            title: '$currency ${fuelCost.toStringAsFixed(0)}',
            caption: '$vehicleCount vehicle${vehicleCount == 1 ? '' : 's'} • '
                '$fuelCount fill-up${fuelCount == 1 ? '' : 's'} logged',
            trailing: Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.14),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(Icons.insights_rounded,
                  color: Colors.white, size: 26),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: StatTile(
                  label: 'Average cost ${Units.current.pricePerVolumeUnit}',
                  value: averageFuelCostPerLitre == 0
                      ? '--'
                      : '$currency ${Units.current.pricePerVolumeValue(averageFuelCostPerLitre).toStringAsFixed(2)}',
                  icon: Icons.local_gas_station_outlined,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: StatTile(
                  label: summary != null ? 'Trips this month' : 'Tracked fleet',
                  value: summary != null
                      ? '${summary?['trips']?['month_count'] ?? 0}'
                      : '$vehicleCount',
                  icon: Icons.route_outlined,
                  tint: AppColors.ok,
                ),
              ),
            ],
          ),
          if (summary != null) ...[
            const SizedBox(height: 12),
            StatTile(
              label: 'Maintenance this month',
              value:
                  '$currency ${_summaryNumber(summary?['maintenance']?['this_month_cost'], 0).toStringAsFixed(2)}',
              icon: Icons.build_outlined,
              tint: AppColors.warn,
            ),
          ],
          if (actions.isNotEmpty) ...[
            const SectionHeader('Next actions'),
            SizedBox(
              height: 124,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.none,
                itemCount: actions.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (context, index) {
                  final action = actions[index];
                  return SizedBox(
                    width: 148,
                    child: AppCard(
                      padding: const EdgeInsets.all(12),
                      onTap: action.onTap,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Icon(action.icon,
                              color: Theme.of(context).colorScheme.primary),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(action.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleSmall
                                      ?.copyWith(fontWeight: FontWeight.w700)),
                              Text(action.subtitle,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context).textTheme.bodySmall),
                            ],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
          if (reminders.isNotEmpty) ...[
            const SectionHeader('Service reminders'),
            for (final reminder in reminders)
              AppCard(
                padding: EdgeInsets.zero,
                onTap: onOpenService,
                child: ListTile(
                  leading: const Icon(Icons.event_note_outlined),
                  title: Text(
                      (reminder['service_type'] ?? 'Service reminder').toString()),
                  subtitle: Text(_reminderSummary(reminder)),
                  trailing:
                      onOpenService == null ? null : const Icon(Icons.chevron_right),
                ),
              ),
          ],
        ],
      ),
    );
  }
}

String _unitText(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

double _summaryNumber(dynamic value, double fallback) =>
    double.tryParse('$value') ?? fallback;

String _reminderSummary(Map<String, dynamic> reminder) {
  final status =
      (reminder['computed_status'] ?? reminder['status'] ?? 'upcoming')
          .toString();
  final remainingKm = reminder['km_remaining'];
  if (remainingKm != null) return '$status • ${Units.current.distance(num.tryParse('$remainingKm') ?? 0)} remaining';
  final dueDate = reminder['due_date'];
  return dueDate == null ? status : '$status • due $dueDate';
}

class _FuelContent extends StatefulWidget {
  const _FuelContent({
    required this.records,
    required this.trips,
    required this.vehicles,
    required this.selectedVehicleId,
    required this.currency,
    this.onAdd,
    this.onEdit,
    this.onDelete,
    this.onRefresh,
  });
  final List<FuelRecord> records;
  final List<domain.Trip> trips;
  final List<Vehicle> vehicles;
  final String? selectedVehicleId;
  final String currency;
  final VoidCallback? onAdd;
  final void Function(FuelRecord record)? onEdit;
  final void Function(FuelRecord record)? onDelete;
  final Future<void> Function()? onRefresh;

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

    final scheme = Theme.of(context).colorScheme;

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
          Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<String>(
                  value: widget.vehicles
                          .any((vehicle) => vehicle.id == _vehicleFilter)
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
                          child: Text(vehicle.label,
                              overflow: TextOverflow.ellipsis),
                        )),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _vehicleFilter = value);
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<String>(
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
              ),
            ],
          ),
            ],
          ),
        ),
        Expanded(
          child: PullToRefresh(
            onRefresh: widget.onRefresh ?? () async {},
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 96),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
          FuelAlertsCard(
            anomalies: detectAllFuelAnomalies(
              widget.vehicles.where((v) => _vehicleFilter == _allVehicles || v.id == _vehicleFilter),
              widget.records,
              widget.trips,
              days: 90,
            ),
            currency: widget.currency,
          ),
          Text(
            records.isEmpty
                ? 'No fuel purchases match these filters.'
                : '${records.length} purchase${records.length == 1 ? '' : 's'} shown.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          const SizedBox(height: 16),
          if (records.isEmpty)
            EmptyListState(
              icon: Icons.local_gas_station_outlined,
              title: 'No fuel records',
              message: widget.vehicles.isEmpty
                  ? 'Add a vehicle first, then log your first fuel purchase.'
                  : 'Log a fuel purchase to start tracking consumption.',
              onRefresh: widget.onRefresh,
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              itemCount: records.length,
              separatorBuilder: (context, index) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                final record = records[index];
                return AppCard(
                  padding: EdgeInsets.zero,
                  child: ListTile(
                    onTap: () => showDetailsSheet(
                      context,
                      title: 'Fill-up',
                      subtitle:
                          '${widget.currency} ${record.cost.toStringAsFixed(2)}',
                      rows: [
                        (
                          'Date',
                          record.filledAt?.toLocal().toString().split('.').first
                        ),
                        (
                          'Vehicle',
                          widget.vehicles
                              .where((v) => v.id == record.vehicleId)
                              .firstOrNull
                              ?.name
                        ),
                        ('Quantity', Units.current.volume(record.litres)),
                        (
                          'Price per litre',
                          '${widget.currency} ${Units.current.pricePerVolume(record.costPerLitre)}'
                        ),
                        (
                          'Total cost',
                          '${widget.currency} ${record.cost.toStringAsFixed(2)}'
                        ),
                        (
                          'Odometer',
                          record.hasOdometer
                              ? Units.current.distance(record.odometer)
                              : null
                        ),
                        ('Station', record.station),
                        ('Receipt reference', record.receiptReference),
                        ('Notes', record.notes),
                      ],
                      actions: [
                        if (widget.onEdit != null)
                          DetailsAction('Edit', () => widget.onEdit!(record)),
                        if (widget.onDelete != null)
                          DetailsAction('Delete', () => widget.onDelete!(record),
                              danger: true),
                      ],
                    ),
                    leading: Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: scheme.primary.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(Icons.local_gas_station_rounded,
                          color: scheme.primary),
                    ),
                    title: Text(
                      '${Units.current.volume(record.litres)} • ${widget.currency} ${record.cost.toStringAsFixed(2)}',
                    ),
                    subtitle: Text(
                      '${widget.vehicles.where((vehicle) => vehicle.id == record.vehicleId).firstOrNull?.name ?? 'Vehicle'} • '
                      '${record.filledAt?.toLocal().toString().split('.').first ?? 'Date unavailable'}\n'
                      '${record.hasOdometer ? 'Odometer: ${Units.current.distance(record.odometer)} • ' : ''}'
                      '${widget.currency} ${Units.current.pricePerVolume(record.costPerLitre)}',
                    ),
                    isThreeLine: true,
                    trailing: (widget.onEdit == null && widget.onDelete == null)
                        ? null
                        : PopupMenuButton<String>(
                            tooltip: 'Edit or delete',
                            onSelected: (value) {
                              if (value == 'edit') widget.onEdit?.call(record);
                              if (value == 'delete') widget.onDelete?.call(record);
                            },
                            itemBuilder: (context) => [
                              if (widget.onEdit != null)
                                const PopupMenuItem(
                                    value: 'edit', child: Text('Edit')),
                              if (widget.onDelete != null)
                                const PopupMenuItem(
                                    value: 'delete', child: Text('Delete')),
                            ],
                          ),
                  ),
                );
              },
            ),
          if (records.isNotEmpty) const SizedBox(height: 8),
          if (widget.onAdd == null)
            const _ReadOnlyMessage(
              message: 'Your role can view fuel records but not log new ones.',
            ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _VehiclesContent extends StatelessWidget {
  const _VehiclesContent({
    required this.vehicles,
    required this.priceFor,
    required this.currency,
    this.onAdd,
    this.onEdit,
    this.onDeactivate,
    this.onReactivate,
    this.onPermanentDelete,
    this.onRefresh,
  });
  final List<Vehicle> vehicles;
  final double Function(Vehicle) priceFor;
  final String currency;
  final VoidCallback? onAdd;
  final ValueChanged<Vehicle>? onEdit;
  final Future<void> Function(Vehicle)? onDeactivate;
  final Future<void> Function(Vehicle)? onReactivate;
  final Future<void> Function(Vehicle)? onPermanentDelete;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final activeVehicles = vehicles.where((vehicle) => vehicle.isActive).toList();
    final inactiveVehicles = vehicles.where((vehicle) => !vehicle.isActive).toList();
    final scheme = Theme.of(context).colorScheme;

    return PullToRefresh(
      onRefresh: onRefresh ?? () async {},
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          if (vehicles.isEmpty)
            EmptyListState(
              icon: Icons.directions_car_outlined,
              title: 'No vehicles yet',
              message: 'Add your first vehicle to start tracking fuel and maintenance.',
              onRefresh: onRefresh,
            )
          else
            Column(
              children: [
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.zero,
                  itemCount: activeVehicles.length,
                  separatorBuilder: (context, index) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    final vehicle = activeVehicles[index];
                    return AppCard(
                      padding: EdgeInsets.zero,
                      child: ListTile(
                        leading: VehiclePhoto(
                          vehicleId: vehicle.id,
                          size: 44,
                          fallback: Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: scheme.primary.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(_vehicleIcon(vehicle.type), color: scheme.primary),
                          ),
                        ),
                        title: Text(vehicle.name),
                        subtitle: Text(
                          '${vehicle.licensePlate == null ? '' : 'Plate: ${vehicle.licensePlate}\n'}'
                          '${vehicle.type.label} • ${vehicle.engine}\n'
                          '${vehicle.odometerKm == null ? '' : 'Odometer: ${Units.current.distance(vehicle.odometerKm!)}${vehicle.odometerIsEstimated ? ' (estimated)' : ''}\n'}'
                          '${vehicle.specificationSummary}\n'
                          'Range: ${Units.current.distance(vehicle.estimatedRangeKm)} '
                          '• Full tank: $currency ${vehicle.fullTankCost(priceFor(vehicle)).toStringAsFixed(2)}',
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
                    );
                  },
                ),
                if (inactiveVehicles.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  const SectionHeader('Inactive vehicles'),
                  Text(
                    'Their logs are kept. Reactivate a vehicle to use it again.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: EdgeInsets.zero,
                    itemCount: inactiveVehicles.length,
                    separatorBuilder: (context, index) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final vehicle = inactiveVehicles[index];
                      return AppCard(
                        padding: EdgeInsets.zero,
                        child: ListTile(
                          leading: VehiclePhoto(
                            vehicleId: vehicle.id,
                            size: 42,
                            fallback: Container(
                              width: 42,
                              height: 42,
                              decoration: BoxDecoration(
                                color: scheme.outlineVariant.withOpacity(0.5),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(Icons.directions_car_outlined,
                                  color: scheme.onSurfaceVariant),
                            ),
                          ),
                          title: Text(vehicle.name),
                          subtitle: Text(
                            '${vehicle.licensePlate == null ? '' : '${vehicle.licensePlate} • '}'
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
                      );
                    },
                  ),
                ],
              ],
            ),
          if (onAdd == null) ...[
            const SizedBox(height: 12),
            const _ReadOnlyMessage(
              message: 'Your role can view vehicles but not add new ones.',
            ),
          ],
        ],
      ),
    );
  }
}

class _ReadOnlyMessage extends StatelessWidget {
  const _ReadOnlyMessage({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Icon(Icons.lock_outline,
                size: 16,
                color: Theme.of(context).colorScheme.onSurfaceVariant),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodySmall,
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

/// Shown instead of the app when a paid package has not checked in for 30 days.
class _CheckInRequired extends StatelessWidget {
  const _CheckInRequired({
    required this.days,
    required this.clockIssue,
    required this.syncing,
    required this.online,
    required this.onSync,
  });

  final int days;
  final bool clockIssue;
  final bool syncing;
  final bool online;
  final VoidCallback onSync;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_sync_outlined, size: 56),
            const SizedBox(height: 16),
            Text('Go online to continue',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              clockIssue
                  ? "This phone's date and time look wrong. Connect to the internet and sync to confirm them. Your offline records are safe on this phone."
                  : "This phone hasn't synced in $days days. Your package needs a periodic online check, and your offline records stay safe on this phone. Connect to the internet and sync to continue.",
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: syncing ? null : onSync,
              icon: syncing
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.sync),
              label: Text(online ? 'Sync now' : 'Waiting for connection'),
            ),
          ]),
        ),
      );
}


/// Shown instead of the app on rooted / jailbroken phones.
class _BlockedApp extends StatelessWidget {
  const _BlockedApp();

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        home: const Scaffold(
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.gpp_bad_outlined, size: 56),
                  SizedBox(height: 16),
                  Text('This device is not supported',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
                  SizedBox(height: 8),
                  Text(
                    'To protect your data and your account, the app does not run on rooted or jailbroken phones. Use a standard device, or the web app.',
                    textAlign: TextAlign.center,
                  ),
                ]),
              ),
            ),
          ),
        ),
      );
}
