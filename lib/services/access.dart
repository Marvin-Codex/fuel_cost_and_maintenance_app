/// Permissions the backend catalog defines (`backend/access/permissions_catalog.py`).
/// The API stays the only authority; this exists so the UI can hide an action
/// instead of offering a tap that is guaranteed to fail.
class Permission {
  const Permission(this.code, this.label);

  final String code;
  final String label;

  static const view = Permission('vehicles.view', 'View vehicles');
  static const analyticsView = Permission('analytics.view', 'View analytics');
  static const analyticsExport =
      Permission('analytics.export', 'Export analytics reports');
  static const telemetryManage =
      Permission('telemetry.manage', 'Manage vehicle gateways');
  static const add = Permission('vehicles.add', 'Add vehicles');
  static const edit = Permission('vehicles.edit', 'Edit vehicles');
  static const delete = Permission('vehicles.delete', 'Delete vehicles');
  static const assign = Permission('vehicles.assign', 'Assign vehicles');
  static const fuelView = Permission('fuel.view', 'View fuel records');
  static const fuelAdd = Permission('fuel.add', 'Log fuel purchases');
  static const fuelEdit = Permission('fuel.edit', 'Edit fuel records');
  static const fuelDelete = Permission('fuel.delete', 'Delete fuel records');
  static const maintenanceView =
      Permission('maintenance.view', 'View service records');
  static const maintenanceAdd = Permission('maintenance.add', 'Log service');
  static const maintenanceDelete =
      Permission('maintenance.delete', 'Delete service records');
  static const maintenanceEdit =
      Permission('maintenance.edit', 'Edit service records');
  static const tripsView = Permission('trips.view', 'View trips');
  static const tripsAdd = Permission('trips.add', 'Record trips');
  static const tripsEdit = Permission('trips.edit', 'Edit and share trips');
  static const membersManage =
      Permission('members.manage', 'Invite and remove members');
  static const workspaceManage =
      Permission('workspace.manage', 'Manage workspace settings');
  static const billingManage = Permission('billing.manage', 'Manage billing');
  static const costsView =
      Permission('costs.view', 'Per-vehicle cost dashboard');
  static const fuelAlerts = Permission('fuel.alerts', 'Fuel anomaly alerts');
  static const tripsShare = Permission('trips.share', 'Share trips with a link');
  static const remindersPush =
      Permission('reminders.push', 'Push reminders');
  static const predictionsUse =
      Permission('predictions.use', 'Fuel predictions');
}

/// A seeded role. Keys match `backend/access/defaults.py`. Workspaces may add
/// their own custom roles on top of these.
class RolePreset {
  const RolePreset(this.key, this.name, this.permissions);

  final String key;
  final String name;
  final List<Permission> permissions;

  bool has(String code) => permissions.any((p) => p.code == code);
}

const _viewerRole = RolePreset('viewer', 'Viewer', [
  Permission.view,
  Permission.fuelView,
  Permission.maintenanceView,
  Permission.tripsView,
]);

const _staffRole = RolePreset('staff', 'Driver / Operator', [
  Permission.view,
  Permission.fuelView,
  Permission.tripsView,
]);

const _memberRole = RolePreset('member', 'Member', [
  Permission.view,
  Permission.add,
  Permission.edit,
  Permission.fuelView,
  Permission.fuelAdd,
  Permission.maintenanceView,
  Permission.maintenanceAdd,
  Permission.tripsView,
  Permission.tripsAdd,
  Permission.tripsEdit,
  Permission.costsView,
  Permission.fuelAlerts,
  Permission.tripsShare,
  Permission.remindersPush,
]);

const _adminPermissions = <Permission>[
  Permission.view,
  Permission.add,
  Permission.edit,
  Permission.delete,
  Permission.assign,
  Permission.fuelView,
  Permission.fuelAdd,
  Permission.maintenanceView,
  Permission.maintenanceAdd,
  Permission.maintenanceEdit,
  Permission.tripsView,
  Permission.tripsAdd,
  Permission.tripsEdit,
  Permission.membersManage,
  Permission.costsView,
  Permission.fuelAlerts,
  Permission.tripsShare,
  Permission.remindersPush,
];

const _adminRole = RolePreset('admin', 'Administrator', _adminPermissions);

const _ownerRole = RolePreset('owner', 'Owner', [
  ..._adminPermissions,
  Permission.workspaceManage,
  Permission.billingManage,
]);

/// Platform roles, seeded once at install.
const List<RolePreset> rolePresets = [
  _ownerRole,
  _adminRole,
  _memberRole,
  _staffRole,
  _viewerRole,
];

/// The rights this user holds in the workspace they are working in.
///
/// Built from the server's snapshot (`GET /api/v1/auth/me/access/`), never
/// guessed from a role name: roles can be edited per workspace and a user may
/// hold one-off grants or denies.
class Access {
  const Access._({
    required this.workspaceName,
    required this.roleLabel,
    required this.planName,
    required this.permissions,
    required this.isSuperuser,
    this.isStaff = false,
    this.vehicleScope = 'all',
    this.assignedVehicleIds = const [],
    this.limits = const {},
    this.readOnlyVehicleIds = const {},
    this.planExpiresAt,
  });

  /// Before the snapshot arrives. `can` is false everywhere so nothing is
  /// offered that the user may not be allowed to do.
  const Access.unknown()
      : workspaceName = null,
        roleLabel = null,
        planName = null,
        permissions = const {},
        isSuperuser = false,
        isStaff = false,
        vehicleScope = 'none',
        assignedVehicleIds = const [],
        limits = const {},
        readOnlyVehicleIds = const {},
        planExpiresAt = null;

  /// No account (or no snapshot yet): the app behaves like the FREE package so a local-only
  /// user sees the same rules a signed-in free user does: core logging, one vehicle.
  const Access.offlineLocal()
      : workspaceName = 'On this device',
        roleLabel = 'Offline',
        planName = 'Free',
        permissions = const {
          'vehicles.view',
          'vehicles.add',
          'vehicles.edit',
          'vehicles.delete',
          'fuel.view',
          'fuel.add',
          'fuel.edit',
          'fuel.delete',
          'maintenance.view',
          'maintenance.add',
          'maintenance.edit',
          'maintenance.delete',
          'trips.view',
          'trips.add',
          'analytics.view',
        },
        isSuperuser = false,
        isStaff = false,
        vehicleScope = 'all',
        assignedVehicleIds = const [],
        limits = const {'vehicles': freeVehicleLimit},
        readOnlyVehicleIds = const {},
        planExpiresAt = null;

  /// The vehicle limit of the seeded free package (`backend/access/defaults.py`).
  static const int freeVehicleLimit = 1;

  final String? workspaceName;
  final String? roleLabel;
  final String? planName;
  final Set<String> permissions;

  /// A Django superuser ignores the plan ceiling and workspace membership — the
  /// same rule the backend applies.
  final bool isSuperuser;

  /// Django staff flag. Together with `isSuperuser` it decides who sees the community
  /// map moderation screen. A UI hint only: the API refuses staff-only calls (403)
  /// for everyone else.
  final bool isStaff;
  bool get isMapModerator => isSuperuser || isStaff;

  /// 'all' (every vehicle in the workspace), 'assigned' (only the vehicles this
  /// user was given) or 'none' (nothing yet).
  final String vehicleScope;
  final List<String> assignedVehicleIds;

  /// Plan limits by key; a missing key or null value means unlimited.
  final Map<String, int?> limits;

  /// Vehicles the package no longer covers: visible, but nothing can be added to them.
  final Set<String> readOnlyVehicleIds;
  final String? planExpiresAt;

  /// Clock used for expiry checks (tests replace it).
  static DateTime Function() clock = DateTime.now;

  /// The permissions of the seeded free package (`CORE` in `backend/access/defaults.py`).
  static const Set<String> freeCodes = {
    'vehicles.view', 'vehicles.add', 'vehicles.edit', 'vehicles.delete',
    'fuel.view', 'fuel.add', 'fuel.edit', 'fuel.delete',
    'trips.view', 'trips.add', 'trips.edit', 'trips.delete',
    'maintenance.view', 'maintenance.add', 'maintenance.edit', 'maintenance.delete',
    'analytics.view', 'servicecentres.view', 'workspace.manage', 'billing.manage',
  };
  static const Map<String, int> freeLimits = {
    'vehicles': freeVehicleLimit, 'members': 1, 'share_links': 0, 'drivers': 0,
  };

  /// Days a phone may stay offline before it must check in with the server.
  static const checkInDays = 30;

  /// On a paid, unexpired package (anything beyond the Free permissions).
  bool get isPaid =>
      !isSuperuser && !isExpired && permissions.any((c) => !freeCodes.contains(c));

  /// The paid period has ended. Judged on the device clock, so it applies even offline,
  /// without waiting for the server to say so: an expired package behaves as Free.
  bool get isExpired {
    if (isSuperuser) return false;
    final end = planExpiresAt == null ? null : DateTime.tryParse(planExpiresAt!);
    return end != null && !clock().toUtc().isBefore(end.toUtc());
  }

  int? limitOf(String key) => isExpired ? (freeLimits[key] ?? 0) : limits[key];

  /// True when [used] already reaches the package limit for [key].
  bool limitReached(String key, int used) {
    final limit = limitOf(key);
    return limit != null && used >= limit;
  }

  /// Read-only: the server said so, or (expired package, any connection) the vehicle falls
  /// beyond the free limit. Pass the active vehicle ids, oldest first, for the local rule.
  bool isVehicleReadOnly(String? vehicleId, {List<String>? activeIdsOldestFirst}) {
    if (vehicleId == null) return false;
    if (readOnlyVehicleIds.contains(vehicleId)) return true;
    if (!isExpired || activeIdsOldestFirst == null) return false;
    final limit = limitOf('vehicles');
    final index = activeIdsOldestFirst.indexOf(vehicleId);
    return limit != null && index >= limit;
  }

  bool can(Permission permission) =>
      isSuperuser ||
      (permissions.contains(permission.code) &&
          (!isExpired || freeCodes.contains(permission.code)));

  bool get canAddVehicle => can(Permission.add);
  bool get canLogFuel => can(Permission.fuelAdd);
  bool get canLogMaintenance => can(Permission.maintenanceAdd);
  bool get canRecordTrip => can(Permission.tripsAdd);

  /// Trips in a vehicle that is not stored. People assigned to specific vehicles may only
  /// record trips in those vehicles (the server enforces the same rule).
  bool get canRecordUnknownVehicle =>
      canRecordTrip && (isSuperuser || vehicleScope == 'all');
  bool get canManageTelemetry => can(Permission.telemetryManage);
  bool get isRestrictedToAssigned => !isSuperuser && vehicleScope == 'assigned';

  /// Which of the workspace's vehicles this user may open.
  List<String> visibleVehicleIds(Iterable<String> workspaceVehicleIds) {
    if (isSuperuser || vehicleScope == 'all') {
      return workspaceVehicleIds.toList();
    }
    if (vehicleScope == 'assigned') {
      final allowed = assignedVehicleIds.toSet();
      return workspaceVehicleIds.where(allowed.contains).toList();
    }
    return const [];
  }

  factory Access.fromSnapshot(Map<String, dynamic> entry) {
    final codes = (entry['permissions'] as List?)?.cast<String>() ?? const [];
    return Access._(
      workspaceName: _string(entry, 'workspace', 'name'),
      roleLabel: _string(entry, 'role', 'name'),
      planName: _string(entry, 'plan', 'name'),
      permissions: codes.toSet(),
      isSuperuser: entry['is_superuser'] == true,
      isStaff: entry['is_staff'] == true,
      vehicleScope: entry['vehicle_scope'] as String? ?? 'all',
      assignedVehicleIds:
          (entry['assigned_vehicle_ids'] as List?)?.cast<String>() ?? const [],
      limits: _limits(entry['limits']),
      readOnlyVehicleIds:
          ((entry['read_only_vehicles'] as List?) ?? const [])
              .map((e) => e.toString())
              .toSet(),
      planExpiresAt: entry['plan_expires_at'] as String?,
    );
  }

  /// Accepts `{key: 3}` or `{key: {limit: 3, used: 1}}`.
  static Map<String, int?> _limits(Object? raw) {
    if (raw is! Map) return const {};
    return {
      for (final e in raw.entries)
        e.key.toString(): switch (e.value) {
          final num n => n.toInt(),
          final Map m => (m['limit'] as num?)?.toInt(),
          _ => null,
        },
    };
  }

  static String? _string(
    Map<String, dynamic> entry,
    String key,
    String field,
  ) =>
      (entry[key] as Map<String, dynamic>?)?[field] as String?;
}

/// Wording for a blocked action. Codes match the API's 403 body so the message
/// is the same one the server gave.
String accessDeniedMessage(String? code) => switch (code) {
      'limit_exceeded' =>
        'Your plan does not cover any more of these. Upgrade to continue.',
      'plan_required' =>
        'This feature is not part of your package. Upgrade to use it.',
      'vehicle_read_only' =>
        'This vehicle is read-only because your package allows fewer vehicles. Upgrade, or deactivate another vehicle.',
      'not_a_member' => 'You are not a member of this workspace.',
      'no_workspace' => 'This account has no workspace yet.',
      'invalid_workspace' => 'That workspace does not exist.',
      _ => 'Your role does not allow this action.',
    };
