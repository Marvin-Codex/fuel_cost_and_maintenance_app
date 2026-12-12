// This is a basic Flutter widget test.
//
// To perform an interaction with a widget in your test, use the WidgetTester
// utility in the flutter_test package. For example, you can send tap and scroll
// gestures. You can also use WidgetTester to find child widgets in the widget
// tree, read text, and verify that the values of widget properties are correct.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fuel_cost_and_maintenance_app/database/app_database.dart'
    show AppDatabase;
import 'package:fuel_cost_and_maintenance_app/main.dart';
import 'package:fuel_cost_and_maintenance_app/models/fuel_record.dart';
import 'package:fuel_cost_and_maintenance_app/models/vehicle.dart';
import 'package:fuel_cost_and_maintenance_app/screens/plan_trip_page.dart';
import 'package:fuel_cost_and_maintenance_app/screens/telemetry_page.dart';
import 'package:fuel_cost_and_maintenance_app/screens/trips_page.dart';
import 'package:fuel_cost_and_maintenance_app/services/access.dart';
import 'package:fuel_cost_and_maintenance_app/services/api_service.dart';
import 'package:fuel_cost_and_maintenance_app/services/local_gps_store.dart';
import 'package:fuel_cost_and_maintenance_app/services/local_trip_store.dart';
import 'package:fuel_cost_and_maintenance_app/services/local_vehicle_store.dart';

void main() {
  test('vehicle calculations use stored specifications', () {
    const vehicle = Vehicle(
      id: 'test',
      name: 'Test car',
      type: VehicleType.car,
      manufacturer: 'Test',
      model: 'Model',
      year: 2024,
      engine: '1.0L petrol',
      fuelType: 'Petrol',
      tankCapacityLitres: 50,
      referenceConsumption: 5,
    );

    expect(vehicle.estimatedRangeKm, 1000);
    expect(vehicle.fullTankCost(1.5), 75);
  });

  test('fuel records calculate weighted cost metrics', () {
    const records = [
      FuelRecord(
        id: 'one',
        vehicleId: 'vehicle-1',
        litres: 40,
        cost: 60,
        odometer: 12500,
      ),
      FuelRecord(
        id: 'two',
        vehicleId: 'vehicle-1',
        litres: 20,
        cost: 36,
        odometer: 12800,
      ),
    ];

    expect(FuelRecord.totalCost(records), 96);
    expect(FuelRecord.averageCostPerLitre(records), 1.6);
    expect(
      const FuelRecord(
        id: 'empty',
        vehicleId: 'vehicle-1',
        litres: 0,
        cost: 10,
        odometer: 13000,
      ).costPerLitre,
      0,
    );
  });

  test('offline local owner can manage vehicle lifecycle', () {
    expect(const Access.offlineLocal().can(Permission.delete), isTrue);
    expect(const Access.offlineLocal().can(Permission.edit), isTrue);
  });

  testWidgets('dashboard shows tracked vehicle', (WidgetTester tester) async {
    await tester.pumpWidget(const FuelMaintenanceApp());
    expect(find.text('Fuel and Maintenance'), findsOneWidget);
    expect(find.text('1 vehicle tracked'), findsOneWidget);
    expect(find.text('Your vehicle costs at a glance'), findsOneWidget);
    expect(find.text('UGX 0.00'), findsOneWidget);
  });

  testWidgets('dashboard greeting follows device local time',
      (WidgetTester tester) async {
    await tester.pumpWidget(const FuelMaintenanceApp());

    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'Good morning'
        : hour < 17
            ? 'Good afternoon'
            : 'Good evening';
    expect(find.text(greeting), findsOneWidget);
  });

  testWidgets('settings can change the currency selector',
      (WidgetTester tester) async {
    await tester.pumpWidget(const FuelMaintenanceApp());

    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('UGX'), findsWidgets);

    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('USD').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('USD 0.00'), findsOneWidget);
  });

  testWidgets('More opens secondary destinations', (WidgetTester tester) async {
    await tester.pumpWidget(const FuelMaintenanceApp());

    await tester.tap(find.byTooltip('More destinations'));
    await tester.pumpAndSettle();
    expect(find.text('Plan trip'), findsOneWidget);
    expect(find.text('Trips'), findsOneWidget);

    await tester.tap(find.text('Trips'));
    await tester.pumpAndSettle();
    expect(find.text('Record journeys with GPS and review history.'),
        findsOneWidget);
  });

  testWidgets('Telemetry is available from More while offline',
      (WidgetTester tester) async {
    await tester.pumpWidget(const FuelMaintenanceApp());

    await tester.tap(find.byTooltip('More destinations'));
    await tester.pumpAndSettle();
    expect(find.text('Telemetry'), findsOneWidget);

    await tester.tap(find.text('Telemetry'));
    await tester.pumpAndSettle();
    expect(find.text('Telemetry'), findsOneWidget);
    expect(find.textContaining('--'), findsNothing);
  });

  testWidgets('trip planner offers current location for both endpoints',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlanTripPage(api: ApiService(baseUrl: 'http://localhost')),
        ),
      ),
    );

    expect(find.byTooltip('Use current location as origin'), findsOneWidget);
    expect(
        find.byTooltip('Use current location as destination'), findsOneWidget);
    expect(find.text('Pick origin'), findsOneWidget);
    expect(find.text('Pick destination'), findsOneWidget);
  });

  testWidgets('telemetry requires a selected vehicle and shows no fake values',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TelemetryPage(
            api: ApiService(baseUrl: 'http://localhost'),
            vehicle: null,
            access: const Access.offlineLocal(),
          ),
        ),
      ),
    );

    expect(find.text('Telemetry'), findsOneWidget);
    expect(find.text('Add or select a vehicle to continue.'), findsOneWidget);
    expect(find.textContaining('--'), findsNothing);
  });

  testWidgets('trip history offers requested date ranges',
      (WidgetTester tester) async {
    final database = AppDatabase();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TripsPage(
            store: LocalTripStore(database),
            gpsStore: LocalGpsStore(database),
            vehicles: const [],
            access: const Access.offlineLocal(),
            onChanged: () {},
          ),
        ),
      ),
    );

    await tester.tap(find.byType(DropdownButton<String>));
    await tester.pumpAndSettle();
    expect(find.text('Last 7 days'), findsOneWidget);
    expect(find.text('Last 30 days'), findsOneWidget);
    expect(find.text('Last 60 days'), findsOneWidget);
    expect(find.text('All time'), findsNWidgets(2));

    await tester.tap(find.text('Last 7 days'));
    await tester.pumpAndSettle();
    expect(find.text('No trips in this period.'), findsOneWidget);
  });

  testWidgets('vehicle presets filter by selected type',
      (WidgetTester tester) async {
    await tester.pumpWidget(const FuelMaintenanceApp());

    await tester.tap(find.text('Vehicles'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add another vehicle'));
    await tester.pumpAndSettle();

    expect(find.text('Vehicle name'), findsNothing);
    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pickup').last);
    await tester.pumpAndSettle();
    expect(find.text('Vehicle preset'), findsOneWidget);
    expect(find.text('Ford Ranger (2024) · Pickup'), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<VehiclePreset>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ford Ranger (2024) · Pickup').last);
    await tester.pumpAndSettle();
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Add vehicle'),
          )
          .onPressed,
      isNotNull,
    );
    await tester.tap(find.byType(DropdownButtonFormField<String>).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('All types').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Honda');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('Honda CB500 (2024) · Motorcycle'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Vehicle preset'), findsNothing);
  });

  testWidgets('custom vehicle form keeps advanced details collapsed',
      (WidgetTester tester) async {
    await tester.pumpWidget(const FuelMaintenanceApp());
    await tester.tap(find.text('Vehicles'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add another vehicle'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Custom vehicle'));
    await tester.pumpAndSettle();

    expect(find.text('Custom vehicle'), findsOneWidget);
    expect(find.text('Name'), findsOneWidget);
    expect(find.text('Type'), findsOneWidget);
    expect(find.text('Make'), findsNothing);
    expect(find.text('Tank capacity (L)'), findsNothing);

    await tester.tap(find.text('Advanced'));
    await tester.pumpAndSettle();
    expect(find.text('Make'), findsOneWidget);
    expect(find.text('Tank capacity (L)'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Vehicle preset'), findsNothing);
  });

  testWidgets('user can update the fuel price used for estimates',
      (WidgetTester tester) async {
    await tester.pumpWidget(const FuelMaintenanceApp());
    await tester.tap(find.text('Vehicles'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Full tank: 75.00'), findsOneWidget);
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '2.00');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Full tank: 100.00'), findsOneWidget);
  });

  testWidgets('fuel and maintenance logs expose vehicle and period filters',
      (WidgetTester tester) async {
    await tester.pumpWidget(const FuelMaintenanceApp());

    await tester.tap(find.text('Fuel'));
    await tester.pumpAndSettle();
    expect(find.byType(DropdownButtonFormField<String>), findsNWidgets(2));
    await tester.tap(find.byType(DropdownButtonFormField<String>).last);
    await tester.pumpAndSettle();
    expect(find.text('Last 7 days'), findsOneWidget);
    expect(find.text('Last 30 days'), findsOneWidget);
    expect(find.text('Last 60 days'), findsOneWidget);
    expect(find.text('All time'), findsNWidgets(2));
    await tester.tap(find.text('All time').last);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Maintenance').last);
    await tester.pumpAndSettle();
    expect(find.byType(DropdownButtonFormField<String>), findsNWidgets(2));
    await tester.tap(find.byType(DropdownButtonFormField<String>).last);
    await tester.pumpAndSettle();
    expect(find.text('Last 7 days'), findsOneWidget);
    expect(find.text('Last 30 days'), findsOneWidget);
    expect(find.text('Last 60 days'), findsOneWidget);
    expect(find.text('All time'), findsNWidgets(2));
  });

  testWidgets('fuel logging requires a vehicle and exposes its selector',
      (WidgetTester tester) async {
    await tester.pumpWidget(const FuelMaintenanceApp());
    await tester.tap(find.text('Fuel'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log a fuel purchase'));
    await tester.pumpAndSettle();
    if (find.byType(AlertDialog).evaluate().isEmpty) {
      expect(find.text('Add a vehicle first.'), findsOneWidget);
      return;
    }
    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(DropdownButtonFormField<String>),
      ),
      findsOneWidget,
    );

    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '40');
    await tester.enterText(fields.at(1), '60');
    await tester.enterText(fields.at(2), '12500');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('1 purchase stored locally.'), findsOneWidget);
    expect(find.text('40.0 L • 60.00'), findsOneWidget);
    expect(find.textContaining('Odometer: 12500 km'), findsOneWidget);
    expect(find.textContaining('1.50 per litre'), findsOneWidget);
    await tester.tap(find.text('Overview'));
    await tester.pumpAndSettle();
    expect(find.text('60.00'), findsOneWidget);
    expect(find.text('1.50'), findsOneWidget);
  });
}
