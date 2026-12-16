// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $VehiclesTable extends Vehicles with TableInfo<$VehiclesTable, Vehicle> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $VehiclesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 200),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
      'type', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 50),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _manufacturerMeta =
      const VerificationMeta('manufacturer');
  @override
  late final GeneratedColumn<String> manufacturer = GeneratedColumn<String>(
      'manufacturer', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _modelMeta = const VerificationMeta('model');
  @override
  late final GeneratedColumn<String> model = GeneratedColumn<String>(
      'model', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _yearMeta = const VerificationMeta('year');
  @override
  late final GeneratedColumn<int> year = GeneratedColumn<int>(
      'year', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _engineMeta = const VerificationMeta('engine');
  @override
  late final GeneratedColumn<String> engine = GeneratedColumn<String>(
      'engine', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _fuelTypeMeta =
      const VerificationMeta('fuelType');
  @override
  late final GeneratedColumn<String> fuelType = GeneratedColumn<String>(
      'fuel_type', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 50),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _tankCapacityLitresMeta =
      const VerificationMeta('tankCapacityLitres');
  @override
  late final GeneratedColumn<double> tankCapacityLitres =
      GeneratedColumn<double>('tank_capacity_litres', aliasedName, false,
          type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _referenceConsumptionMeta =
      const VerificationMeta('referenceConsumption');
  @override
  late final GeneratedColumn<double> referenceConsumption =
      GeneratedColumn<double>('reference_consumption', aliasedName, false,
          type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _seatingCapacityMeta =
      const VerificationMeta('seatingCapacity');
  @override
  late final GeneratedColumn<int> seatingCapacity = GeneratedColumn<int>(
      'seating_capacity', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _payloadCapacityKgMeta =
      const VerificationMeta('payloadCapacityKg');
  @override
  late final GeneratedColumn<double> payloadCapacityKg =
      GeneratedColumn<double>('payload_capacity_kg', aliasedName, true,
          type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _isActiveMeta =
      const VerificationMeta('isActive');
  @override
  late final GeneratedColumn<bool> isActive = GeneratedColumn<bool>(
      'is_active', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("is_active" IN (0, 1))'),
      defaultValue: const Constant(true));
  @override
  List<GeneratedColumn> get $columns => [
        id,
        name,
        type,
        manufacturer,
        model,
        year,
        engine,
        fuelType,
        tankCapacityLitres,
        referenceConsumption,
        seatingCapacity,
        payloadCapacityKg,
        isActive
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'vehicles';
  @override
  VerificationContext validateIntegrity(Insertable<Vehicle> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
          _typeMeta, type.isAcceptableOrUnknown(data['type']!, _typeMeta));
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('manufacturer')) {
      context.handle(
          _manufacturerMeta,
          manufacturer.isAcceptableOrUnknown(
              data['manufacturer']!, _manufacturerMeta));
    } else if (isInserting) {
      context.missing(_manufacturerMeta);
    }
    if (data.containsKey('model')) {
      context.handle(
          _modelMeta, model.isAcceptableOrUnknown(data['model']!, _modelMeta));
    } else if (isInserting) {
      context.missing(_modelMeta);
    }
    if (data.containsKey('year')) {
      context.handle(
          _yearMeta, year.isAcceptableOrUnknown(data['year']!, _yearMeta));
    } else if (isInserting) {
      context.missing(_yearMeta);
    }
    if (data.containsKey('engine')) {
      context.handle(_engineMeta,
          engine.isAcceptableOrUnknown(data['engine']!, _engineMeta));
    } else if (isInserting) {
      context.missing(_engineMeta);
    }
    if (data.containsKey('fuel_type')) {
      context.handle(_fuelTypeMeta,
          fuelType.isAcceptableOrUnknown(data['fuel_type']!, _fuelTypeMeta));
    } else if (isInserting) {
      context.missing(_fuelTypeMeta);
    }
    if (data.containsKey('tank_capacity_litres')) {
      context.handle(
          _tankCapacityLitresMeta,
          tankCapacityLitres.isAcceptableOrUnknown(
              data['tank_capacity_litres']!, _tankCapacityLitresMeta));
    } else if (isInserting) {
      context.missing(_tankCapacityLitresMeta);
    }
    if (data.containsKey('reference_consumption')) {
      context.handle(
          _referenceConsumptionMeta,
          referenceConsumption.isAcceptableOrUnknown(
              data['reference_consumption']!, _referenceConsumptionMeta));
    } else if (isInserting) {
      context.missing(_referenceConsumptionMeta);
    }
    if (data.containsKey('seating_capacity')) {
      context.handle(
          _seatingCapacityMeta,
          seatingCapacity.isAcceptableOrUnknown(
              data['seating_capacity']!, _seatingCapacityMeta));
    }
    if (data.containsKey('payload_capacity_kg')) {
      context.handle(
          _payloadCapacityKgMeta,
          payloadCapacityKg.isAcceptableOrUnknown(
              data['payload_capacity_kg']!, _payloadCapacityKgMeta));
    }
    if (data.containsKey('is_active')) {
      context.handle(_isActiveMeta,
          isActive.isAcceptableOrUnknown(data['is_active']!, _isActiveMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Vehicle map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Vehicle(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      type: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}type'])!,
      manufacturer: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}manufacturer'])!,
      model: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}model'])!,
      year: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}year'])!,
      engine: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}engine'])!,
      fuelType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}fuel_type'])!,
      tankCapacityLitres: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}tank_capacity_litres'])!,
      referenceConsumption: attachedDatabase.typeMapping.read(
          DriftSqlType.double,
          data['${effectivePrefix}reference_consumption'])!,
      seatingCapacity: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}seating_capacity']),
      payloadCapacityKg: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}payload_capacity_kg']),
      isActive: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_active'])!,
    );
  }

  @override
  $VehiclesTable createAlias(String alias) {
    return $VehiclesTable(attachedDatabase, alias);
  }
}

class Vehicle extends DataClass implements Insertable<Vehicle> {
  final String id;
  final String name;
  final String type;
  final String manufacturer;
  final String model;
  final int year;
  final String engine;
  final String fuelType;
  final double tankCapacityLitres;
  final double referenceConsumption;
  final int? seatingCapacity;
  final double? payloadCapacityKg;
  final bool isActive;
  const Vehicle(
      {required this.id,
      required this.name,
      required this.type,
      required this.manufacturer,
      required this.model,
      required this.year,
      required this.engine,
      required this.fuelType,
      required this.tankCapacityLitres,
      required this.referenceConsumption,
      this.seatingCapacity,
      this.payloadCapacityKg,
      required this.isActive});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['type'] = Variable<String>(type);
    map['manufacturer'] = Variable<String>(manufacturer);
    map['model'] = Variable<String>(model);
    map['year'] = Variable<int>(year);
    map['engine'] = Variable<String>(engine);
    map['fuel_type'] = Variable<String>(fuelType);
    map['tank_capacity_litres'] = Variable<double>(tankCapacityLitres);
    map['reference_consumption'] = Variable<double>(referenceConsumption);
    if (!nullToAbsent || seatingCapacity != null) {
      map['seating_capacity'] = Variable<int>(seatingCapacity);
    }
    if (!nullToAbsent || payloadCapacityKg != null) {
      map['payload_capacity_kg'] = Variable<double>(payloadCapacityKg);
    }
    map['is_active'] = Variable<bool>(isActive);
    return map;
  }

  VehiclesCompanion toCompanion(bool nullToAbsent) {
    return VehiclesCompanion(
      id: Value(id),
      name: Value(name),
      type: Value(type),
      manufacturer: Value(manufacturer),
      model: Value(model),
      year: Value(year),
      engine: Value(engine),
      fuelType: Value(fuelType),
      tankCapacityLitres: Value(tankCapacityLitres),
      referenceConsumption: Value(referenceConsumption),
      seatingCapacity: seatingCapacity == null && nullToAbsent
          ? const Value.absent()
          : Value(seatingCapacity),
      payloadCapacityKg: payloadCapacityKg == null && nullToAbsent
          ? const Value.absent()
          : Value(payloadCapacityKg),
      isActive: Value(isActive),
    );
  }

  factory Vehicle.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Vehicle(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      type: serializer.fromJson<String>(json['type']),
      manufacturer: serializer.fromJson<String>(json['manufacturer']),
      model: serializer.fromJson<String>(json['model']),
      year: serializer.fromJson<int>(json['year']),
      engine: serializer.fromJson<String>(json['engine']),
      fuelType: serializer.fromJson<String>(json['fuelType']),
      tankCapacityLitres:
          serializer.fromJson<double>(json['tankCapacityLitres']),
      referenceConsumption:
          serializer.fromJson<double>(json['referenceConsumption']),
      seatingCapacity: serializer.fromJson<int?>(json['seatingCapacity']),
      payloadCapacityKg:
          serializer.fromJson<double?>(json['payloadCapacityKg']),
      isActive: serializer.fromJson<bool>(json['isActive']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'type': serializer.toJson<String>(type),
      'manufacturer': serializer.toJson<String>(manufacturer),
      'model': serializer.toJson<String>(model),
      'year': serializer.toJson<int>(year),
      'engine': serializer.toJson<String>(engine),
      'fuelType': serializer.toJson<String>(fuelType),
      'tankCapacityLitres': serializer.toJson<double>(tankCapacityLitres),
      'referenceConsumption': serializer.toJson<double>(referenceConsumption),
      'seatingCapacity': serializer.toJson<int?>(seatingCapacity),
      'payloadCapacityKg': serializer.toJson<double?>(payloadCapacityKg),
      'isActive': serializer.toJson<bool>(isActive),
    };
  }

  Vehicle copyWith(
          {String? id,
          String? name,
          String? type,
          String? manufacturer,
          String? model,
          int? year,
          String? engine,
          String? fuelType,
          double? tankCapacityLitres,
          double? referenceConsumption,
          Value<int?> seatingCapacity = const Value.absent(),
          Value<double?> payloadCapacityKg = const Value.absent(),
          bool? isActive}) =>
      Vehicle(
        id: id ?? this.id,
        name: name ?? this.name,
        type: type ?? this.type,
        manufacturer: manufacturer ?? this.manufacturer,
        model: model ?? this.model,
        year: year ?? this.year,
        engine: engine ?? this.engine,
        fuelType: fuelType ?? this.fuelType,
        tankCapacityLitres: tankCapacityLitres ?? this.tankCapacityLitres,
        referenceConsumption: referenceConsumption ?? this.referenceConsumption,
        seatingCapacity: seatingCapacity.present
            ? seatingCapacity.value
            : this.seatingCapacity,
        payloadCapacityKg: payloadCapacityKg.present
            ? payloadCapacityKg.value
            : this.payloadCapacityKg,
        isActive: isActive ?? this.isActive,
      );
  Vehicle copyWithCompanion(VehiclesCompanion data) {
    return Vehicle(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      type: data.type.present ? data.type.value : this.type,
      manufacturer: data.manufacturer.present
          ? data.manufacturer.value
          : this.manufacturer,
      model: data.model.present ? data.model.value : this.model,
      year: data.year.present ? data.year.value : this.year,
      engine: data.engine.present ? data.engine.value : this.engine,
      fuelType: data.fuelType.present ? data.fuelType.value : this.fuelType,
      tankCapacityLitres: data.tankCapacityLitres.present
          ? data.tankCapacityLitres.value
          : this.tankCapacityLitres,
      referenceConsumption: data.referenceConsumption.present
          ? data.referenceConsumption.value
          : this.referenceConsumption,
      seatingCapacity: data.seatingCapacity.present
          ? data.seatingCapacity.value
          : this.seatingCapacity,
      payloadCapacityKg: data.payloadCapacityKg.present
          ? data.payloadCapacityKg.value
          : this.payloadCapacityKg,
      isActive: data.isActive.present ? data.isActive.value : this.isActive,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Vehicle(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('type: $type, ')
          ..write('manufacturer: $manufacturer, ')
          ..write('model: $model, ')
          ..write('year: $year, ')
          ..write('engine: $engine, ')
          ..write('fuelType: $fuelType, ')
          ..write('tankCapacityLitres: $tankCapacityLitres, ')
          ..write('referenceConsumption: $referenceConsumption, ')
          ..write('seatingCapacity: $seatingCapacity, ')
          ..write('payloadCapacityKg: $payloadCapacityKg, ')
          ..write('isActive: $isActive')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      name,
      type,
      manufacturer,
      model,
      year,
      engine,
      fuelType,
      tankCapacityLitres,
      referenceConsumption,
      seatingCapacity,
      payloadCapacityKg,
      isActive);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Vehicle &&
          other.id == this.id &&
          other.name == this.name &&
          other.type == this.type &&
          other.manufacturer == this.manufacturer &&
          other.model == this.model &&
          other.year == this.year &&
          other.engine == this.engine &&
          other.fuelType == this.fuelType &&
          other.tankCapacityLitres == this.tankCapacityLitres &&
          other.referenceConsumption == this.referenceConsumption &&
          other.seatingCapacity == this.seatingCapacity &&
          other.payloadCapacityKg == this.payloadCapacityKg &&
          other.isActive == this.isActive);
}

class VehiclesCompanion extends UpdateCompanion<Vehicle> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> type;
  final Value<String> manufacturer;
  final Value<String> model;
  final Value<int> year;
  final Value<String> engine;
  final Value<String> fuelType;
  final Value<double> tankCapacityLitres;
  final Value<double> referenceConsumption;
  final Value<int?> seatingCapacity;
  final Value<double?> payloadCapacityKg;
  final Value<bool> isActive;
  final Value<int> rowid;
  const VehiclesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.type = const Value.absent(),
    this.manufacturer = const Value.absent(),
    this.model = const Value.absent(),
    this.year = const Value.absent(),
    this.engine = const Value.absent(),
    this.fuelType = const Value.absent(),
    this.tankCapacityLitres = const Value.absent(),
    this.referenceConsumption = const Value.absent(),
    this.seatingCapacity = const Value.absent(),
    this.payloadCapacityKg = const Value.absent(),
    this.isActive = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  VehiclesCompanion.insert({
    required String id,
    required String name,
    required String type,
    required String manufacturer,
    required String model,
    required int year,
    required String engine,
    required String fuelType,
    required double tankCapacityLitres,
    required double referenceConsumption,
    this.seatingCapacity = const Value.absent(),
    this.payloadCapacityKg = const Value.absent(),
    this.isActive = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        name = Value(name),
        type = Value(type),
        manufacturer = Value(manufacturer),
        model = Value(model),
        year = Value(year),
        engine = Value(engine),
        fuelType = Value(fuelType),
        tankCapacityLitres = Value(tankCapacityLitres),
        referenceConsumption = Value(referenceConsumption);
  static Insertable<Vehicle> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? type,
    Expression<String>? manufacturer,
    Expression<String>? model,
    Expression<int>? year,
    Expression<String>? engine,
    Expression<String>? fuelType,
    Expression<double>? tankCapacityLitres,
    Expression<double>? referenceConsumption,
    Expression<int>? seatingCapacity,
    Expression<double>? payloadCapacityKg,
    Expression<bool>? isActive,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (type != null) 'type': type,
      if (manufacturer != null) 'manufacturer': manufacturer,
      if (model != null) 'model': model,
      if (year != null) 'year': year,
      if (engine != null) 'engine': engine,
      if (fuelType != null) 'fuel_type': fuelType,
      if (tankCapacityLitres != null)
        'tank_capacity_litres': tankCapacityLitres,
      if (referenceConsumption != null)
        'reference_consumption': referenceConsumption,
      if (seatingCapacity != null) 'seating_capacity': seatingCapacity,
      if (payloadCapacityKg != null) 'payload_capacity_kg': payloadCapacityKg,
      if (isActive != null) 'is_active': isActive,
      if (rowid != null) 'rowid': rowid,
    });
  }

  VehiclesCompanion copyWith(
      {Value<String>? id,
      Value<String>? name,
      Value<String>? type,
      Value<String>? manufacturer,
      Value<String>? model,
      Value<int>? year,
      Value<String>? engine,
      Value<String>? fuelType,
      Value<double>? tankCapacityLitres,
      Value<double>? referenceConsumption,
      Value<int?>? seatingCapacity,
      Value<double?>? payloadCapacityKg,
      Value<bool>? isActive,
      Value<int>? rowid}) {
    return VehiclesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      type: type ?? this.type,
      manufacturer: manufacturer ?? this.manufacturer,
      model: model ?? this.model,
      year: year ?? this.year,
      engine: engine ?? this.engine,
      fuelType: fuelType ?? this.fuelType,
      tankCapacityLitres: tankCapacityLitres ?? this.tankCapacityLitres,
      referenceConsumption: referenceConsumption ?? this.referenceConsumption,
      seatingCapacity: seatingCapacity ?? this.seatingCapacity,
      payloadCapacityKg: payloadCapacityKg ?? this.payloadCapacityKg,
      isActive: isActive ?? this.isActive,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (manufacturer.present) {
      map['manufacturer'] = Variable<String>(manufacturer.value);
    }
    if (model.present) {
      map['model'] = Variable<String>(model.value);
    }
    if (year.present) {
      map['year'] = Variable<int>(year.value);
    }
    if (engine.present) {
      map['engine'] = Variable<String>(engine.value);
    }
    if (fuelType.present) {
      map['fuel_type'] = Variable<String>(fuelType.value);
    }
    if (tankCapacityLitres.present) {
      map['tank_capacity_litres'] = Variable<double>(tankCapacityLitres.value);
    }
    if (referenceConsumption.present) {
      map['reference_consumption'] =
          Variable<double>(referenceConsumption.value);
    }
    if (seatingCapacity.present) {
      map['seating_capacity'] = Variable<int>(seatingCapacity.value);
    }
    if (payloadCapacityKg.present) {
      map['payload_capacity_kg'] = Variable<double>(payloadCapacityKg.value);
    }
    if (isActive.present) {
      map['is_active'] = Variable<bool>(isActive.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('VehiclesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('type: $type, ')
          ..write('manufacturer: $manufacturer, ')
          ..write('model: $model, ')
          ..write('year: $year, ')
          ..write('engine: $engine, ')
          ..write('fuelType: $fuelType, ')
          ..write('tankCapacityLitres: $tankCapacityLitres, ')
          ..write('referenceConsumption: $referenceConsumption, ')
          ..write('seatingCapacity: $seatingCapacity, ')
          ..write('payloadCapacityKg: $payloadCapacityKg, ')
          ..write('isActive: $isActive, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $FuelRecordsTable extends FuelRecords
    with TableInfo<$FuelRecordsTable, FuelRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $FuelRecordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _vehicleIdMeta =
      const VerificationMeta('vehicleId');
  @override
  late final GeneratedColumn<String> vehicleId = GeneratedColumn<String>(
      'vehicle_id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES vehicles (id)'));
  static const VerificationMeta _litresMeta = const VerificationMeta('litres');
  @override
  late final GeneratedColumn<double> litres = GeneratedColumn<double>(
      'litres', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _costMeta = const VerificationMeta('cost');
  @override
  late final GeneratedColumn<double> cost = GeneratedColumn<double>(
      'cost', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _odometerMeta =
      const VerificationMeta('odometer');
  @override
  late final GeneratedColumn<double> odometer = GeneratedColumn<double>(
      'odometer', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _filledAtMeta =
      const VerificationMeta('filledAt');
  @override
  late final GeneratedColumn<DateTime> filledAt = GeneratedColumn<DateTime>(
      'filled_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [id, vehicleId, litres, cost, odometer, filledAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'fuel_records';
  @override
  VerificationContext validateIntegrity(Insertable<FuelRecord> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('vehicle_id')) {
      context.handle(_vehicleIdMeta,
          vehicleId.isAcceptableOrUnknown(data['vehicle_id']!, _vehicleIdMeta));
    } else if (isInserting) {
      context.missing(_vehicleIdMeta);
    }
    if (data.containsKey('litres')) {
      context.handle(_litresMeta,
          litres.isAcceptableOrUnknown(data['litres']!, _litresMeta));
    } else if (isInserting) {
      context.missing(_litresMeta);
    }
    if (data.containsKey('cost')) {
      context.handle(
          _costMeta, cost.isAcceptableOrUnknown(data['cost']!, _costMeta));
    } else if (isInserting) {
      context.missing(_costMeta);
    }
    if (data.containsKey('odometer')) {
      context.handle(_odometerMeta,
          odometer.isAcceptableOrUnknown(data['odometer']!, _odometerMeta));
    } else if (isInserting) {
      context.missing(_odometerMeta);
    }
    if (data.containsKey('filled_at')) {
      context.handle(_filledAtMeta,
          filledAt.isAcceptableOrUnknown(data['filled_at']!, _filledAtMeta));
    } else if (isInserting) {
      context.missing(_filledAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  FuelRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return FuelRecord(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      vehicleId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}vehicle_id'])!,
      litres: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}litres'])!,
      cost: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}cost'])!,
      odometer: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}odometer'])!,
      filledAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}filled_at'])!,
    );
  }

  @override
  $FuelRecordsTable createAlias(String alias) {
    return $FuelRecordsTable(attachedDatabase, alias);
  }
}

class FuelRecord extends DataClass implements Insertable<FuelRecord> {
  final String id;
  final String vehicleId;
  final double litres;
  final double cost;
  final double odometer;
  final DateTime filledAt;
  const FuelRecord(
      {required this.id,
      required this.vehicleId,
      required this.litres,
      required this.cost,
      required this.odometer,
      required this.filledAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['vehicle_id'] = Variable<String>(vehicleId);
    map['litres'] = Variable<double>(litres);
    map['cost'] = Variable<double>(cost);
    map['odometer'] = Variable<double>(odometer);
    map['filled_at'] = Variable<DateTime>(filledAt);
    return map;
  }

  FuelRecordsCompanion toCompanion(bool nullToAbsent) {
    return FuelRecordsCompanion(
      id: Value(id),
      vehicleId: Value(vehicleId),
      litres: Value(litres),
      cost: Value(cost),
      odometer: Value(odometer),
      filledAt: Value(filledAt),
    );
  }

  factory FuelRecord.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return FuelRecord(
      id: serializer.fromJson<String>(json['id']),
      vehicleId: serializer.fromJson<String>(json['vehicleId']),
      litres: serializer.fromJson<double>(json['litres']),
      cost: serializer.fromJson<double>(json['cost']),
      odometer: serializer.fromJson<double>(json['odometer']),
      filledAt: serializer.fromJson<DateTime>(json['filledAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'vehicleId': serializer.toJson<String>(vehicleId),
      'litres': serializer.toJson<double>(litres),
      'cost': serializer.toJson<double>(cost),
      'odometer': serializer.toJson<double>(odometer),
      'filledAt': serializer.toJson<DateTime>(filledAt),
    };
  }

  FuelRecord copyWith(
          {String? id,
          String? vehicleId,
          double? litres,
          double? cost,
          double? odometer,
          DateTime? filledAt}) =>
      FuelRecord(
        id: id ?? this.id,
        vehicleId: vehicleId ?? this.vehicleId,
        litres: litres ?? this.litres,
        cost: cost ?? this.cost,
        odometer: odometer ?? this.odometer,
        filledAt: filledAt ?? this.filledAt,
      );
  FuelRecord copyWithCompanion(FuelRecordsCompanion data) {
    return FuelRecord(
      id: data.id.present ? data.id.value : this.id,
      vehicleId: data.vehicleId.present ? data.vehicleId.value : this.vehicleId,
      litres: data.litres.present ? data.litres.value : this.litres,
      cost: data.cost.present ? data.cost.value : this.cost,
      odometer: data.odometer.present ? data.odometer.value : this.odometer,
      filledAt: data.filledAt.present ? data.filledAt.value : this.filledAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('FuelRecord(')
          ..write('id: $id, ')
          ..write('vehicleId: $vehicleId, ')
          ..write('litres: $litres, ')
          ..write('cost: $cost, ')
          ..write('odometer: $odometer, ')
          ..write('filledAt: $filledAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, vehicleId, litres, cost, odometer, filledAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is FuelRecord &&
          other.id == this.id &&
          other.vehicleId == this.vehicleId &&
          other.litres == this.litres &&
          other.cost == this.cost &&
          other.odometer == this.odometer &&
          other.filledAt == this.filledAt);
}

class FuelRecordsCompanion extends UpdateCompanion<FuelRecord> {
  final Value<String> id;
  final Value<String> vehicleId;
  final Value<double> litres;
  final Value<double> cost;
  final Value<double> odometer;
  final Value<DateTime> filledAt;
  final Value<int> rowid;
  const FuelRecordsCompanion({
    this.id = const Value.absent(),
    this.vehicleId = const Value.absent(),
    this.litres = const Value.absent(),
    this.cost = const Value.absent(),
    this.odometer = const Value.absent(),
    this.filledAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  FuelRecordsCompanion.insert({
    required String id,
    required String vehicleId,
    required double litres,
    required double cost,
    required double odometer,
    required DateTime filledAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        vehicleId = Value(vehicleId),
        litres = Value(litres),
        cost = Value(cost),
        odometer = Value(odometer),
        filledAt = Value(filledAt);
  static Insertable<FuelRecord> custom({
    Expression<String>? id,
    Expression<String>? vehicleId,
    Expression<double>? litres,
    Expression<double>? cost,
    Expression<double>? odometer,
    Expression<DateTime>? filledAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (vehicleId != null) 'vehicle_id': vehicleId,
      if (litres != null) 'litres': litres,
      if (cost != null) 'cost': cost,
      if (odometer != null) 'odometer': odometer,
      if (filledAt != null) 'filled_at': filledAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  FuelRecordsCompanion copyWith(
      {Value<String>? id,
      Value<String>? vehicleId,
      Value<double>? litres,
      Value<double>? cost,
      Value<double>? odometer,
      Value<DateTime>? filledAt,
      Value<int>? rowid}) {
    return FuelRecordsCompanion(
      id: id ?? this.id,
      vehicleId: vehicleId ?? this.vehicleId,
      litres: litres ?? this.litres,
      cost: cost ?? this.cost,
      odometer: odometer ?? this.odometer,
      filledAt: filledAt ?? this.filledAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (vehicleId.present) {
      map['vehicle_id'] = Variable<String>(vehicleId.value);
    }
    if (litres.present) {
      map['litres'] = Variable<double>(litres.value);
    }
    if (cost.present) {
      map['cost'] = Variable<double>(cost.value);
    }
    if (odometer.present) {
      map['odometer'] = Variable<double>(odometer.value);
    }
    if (filledAt.present) {
      map['filled_at'] = Variable<DateTime>(filledAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('FuelRecordsCompanion(')
          ..write('id: $id, ')
          ..write('vehicleId: $vehicleId, ')
          ..write('litres: $litres, ')
          ..write('cost: $cost, ')
          ..write('odometer: $odometer, ')
          ..write('filledAt: $filledAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TripsTable extends Trips with TableInfo<$TripsTable, Trip> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TripsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _vehicleIdMeta =
      const VerificationMeta('vehicleId');
  @override
  late final GeneratedColumn<String> vehicleId = GeneratedColumn<String>(
      'vehicle_id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES vehicles (id)'));
  static const VerificationMeta _startLocationMeta =
      const VerificationMeta('startLocation');
  @override
  late final GeneratedColumn<String> startLocation = GeneratedColumn<String>(
      'start_location', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 200),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _destinationMeta =
      const VerificationMeta('destination');
  @override
  late final GeneratedColumn<String> destination = GeneratedColumn<String>(
      'destination', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 200),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _startedAtMeta =
      const VerificationMeta('startedAt');
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
      'started_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _endedAtMeta =
      const VerificationMeta('endedAt');
  @override
  late final GeneratedColumn<DateTime> endedAt = GeneratedColumn<DateTime>(
      'ended_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _distanceKmMeta =
      const VerificationMeta('distanceKm');
  @override
  late final GeneratedColumn<double> distanceKm = GeneratedColumn<double>(
      'distance_km', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _startOdometerKmMeta =
      const VerificationMeta('startOdometerKm');
  @override
  late final GeneratedColumn<int> startOdometerKm = GeneratedColumn<int>(
      'start_odometer_km', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _endOdometerKmMeta =
      const VerificationMeta('endOdometerKm');
  @override
  late final GeneratedColumn<int> endOdometerKm = GeneratedColumn<int>(
      'end_odometer_km', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _fuelConsumedLitersMeta =
      const VerificationMeta('fuelConsumedLiters');
  @override
  late final GeneratedColumn<double> fuelConsumedLiters =
      GeneratedColumn<double>('fuel_consumed_liters', aliasedName, true,
          type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _fuelPricePerLiterMeta =
      const VerificationMeta('fuelPricePerLiter');
  @override
  late final GeneratedColumn<double> fuelPricePerLiter =
      GeneratedColumn<double>('fuel_price_per_liter', aliasedName, true,
          type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
      'notes', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _clientIdMeta =
      const VerificationMeta('clientId');
  @override
  late final GeneratedColumn<String> clientId = GeneratedColumn<String>(
      'client_id', aliasedName, true,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 0, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        vehicleId,
        startLocation,
        destination,
        startedAt,
        endedAt,
        distanceKm,
        startOdometerKm,
        endOdometerKm,
        fuelConsumedLiters,
        fuelPricePerLiter,
        notes,
        clientId
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'trips';
  @override
  VerificationContext validateIntegrity(Insertable<Trip> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('vehicle_id')) {
      context.handle(_vehicleIdMeta,
          vehicleId.isAcceptableOrUnknown(data['vehicle_id']!, _vehicleIdMeta));
    } else if (isInserting) {
      context.missing(_vehicleIdMeta);
    }
    if (data.containsKey('start_location')) {
      context.handle(
          _startLocationMeta,
          startLocation.isAcceptableOrUnknown(
              data['start_location']!, _startLocationMeta));
    } else if (isInserting) {
      context.missing(_startLocationMeta);
    }
    if (data.containsKey('destination')) {
      context.handle(
          _destinationMeta,
          destination.isAcceptableOrUnknown(
              data['destination']!, _destinationMeta));
    } else if (isInserting) {
      context.missing(_destinationMeta);
    }
    if (data.containsKey('started_at')) {
      context.handle(_startedAtMeta,
          startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta));
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('ended_at')) {
      context.handle(_endedAtMeta,
          endedAt.isAcceptableOrUnknown(data['ended_at']!, _endedAtMeta));
    } else if (isInserting) {
      context.missing(_endedAtMeta);
    }
    if (data.containsKey('distance_km')) {
      context.handle(
          _distanceKmMeta,
          distanceKm.isAcceptableOrUnknown(
              data['distance_km']!, _distanceKmMeta));
    } else if (isInserting) {
      context.missing(_distanceKmMeta);
    }
    if (data.containsKey('start_odometer_km')) {
      context.handle(
          _startOdometerKmMeta,
          startOdometerKm.isAcceptableOrUnknown(
              data['start_odometer_km']!, _startOdometerKmMeta));
    }
    if (data.containsKey('end_odometer_km')) {
      context.handle(
          _endOdometerKmMeta,
          endOdometerKm.isAcceptableOrUnknown(
              data['end_odometer_km']!, _endOdometerKmMeta));
    }
    if (data.containsKey('fuel_consumed_liters')) {
      context.handle(
          _fuelConsumedLitersMeta,
          fuelConsumedLiters.isAcceptableOrUnknown(
              data['fuel_consumed_liters']!, _fuelConsumedLitersMeta));
    }
    if (data.containsKey('fuel_price_per_liter')) {
      context.handle(
          _fuelPricePerLiterMeta,
          fuelPricePerLiter.isAcceptableOrUnknown(
              data['fuel_price_per_liter']!, _fuelPricePerLiterMeta));
    }
    if (data.containsKey('notes')) {
      context.handle(
          _notesMeta, notes.isAcceptableOrUnknown(data['notes']!, _notesMeta));
    }
    if (data.containsKey('client_id')) {
      context.handle(_clientIdMeta,
          clientId.isAcceptableOrUnknown(data['client_id']!, _clientIdMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Trip map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Trip(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      vehicleId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}vehicle_id'])!,
      startLocation: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}start_location'])!,
      destination: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}destination'])!,
      startedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}started_at'])!,
      endedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}ended_at'])!,
      distanceKm: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}distance_km'])!,
      startOdometerKm: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}start_odometer_km']),
      endOdometerKm: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}end_odometer_km']),
      fuelConsumedLiters: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}fuel_consumed_liters']),
      fuelPricePerLiter: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}fuel_price_per_liter']),
      notes: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}notes'])!,
      clientId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}client_id']),
    );
  }

  @override
  $TripsTable createAlias(String alias) {
    return $TripsTable(attachedDatabase, alias);
  }
}

class Trip extends DataClass implements Insertable<Trip> {
  final String id;
  final String vehicleId;
  final String startLocation;
  final String destination;
  final DateTime startedAt;
  final DateTime endedAt;
  final double distanceKm;
  final int? startOdometerKm;
  final int? endOdometerKm;
  final double? fuelConsumedLiters;
  final double? fuelPricePerLiter;
  final String notes;
  final String? clientId;
  const Trip(
      {required this.id,
      required this.vehicleId,
      required this.startLocation,
      required this.destination,
      required this.startedAt,
      required this.endedAt,
      required this.distanceKm,
      this.startOdometerKm,
      this.endOdometerKm,
      this.fuelConsumedLiters,
      this.fuelPricePerLiter,
      required this.notes,
      this.clientId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['vehicle_id'] = Variable<String>(vehicleId);
    map['start_location'] = Variable<String>(startLocation);
    map['destination'] = Variable<String>(destination);
    map['started_at'] = Variable<DateTime>(startedAt);
    map['ended_at'] = Variable<DateTime>(endedAt);
    map['distance_km'] = Variable<double>(distanceKm);
    if (!nullToAbsent || startOdometerKm != null) {
      map['start_odometer_km'] = Variable<int>(startOdometerKm);
    }
    if (!nullToAbsent || endOdometerKm != null) {
      map['end_odometer_km'] = Variable<int>(endOdometerKm);
    }
    if (!nullToAbsent || fuelConsumedLiters != null) {
      map['fuel_consumed_liters'] = Variable<double>(fuelConsumedLiters);
    }
    if (!nullToAbsent || fuelPricePerLiter != null) {
      map['fuel_price_per_liter'] = Variable<double>(fuelPricePerLiter);
    }
    map['notes'] = Variable<String>(notes);
    if (!nullToAbsent || clientId != null) {
      map['client_id'] = Variable<String>(clientId);
    }
    return map;
  }

  TripsCompanion toCompanion(bool nullToAbsent) {
    return TripsCompanion(
      id: Value(id),
      vehicleId: Value(vehicleId),
      startLocation: Value(startLocation),
      destination: Value(destination),
      startedAt: Value(startedAt),
      endedAt: Value(endedAt),
      distanceKm: Value(distanceKm),
      startOdometerKm: startOdometerKm == null && nullToAbsent
          ? const Value.absent()
          : Value(startOdometerKm),
      endOdometerKm: endOdometerKm == null && nullToAbsent
          ? const Value.absent()
          : Value(endOdometerKm),
      fuelConsumedLiters: fuelConsumedLiters == null && nullToAbsent
          ? const Value.absent()
          : Value(fuelConsumedLiters),
      fuelPricePerLiter: fuelPricePerLiter == null && nullToAbsent
          ? const Value.absent()
          : Value(fuelPricePerLiter),
      notes: Value(notes),
      clientId: clientId == null && nullToAbsent
          ? const Value.absent()
          : Value(clientId),
    );
  }

  factory Trip.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Trip(
      id: serializer.fromJson<String>(json['id']),
      vehicleId: serializer.fromJson<String>(json['vehicleId']),
      startLocation: serializer.fromJson<String>(json['startLocation']),
      destination: serializer.fromJson<String>(json['destination']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      endedAt: serializer.fromJson<DateTime>(json['endedAt']),
      distanceKm: serializer.fromJson<double>(json['distanceKm']),
      startOdometerKm: serializer.fromJson<int?>(json['startOdometerKm']),
      endOdometerKm: serializer.fromJson<int?>(json['endOdometerKm']),
      fuelConsumedLiters:
          serializer.fromJson<double?>(json['fuelConsumedLiters']),
      fuelPricePerLiter:
          serializer.fromJson<double?>(json['fuelPricePerLiter']),
      notes: serializer.fromJson<String>(json['notes']),
      clientId: serializer.fromJson<String?>(json['clientId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'vehicleId': serializer.toJson<String>(vehicleId),
      'startLocation': serializer.toJson<String>(startLocation),
      'destination': serializer.toJson<String>(destination),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'endedAt': serializer.toJson<DateTime>(endedAt),
      'distanceKm': serializer.toJson<double>(distanceKm),
      'startOdometerKm': serializer.toJson<int?>(startOdometerKm),
      'endOdometerKm': serializer.toJson<int?>(endOdometerKm),
      'fuelConsumedLiters': serializer.toJson<double?>(fuelConsumedLiters),
      'fuelPricePerLiter': serializer.toJson<double?>(fuelPricePerLiter),
      'notes': serializer.toJson<String>(notes),
      'clientId': serializer.toJson<String?>(clientId),
    };
  }

  Trip copyWith(
          {String? id,
          String? vehicleId,
          String? startLocation,
          String? destination,
          DateTime? startedAt,
          DateTime? endedAt,
          double? distanceKm,
          Value<int?> startOdometerKm = const Value.absent(),
          Value<int?> endOdometerKm = const Value.absent(),
          Value<double?> fuelConsumedLiters = const Value.absent(),
          Value<double?> fuelPricePerLiter = const Value.absent(),
          String? notes,
          Value<String?> clientId = const Value.absent()}) =>
      Trip(
        id: id ?? this.id,
        vehicleId: vehicleId ?? this.vehicleId,
        startLocation: startLocation ?? this.startLocation,
        destination: destination ?? this.destination,
        startedAt: startedAt ?? this.startedAt,
        endedAt: endedAt ?? this.endedAt,
        distanceKm: distanceKm ?? this.distanceKm,
        startOdometerKm: startOdometerKm.present
            ? startOdometerKm.value
            : this.startOdometerKm,
        endOdometerKm:
            endOdometerKm.present ? endOdometerKm.value : this.endOdometerKm,
        fuelConsumedLiters: fuelConsumedLiters.present
            ? fuelConsumedLiters.value
            : this.fuelConsumedLiters,
        fuelPricePerLiter: fuelPricePerLiter.present
            ? fuelPricePerLiter.value
            : this.fuelPricePerLiter,
        notes: notes ?? this.notes,
        clientId: clientId.present ? clientId.value : this.clientId,
      );
  Trip copyWithCompanion(TripsCompanion data) {
    return Trip(
      id: data.id.present ? data.id.value : this.id,
      vehicleId: data.vehicleId.present ? data.vehicleId.value : this.vehicleId,
      startLocation: data.startLocation.present
          ? data.startLocation.value
          : this.startLocation,
      destination:
          data.destination.present ? data.destination.value : this.destination,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      endedAt: data.endedAt.present ? data.endedAt.value : this.endedAt,
      distanceKm:
          data.distanceKm.present ? data.distanceKm.value : this.distanceKm,
      startOdometerKm: data.startOdometerKm.present
          ? data.startOdometerKm.value
          : this.startOdometerKm,
      endOdometerKm: data.endOdometerKm.present
          ? data.endOdometerKm.value
          : this.endOdometerKm,
      fuelConsumedLiters: data.fuelConsumedLiters.present
          ? data.fuelConsumedLiters.value
          : this.fuelConsumedLiters,
      fuelPricePerLiter: data.fuelPricePerLiter.present
          ? data.fuelPricePerLiter.value
          : this.fuelPricePerLiter,
      notes: data.notes.present ? data.notes.value : this.notes,
      clientId: data.clientId.present ? data.clientId.value : this.clientId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Trip(')
          ..write('id: $id, ')
          ..write('vehicleId: $vehicleId, ')
          ..write('startLocation: $startLocation, ')
          ..write('destination: $destination, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('distanceKm: $distanceKm, ')
          ..write('startOdometerKm: $startOdometerKm, ')
          ..write('endOdometerKm: $endOdometerKm, ')
          ..write('fuelConsumedLiters: $fuelConsumedLiters, ')
          ..write('fuelPricePerLiter: $fuelPricePerLiter, ')
          ..write('notes: $notes, ')
          ..write('clientId: $clientId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      vehicleId,
      startLocation,
      destination,
      startedAt,
      endedAt,
      distanceKm,
      startOdometerKm,
      endOdometerKm,
      fuelConsumedLiters,
      fuelPricePerLiter,
      notes,
      clientId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Trip &&
          other.id == this.id &&
          other.vehicleId == this.vehicleId &&
          other.startLocation == this.startLocation &&
          other.destination == this.destination &&
          other.startedAt == this.startedAt &&
          other.endedAt == this.endedAt &&
          other.distanceKm == this.distanceKm &&
          other.startOdometerKm == this.startOdometerKm &&
          other.endOdometerKm == this.endOdometerKm &&
          other.fuelConsumedLiters == this.fuelConsumedLiters &&
          other.fuelPricePerLiter == this.fuelPricePerLiter &&
          other.notes == this.notes &&
          other.clientId == this.clientId);
}

class TripsCompanion extends UpdateCompanion<Trip> {
  final Value<String> id;
  final Value<String> vehicleId;
  final Value<String> startLocation;
  final Value<String> destination;
  final Value<DateTime> startedAt;
  final Value<DateTime> endedAt;
  final Value<double> distanceKm;
  final Value<int?> startOdometerKm;
  final Value<int?> endOdometerKm;
  final Value<double?> fuelConsumedLiters;
  final Value<double?> fuelPricePerLiter;
  final Value<String> notes;
  final Value<String?> clientId;
  final Value<int> rowid;
  const TripsCompanion({
    this.id = const Value.absent(),
    this.vehicleId = const Value.absent(),
    this.startLocation = const Value.absent(),
    this.destination = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.endedAt = const Value.absent(),
    this.distanceKm = const Value.absent(),
    this.startOdometerKm = const Value.absent(),
    this.endOdometerKm = const Value.absent(),
    this.fuelConsumedLiters = const Value.absent(),
    this.fuelPricePerLiter = const Value.absent(),
    this.notes = const Value.absent(),
    this.clientId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  TripsCompanion.insert({
    required String id,
    required String vehicleId,
    required String startLocation,
    required String destination,
    required DateTime startedAt,
    required DateTime endedAt,
    required double distanceKm,
    this.startOdometerKm = const Value.absent(),
    this.endOdometerKm = const Value.absent(),
    this.fuelConsumedLiters = const Value.absent(),
    this.fuelPricePerLiter = const Value.absent(),
    this.notes = const Value.absent(),
    this.clientId = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        vehicleId = Value(vehicleId),
        startLocation = Value(startLocation),
        destination = Value(destination),
        startedAt = Value(startedAt),
        endedAt = Value(endedAt),
        distanceKm = Value(distanceKm);
  static Insertable<Trip> custom({
    Expression<String>? id,
    Expression<String>? vehicleId,
    Expression<String>? startLocation,
    Expression<String>? destination,
    Expression<DateTime>? startedAt,
    Expression<DateTime>? endedAt,
    Expression<double>? distanceKm,
    Expression<int>? startOdometerKm,
    Expression<int>? endOdometerKm,
    Expression<double>? fuelConsumedLiters,
    Expression<double>? fuelPricePerLiter,
    Expression<String>? notes,
    Expression<String>? clientId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (vehicleId != null) 'vehicle_id': vehicleId,
      if (startLocation != null) 'start_location': startLocation,
      if (destination != null) 'destination': destination,
      if (startedAt != null) 'started_at': startedAt,
      if (endedAt != null) 'ended_at': endedAt,
      if (distanceKm != null) 'distance_km': distanceKm,
      if (startOdometerKm != null) 'start_odometer_km': startOdometerKm,
      if (endOdometerKm != null) 'end_odometer_km': endOdometerKm,
      if (fuelConsumedLiters != null)
        'fuel_consumed_liters': fuelConsumedLiters,
      if (fuelPricePerLiter != null) 'fuel_price_per_liter': fuelPricePerLiter,
      if (notes != null) 'notes': notes,
      if (clientId != null) 'client_id': clientId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  TripsCompanion copyWith(
      {Value<String>? id,
      Value<String>? vehicleId,
      Value<String>? startLocation,
      Value<String>? destination,
      Value<DateTime>? startedAt,
      Value<DateTime>? endedAt,
      Value<double>? distanceKm,
      Value<int?>? startOdometerKm,
      Value<int?>? endOdometerKm,
      Value<double?>? fuelConsumedLiters,
      Value<double?>? fuelPricePerLiter,
      Value<String>? notes,
      Value<String?>? clientId,
      Value<int>? rowid}) {
    return TripsCompanion(
      id: id ?? this.id,
      vehicleId: vehicleId ?? this.vehicleId,
      startLocation: startLocation ?? this.startLocation,
      destination: destination ?? this.destination,
      startedAt: startedAt ?? this.startedAt,
      endedAt: endedAt ?? this.endedAt,
      distanceKm: distanceKm ?? this.distanceKm,
      startOdometerKm: startOdometerKm ?? this.startOdometerKm,
      endOdometerKm: endOdometerKm ?? this.endOdometerKm,
      fuelConsumedLiters: fuelConsumedLiters ?? this.fuelConsumedLiters,
      fuelPricePerLiter: fuelPricePerLiter ?? this.fuelPricePerLiter,
      notes: notes ?? this.notes,
      clientId: clientId ?? this.clientId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (vehicleId.present) {
      map['vehicle_id'] = Variable<String>(vehicleId.value);
    }
    if (startLocation.present) {
      map['start_location'] = Variable<String>(startLocation.value);
    }
    if (destination.present) {
      map['destination'] = Variable<String>(destination.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (endedAt.present) {
      map['ended_at'] = Variable<DateTime>(endedAt.value);
    }
    if (distanceKm.present) {
      map['distance_km'] = Variable<double>(distanceKm.value);
    }
    if (startOdometerKm.present) {
      map['start_odometer_km'] = Variable<int>(startOdometerKm.value);
    }
    if (endOdometerKm.present) {
      map['end_odometer_km'] = Variable<int>(endOdometerKm.value);
    }
    if (fuelConsumedLiters.present) {
      map['fuel_consumed_liters'] = Variable<double>(fuelConsumedLiters.value);
    }
    if (fuelPricePerLiter.present) {
      map['fuel_price_per_liter'] = Variable<double>(fuelPricePerLiter.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (clientId.present) {
      map['client_id'] = Variable<String>(clientId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TripsCompanion(')
          ..write('id: $id, ')
          ..write('vehicleId: $vehicleId, ')
          ..write('startLocation: $startLocation, ')
          ..write('destination: $destination, ')
          ..write('startedAt: $startedAt, ')
          ..write('endedAt: $endedAt, ')
          ..write('distanceKm: $distanceKm, ')
          ..write('startOdometerKm: $startOdometerKm, ')
          ..write('endOdometerKm: $endOdometerKm, ')
          ..write('fuelConsumedLiters: $fuelConsumedLiters, ')
          ..write('fuelPricePerLiter: $fuelPricePerLiter, ')
          ..write('notes: $notes, ')
          ..write('clientId: $clientId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $GpsPointsTable extends GpsPoints
    with TableInfo<$GpsPointsTable, GpsPointRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $GpsPointsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _tripIdMeta = const VerificationMeta('tripId');
  @override
  late final GeneratedColumn<String> tripId = GeneratedColumn<String>(
      'trip_id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES trips (id)'));
  static const VerificationMeta _vehicleIdMeta =
      const VerificationMeta('vehicleId');
  @override
  late final GeneratedColumn<String> vehicleId = GeneratedColumn<String>(
      'vehicle_id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES vehicles (id)'));
  static const VerificationMeta _latitudeMeta =
      const VerificationMeta('latitude');
  @override
  late final GeneratedColumn<double> latitude = GeneratedColumn<double>(
      'latitude', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _longitudeMeta =
      const VerificationMeta('longitude');
  @override
  late final GeneratedColumn<double> longitude = GeneratedColumn<double>(
      'longitude', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _altitudeMeta =
      const VerificationMeta('altitude');
  @override
  late final GeneratedColumn<double> altitude = GeneratedColumn<double>(
      'altitude', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _speedKmhMeta =
      const VerificationMeta('speedKmh');
  @override
  late final GeneratedColumn<double> speedKmh = GeneratedColumn<double>(
      'speed_kmh', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _headingMeta =
      const VerificationMeta('heading');
  @override
  late final GeneratedColumn<double> heading = GeneratedColumn<double>(
      'heading', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _odometerMeta =
      const VerificationMeta('odometer');
  @override
  late final GeneratedColumn<int> odometer = GeneratedColumn<int>(
      'odometer', aliasedName, true,
      type: DriftSqlType.int, requiredDuringInsert: false);
  static const VerificationMeta _speedAccuracyKmhMeta =
      const VerificationMeta('speedAccuracyKmh');
  @override
  late final GeneratedColumn<double> speedAccuracyKmh = GeneratedColumn<double>(
      'speed_accuracy_kmh', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _horizontalAccuracyMeta =
      const VerificationMeta('horizontalAccuracy');
  @override
  late final GeneratedColumn<double> horizontalAccuracy =
      GeneratedColumn<double>('horizontal_accuracy', aliasedName, true,
          type: DriftSqlType.double, requiredDuringInsert: false);
  static const VerificationMeta _timestampMeta =
      const VerificationMeta('timestamp');
  @override
  late final GeneratedColumn<DateTime> timestamp = GeneratedColumn<DateTime>(
      'timestamp', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _syncedAtMeta =
      const VerificationMeta('syncedAt');
  @override
  late final GeneratedColumn<DateTime> syncedAt = GeneratedColumn<DateTime>(
      'synced_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        tripId,
        vehicleId,
        latitude,
        longitude,
        altitude,
        speedKmh,
        heading,
        odometer,
        speedAccuracyKmh,
        horizontalAccuracy,
        timestamp,
        createdAt,
        syncedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'gps_points';
  @override
  VerificationContext validateIntegrity(Insertable<GpsPointRecord> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('trip_id')) {
      context.handle(_tripIdMeta,
          tripId.isAcceptableOrUnknown(data['trip_id']!, _tripIdMeta));
    } else if (isInserting) {
      context.missing(_tripIdMeta);
    }
    if (data.containsKey('vehicle_id')) {
      context.handle(_vehicleIdMeta,
          vehicleId.isAcceptableOrUnknown(data['vehicle_id']!, _vehicleIdMeta));
    } else if (isInserting) {
      context.missing(_vehicleIdMeta);
    }
    if (data.containsKey('latitude')) {
      context.handle(_latitudeMeta,
          latitude.isAcceptableOrUnknown(data['latitude']!, _latitudeMeta));
    } else if (isInserting) {
      context.missing(_latitudeMeta);
    }
    if (data.containsKey('longitude')) {
      context.handle(_longitudeMeta,
          longitude.isAcceptableOrUnknown(data['longitude']!, _longitudeMeta));
    } else if (isInserting) {
      context.missing(_longitudeMeta);
    }
    if (data.containsKey('altitude')) {
      context.handle(_altitudeMeta,
          altitude.isAcceptableOrUnknown(data['altitude']!, _altitudeMeta));
    }
    if (data.containsKey('speed_kmh')) {
      context.handle(_speedKmhMeta,
          speedKmh.isAcceptableOrUnknown(data['speed_kmh']!, _speedKmhMeta));
    }
    if (data.containsKey('heading')) {
      context.handle(_headingMeta,
          heading.isAcceptableOrUnknown(data['heading']!, _headingMeta));
    }
    if (data.containsKey('odometer')) {
      context.handle(_odometerMeta,
          odometer.isAcceptableOrUnknown(data['odometer']!, _odometerMeta));
    }
    if (data.containsKey('speed_accuracy_kmh')) {
      context.handle(
          _speedAccuracyKmhMeta,
          speedAccuracyKmh.isAcceptableOrUnknown(
              data['speed_accuracy_kmh']!, _speedAccuracyKmhMeta));
    }
    if (data.containsKey('horizontal_accuracy')) {
      context.handle(
          _horizontalAccuracyMeta,
          horizontalAccuracy.isAcceptableOrUnknown(
              data['horizontal_accuracy']!, _horizontalAccuracyMeta));
    }
    if (data.containsKey('timestamp')) {
      context.handle(_timestampMeta,
          timestamp.isAcceptableOrUnknown(data['timestamp']!, _timestampMeta));
    } else if (isInserting) {
      context.missing(_timestampMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('synced_at')) {
      context.handle(_syncedAtMeta,
          syncedAt.isAcceptableOrUnknown(data['synced_at']!, _syncedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  GpsPointRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return GpsPointRecord(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      tripId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}trip_id'])!,
      vehicleId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}vehicle_id'])!,
      latitude: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}latitude'])!,
      longitude: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}longitude'])!,
      altitude: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}altitude']),
      speedKmh: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}speed_kmh']),
      heading: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}heading']),
      odometer: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}odometer']),
      speedAccuracyKmh: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}speed_accuracy_kmh']),
      horizontalAccuracy: attachedDatabase.typeMapping.read(
          DriftSqlType.double, data['${effectivePrefix}horizontal_accuracy']),
      timestamp: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}timestamp'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      syncedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}synced_at']),
    );
  }

  @override
  $GpsPointsTable createAlias(String alias) {
    return $GpsPointsTable(attachedDatabase, alias);
  }
}

class GpsPointRecord extends DataClass implements Insertable<GpsPointRecord> {
  final String id;
  final String tripId;
  final String vehicleId;
  final double latitude;
  final double longitude;
  final double? altitude;
  final double? speedKmh;
  final double? heading;
  final int? odometer;
  final double? speedAccuracyKmh;
  final double? horizontalAccuracy;
  final DateTime timestamp;
  final DateTime createdAt;

  /// Set once the point has been batch-uploaded to the server, so restarts
  /// never re-upload the same points.
  final DateTime? syncedAt;
  const GpsPointRecord(
      {required this.id,
      required this.tripId,
      required this.vehicleId,
      required this.latitude,
      required this.longitude,
      this.altitude,
      this.speedKmh,
      this.heading,
      this.odometer,
      this.speedAccuracyKmh,
      this.horizontalAccuracy,
      required this.timestamp,
      required this.createdAt,
      this.syncedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['trip_id'] = Variable<String>(tripId);
    map['vehicle_id'] = Variable<String>(vehicleId);
    map['latitude'] = Variable<double>(latitude);
    map['longitude'] = Variable<double>(longitude);
    if (!nullToAbsent || altitude != null) {
      map['altitude'] = Variable<double>(altitude);
    }
    if (!nullToAbsent || speedKmh != null) {
      map['speed_kmh'] = Variable<double>(speedKmh);
    }
    if (!nullToAbsent || heading != null) {
      map['heading'] = Variable<double>(heading);
    }
    if (!nullToAbsent || odometer != null) {
      map['odometer'] = Variable<int>(odometer);
    }
    if (!nullToAbsent || speedAccuracyKmh != null) {
      map['speed_accuracy_kmh'] = Variable<double>(speedAccuracyKmh);
    }
    if (!nullToAbsent || horizontalAccuracy != null) {
      map['horizontal_accuracy'] = Variable<double>(horizontalAccuracy);
    }
    map['timestamp'] = Variable<DateTime>(timestamp);
    map['created_at'] = Variable<DateTime>(createdAt);
    if (!nullToAbsent || syncedAt != null) {
      map['synced_at'] = Variable<DateTime>(syncedAt);
    }
    return map;
  }

  GpsPointsCompanion toCompanion(bool nullToAbsent) {
    return GpsPointsCompanion(
      id: Value(id),
      tripId: Value(tripId),
      vehicleId: Value(vehicleId),
      latitude: Value(latitude),
      longitude: Value(longitude),
      altitude: altitude == null && nullToAbsent
          ? const Value.absent()
          : Value(altitude),
      speedKmh: speedKmh == null && nullToAbsent
          ? const Value.absent()
          : Value(speedKmh),
      heading: heading == null && nullToAbsent
          ? const Value.absent()
          : Value(heading),
      odometer: odometer == null && nullToAbsent
          ? const Value.absent()
          : Value(odometer),
      speedAccuracyKmh: speedAccuracyKmh == null && nullToAbsent
          ? const Value.absent()
          : Value(speedAccuracyKmh),
      horizontalAccuracy: horizontalAccuracy == null && nullToAbsent
          ? const Value.absent()
          : Value(horizontalAccuracy),
      timestamp: Value(timestamp),
      createdAt: Value(createdAt),
      syncedAt: syncedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(syncedAt),
    );
  }

  factory GpsPointRecord.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return GpsPointRecord(
      id: serializer.fromJson<String>(json['id']),
      tripId: serializer.fromJson<String>(json['tripId']),
      vehicleId: serializer.fromJson<String>(json['vehicleId']),
      latitude: serializer.fromJson<double>(json['latitude']),
      longitude: serializer.fromJson<double>(json['longitude']),
      altitude: serializer.fromJson<double?>(json['altitude']),
      speedKmh: serializer.fromJson<double?>(json['speedKmh']),
      heading: serializer.fromJson<double?>(json['heading']),
      odometer: serializer.fromJson<int?>(json['odometer']),
      speedAccuracyKmh: serializer.fromJson<double?>(json['speedAccuracyKmh']),
      horizontalAccuracy:
          serializer.fromJson<double?>(json['horizontalAccuracy']),
      timestamp: serializer.fromJson<DateTime>(json['timestamp']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      syncedAt: serializer.fromJson<DateTime?>(json['syncedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'tripId': serializer.toJson<String>(tripId),
      'vehicleId': serializer.toJson<String>(vehicleId),
      'latitude': serializer.toJson<double>(latitude),
      'longitude': serializer.toJson<double>(longitude),
      'altitude': serializer.toJson<double?>(altitude),
      'speedKmh': serializer.toJson<double?>(speedKmh),
      'heading': serializer.toJson<double?>(heading),
      'odometer': serializer.toJson<int?>(odometer),
      'speedAccuracyKmh': serializer.toJson<double?>(speedAccuracyKmh),
      'horizontalAccuracy': serializer.toJson<double?>(horizontalAccuracy),
      'timestamp': serializer.toJson<DateTime>(timestamp),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'syncedAt': serializer.toJson<DateTime?>(syncedAt),
    };
  }

  GpsPointRecord copyWith(
          {String? id,
          String? tripId,
          String? vehicleId,
          double? latitude,
          double? longitude,
          Value<double?> altitude = const Value.absent(),
          Value<double?> speedKmh = const Value.absent(),
          Value<double?> heading = const Value.absent(),
          Value<int?> odometer = const Value.absent(),
          Value<double?> speedAccuracyKmh = const Value.absent(),
          Value<double?> horizontalAccuracy = const Value.absent(),
          DateTime? timestamp,
          DateTime? createdAt,
          Value<DateTime?> syncedAt = const Value.absent()}) =>
      GpsPointRecord(
        id: id ?? this.id,
        tripId: tripId ?? this.tripId,
        vehicleId: vehicleId ?? this.vehicleId,
        latitude: latitude ?? this.latitude,
        longitude: longitude ?? this.longitude,
        altitude: altitude.present ? altitude.value : this.altitude,
        speedKmh: speedKmh.present ? speedKmh.value : this.speedKmh,
        heading: heading.present ? heading.value : this.heading,
        odometer: odometer.present ? odometer.value : this.odometer,
        speedAccuracyKmh: speedAccuracyKmh.present
            ? speedAccuracyKmh.value
            : this.speedAccuracyKmh,
        horizontalAccuracy: horizontalAccuracy.present
            ? horizontalAccuracy.value
            : this.horizontalAccuracy,
        timestamp: timestamp ?? this.timestamp,
        createdAt: createdAt ?? this.createdAt,
        syncedAt: syncedAt.present ? syncedAt.value : this.syncedAt,
      );
  GpsPointRecord copyWithCompanion(GpsPointsCompanion data) {
    return GpsPointRecord(
      id: data.id.present ? data.id.value : this.id,
      tripId: data.tripId.present ? data.tripId.value : this.tripId,
      vehicleId: data.vehicleId.present ? data.vehicleId.value : this.vehicleId,
      latitude: data.latitude.present ? data.latitude.value : this.latitude,
      longitude: data.longitude.present ? data.longitude.value : this.longitude,
      altitude: data.altitude.present ? data.altitude.value : this.altitude,
      speedKmh: data.speedKmh.present ? data.speedKmh.value : this.speedKmh,
      heading: data.heading.present ? data.heading.value : this.heading,
      odometer: data.odometer.present ? data.odometer.value : this.odometer,
      speedAccuracyKmh: data.speedAccuracyKmh.present
          ? data.speedAccuracyKmh.value
          : this.speedAccuracyKmh,
      horizontalAccuracy: data.horizontalAccuracy.present
          ? data.horizontalAccuracy.value
          : this.horizontalAccuracy,
      timestamp: data.timestamp.present ? data.timestamp.value : this.timestamp,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      syncedAt: data.syncedAt.present ? data.syncedAt.value : this.syncedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('GpsPointRecord(')
          ..write('id: $id, ')
          ..write('tripId: $tripId, ')
          ..write('vehicleId: $vehicleId, ')
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude, ')
          ..write('altitude: $altitude, ')
          ..write('speedKmh: $speedKmh, ')
          ..write('heading: $heading, ')
          ..write('odometer: $odometer, ')
          ..write('speedAccuracyKmh: $speedAccuracyKmh, ')
          ..write('horizontalAccuracy: $horizontalAccuracy, ')
          ..write('timestamp: $timestamp, ')
          ..write('createdAt: $createdAt, ')
          ..write('syncedAt: $syncedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      tripId,
      vehicleId,
      latitude,
      longitude,
      altitude,
      speedKmh,
      heading,
      odometer,
      speedAccuracyKmh,
      horizontalAccuracy,
      timestamp,
      createdAt,
      syncedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is GpsPointRecord &&
          other.id == this.id &&
          other.tripId == this.tripId &&
          other.vehicleId == this.vehicleId &&
          other.latitude == this.latitude &&
          other.longitude == this.longitude &&
          other.altitude == this.altitude &&
          other.speedKmh == this.speedKmh &&
          other.heading == this.heading &&
          other.odometer == this.odometer &&
          other.speedAccuracyKmh == this.speedAccuracyKmh &&
          other.horizontalAccuracy == this.horizontalAccuracy &&
          other.timestamp == this.timestamp &&
          other.createdAt == this.createdAt &&
          other.syncedAt == this.syncedAt);
}

class GpsPointsCompanion extends UpdateCompanion<GpsPointRecord> {
  final Value<String> id;
  final Value<String> tripId;
  final Value<String> vehicleId;
  final Value<double> latitude;
  final Value<double> longitude;
  final Value<double?> altitude;
  final Value<double?> speedKmh;
  final Value<double?> heading;
  final Value<int?> odometer;
  final Value<double?> speedAccuracyKmh;
  final Value<double?> horizontalAccuracy;
  final Value<DateTime> timestamp;
  final Value<DateTime> createdAt;
  final Value<DateTime?> syncedAt;
  final Value<int> rowid;
  const GpsPointsCompanion({
    this.id = const Value.absent(),
    this.tripId = const Value.absent(),
    this.vehicleId = const Value.absent(),
    this.latitude = const Value.absent(),
    this.longitude = const Value.absent(),
    this.altitude = const Value.absent(),
    this.speedKmh = const Value.absent(),
    this.heading = const Value.absent(),
    this.odometer = const Value.absent(),
    this.speedAccuracyKmh = const Value.absent(),
    this.horizontalAccuracy = const Value.absent(),
    this.timestamp = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.syncedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  GpsPointsCompanion.insert({
    required String id,
    required String tripId,
    required String vehicleId,
    required double latitude,
    required double longitude,
    this.altitude = const Value.absent(),
    this.speedKmh = const Value.absent(),
    this.heading = const Value.absent(),
    this.odometer = const Value.absent(),
    this.speedAccuracyKmh = const Value.absent(),
    this.horizontalAccuracy = const Value.absent(),
    required DateTime timestamp,
    required DateTime createdAt,
    this.syncedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        tripId = Value(tripId),
        vehicleId = Value(vehicleId),
        latitude = Value(latitude),
        longitude = Value(longitude),
        timestamp = Value(timestamp),
        createdAt = Value(createdAt);
  static Insertable<GpsPointRecord> custom({
    Expression<String>? id,
    Expression<String>? tripId,
    Expression<String>? vehicleId,
    Expression<double>? latitude,
    Expression<double>? longitude,
    Expression<double>? altitude,
    Expression<double>? speedKmh,
    Expression<double>? heading,
    Expression<int>? odometer,
    Expression<double>? speedAccuracyKmh,
    Expression<double>? horizontalAccuracy,
    Expression<DateTime>? timestamp,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? syncedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (tripId != null) 'trip_id': tripId,
      if (vehicleId != null) 'vehicle_id': vehicleId,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      if (altitude != null) 'altitude': altitude,
      if (speedKmh != null) 'speed_kmh': speedKmh,
      if (heading != null) 'heading': heading,
      if (odometer != null) 'odometer': odometer,
      if (speedAccuracyKmh != null) 'speed_accuracy_kmh': speedAccuracyKmh,
      if (horizontalAccuracy != null) 'horizontal_accuracy': horizontalAccuracy,
      if (timestamp != null) 'timestamp': timestamp,
      if (createdAt != null) 'created_at': createdAt,
      if (syncedAt != null) 'synced_at': syncedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  GpsPointsCompanion copyWith(
      {Value<String>? id,
      Value<String>? tripId,
      Value<String>? vehicleId,
      Value<double>? latitude,
      Value<double>? longitude,
      Value<double?>? altitude,
      Value<double?>? speedKmh,
      Value<double?>? heading,
      Value<int?>? odometer,
      Value<double?>? speedAccuracyKmh,
      Value<double?>? horizontalAccuracy,
      Value<DateTime>? timestamp,
      Value<DateTime>? createdAt,
      Value<DateTime?>? syncedAt,
      Value<int>? rowid}) {
    return GpsPointsCompanion(
      id: id ?? this.id,
      tripId: tripId ?? this.tripId,
      vehicleId: vehicleId ?? this.vehicleId,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      altitude: altitude ?? this.altitude,
      speedKmh: speedKmh ?? this.speedKmh,
      heading: heading ?? this.heading,
      odometer: odometer ?? this.odometer,
      speedAccuracyKmh: speedAccuracyKmh ?? this.speedAccuracyKmh,
      horizontalAccuracy: horizontalAccuracy ?? this.horizontalAccuracy,
      timestamp: timestamp ?? this.timestamp,
      createdAt: createdAt ?? this.createdAt,
      syncedAt: syncedAt ?? this.syncedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (tripId.present) {
      map['trip_id'] = Variable<String>(tripId.value);
    }
    if (vehicleId.present) {
      map['vehicle_id'] = Variable<String>(vehicleId.value);
    }
    if (latitude.present) {
      map['latitude'] = Variable<double>(latitude.value);
    }
    if (longitude.present) {
      map['longitude'] = Variable<double>(longitude.value);
    }
    if (altitude.present) {
      map['altitude'] = Variable<double>(altitude.value);
    }
    if (speedKmh.present) {
      map['speed_kmh'] = Variable<double>(speedKmh.value);
    }
    if (heading.present) {
      map['heading'] = Variable<double>(heading.value);
    }
    if (odometer.present) {
      map['odometer'] = Variable<int>(odometer.value);
    }
    if (speedAccuracyKmh.present) {
      map['speed_accuracy_kmh'] = Variable<double>(speedAccuracyKmh.value);
    }
    if (horizontalAccuracy.present) {
      map['horizontal_accuracy'] = Variable<double>(horizontalAccuracy.value);
    }
    if (timestamp.present) {
      map['timestamp'] = Variable<DateTime>(timestamp.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (syncedAt.present) {
      map['synced_at'] = Variable<DateTime>(syncedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('GpsPointsCompanion(')
          ..write('id: $id, ')
          ..write('tripId: $tripId, ')
          ..write('vehicleId: $vehicleId, ')
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude, ')
          ..write('altitude: $altitude, ')
          ..write('speedKmh: $speedKmh, ')
          ..write('heading: $heading, ')
          ..write('odometer: $odometer, ')
          ..write('speedAccuracyKmh: $speedAccuracyKmh, ')
          ..write('horizontalAccuracy: $horizontalAccuracy, ')
          ..write('timestamp: $timestamp, ')
          ..write('createdAt: $createdAt, ')
          ..write('syncedAt: $syncedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MaintenanceRecordsTable extends MaintenanceRecords
    with TableInfo<$MaintenanceRecordsTable, MaintenanceRecord> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MaintenanceRecordsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _vehicleIdMeta =
      const VerificationMeta('vehicleId');
  @override
  late final GeneratedColumn<String> vehicleId = GeneratedColumn<String>(
      'vehicle_id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES vehicles (id)'));
  static const VerificationMeta _serviceTypeMeta =
      const VerificationMeta('serviceType');
  @override
  late final GeneratedColumn<String> serviceType = GeneratedColumn<String>(
      'service_type', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _serviceDateMeta =
      const VerificationMeta('serviceDate');
  @override
  late final GeneratedColumn<DateTime> serviceDate = GeneratedColumn<DateTime>(
      'service_date', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _odometerKmMeta =
      const VerificationMeta('odometerKm');
  @override
  late final GeneratedColumn<int> odometerKm = GeneratedColumn<int>(
      'odometer_km', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _costMeta = const VerificationMeta('cost');
  @override
  late final GeneratedColumn<double> cost = GeneratedColumn<double>(
      'cost', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _partsReplacedMeta =
      const VerificationMeta('partsReplaced');
  @override
  late final GeneratedColumn<String> partsReplaced = GeneratedColumn<String>(
      'parts_replaced', aliasedName, false,
      additionalChecks: GeneratedColumn.checkTextLength(
          minTextLength: 0, maxTextLength: 2000),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _technicianMeta =
      const VerificationMeta('technician');
  @override
  late final GeneratedColumn<String> technician = GeneratedColumn<String>(
      'technician', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 0, maxTextLength: 200),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _serviceCenterMeta =
      const VerificationMeta('serviceCenter');
  @override
  late final GeneratedColumn<String> serviceCenter = GeneratedColumn<String>(
      'service_center', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 0, maxTextLength: 200),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _notesMeta = const VerificationMeta('notes');
  @override
  late final GeneratedColumn<String> notes = GeneratedColumn<String>(
      'notes', aliasedName, false,
      additionalChecks: GeneratedColumn.checkTextLength(
          minTextLength: 0, maxTextLength: 2000),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        vehicleId,
        serviceType,
        serviceDate,
        odometerKm,
        cost,
        partsReplaced,
        technician,
        serviceCenter,
        notes
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'maintenance_records';
  @override
  VerificationContext validateIntegrity(Insertable<MaintenanceRecord> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('vehicle_id')) {
      context.handle(_vehicleIdMeta,
          vehicleId.isAcceptableOrUnknown(data['vehicle_id']!, _vehicleIdMeta));
    } else if (isInserting) {
      context.missing(_vehicleIdMeta);
    }
    if (data.containsKey('service_type')) {
      context.handle(
          _serviceTypeMeta,
          serviceType.isAcceptableOrUnknown(
              data['service_type']!, _serviceTypeMeta));
    } else if (isInserting) {
      context.missing(_serviceTypeMeta);
    }
    if (data.containsKey('service_date')) {
      context.handle(
          _serviceDateMeta,
          serviceDate.isAcceptableOrUnknown(
              data['service_date']!, _serviceDateMeta));
    } else if (isInserting) {
      context.missing(_serviceDateMeta);
    }
    if (data.containsKey('odometer_km')) {
      context.handle(
          _odometerKmMeta,
          odometerKm.isAcceptableOrUnknown(
              data['odometer_km']!, _odometerKmMeta));
    } else if (isInserting) {
      context.missing(_odometerKmMeta);
    }
    if (data.containsKey('cost')) {
      context.handle(
          _costMeta, cost.isAcceptableOrUnknown(data['cost']!, _costMeta));
    } else if (isInserting) {
      context.missing(_costMeta);
    }
    if (data.containsKey('parts_replaced')) {
      context.handle(
          _partsReplacedMeta,
          partsReplaced.isAcceptableOrUnknown(
              data['parts_replaced']!, _partsReplacedMeta));
    } else if (isInserting) {
      context.missing(_partsReplacedMeta);
    }
    if (data.containsKey('technician')) {
      context.handle(
          _technicianMeta,
          technician.isAcceptableOrUnknown(
              data['technician']!, _technicianMeta));
    } else if (isInserting) {
      context.missing(_technicianMeta);
    }
    if (data.containsKey('service_center')) {
      context.handle(
          _serviceCenterMeta,
          serviceCenter.isAcceptableOrUnknown(
              data['service_center']!, _serviceCenterMeta));
    } else if (isInserting) {
      context.missing(_serviceCenterMeta);
    }
    if (data.containsKey('notes')) {
      context.handle(
          _notesMeta, notes.isAcceptableOrUnknown(data['notes']!, _notesMeta));
    } else if (isInserting) {
      context.missing(_notesMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MaintenanceRecord map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MaintenanceRecord(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      vehicleId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}vehicle_id'])!,
      serviceType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}service_type'])!,
      serviceDate: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}service_date'])!,
      odometerKm: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}odometer_km'])!,
      cost: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}cost'])!,
      partsReplaced: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}parts_replaced'])!,
      technician: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}technician'])!,
      serviceCenter: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}service_center'])!,
      notes: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}notes'])!,
    );
  }

  @override
  $MaintenanceRecordsTable createAlias(String alias) {
    return $MaintenanceRecordsTable(attachedDatabase, alias);
  }
}

class MaintenanceRecord extends DataClass
    implements Insertable<MaintenanceRecord> {
  final String id;
  final String vehicleId;
  final String serviceType;
  final DateTime serviceDate;
  final int odometerKm;
  final double cost;
  final String partsReplaced;
  final String technician;
  final String serviceCenter;
  final String notes;
  const MaintenanceRecord(
      {required this.id,
      required this.vehicleId,
      required this.serviceType,
      required this.serviceDate,
      required this.odometerKm,
      required this.cost,
      required this.partsReplaced,
      required this.technician,
      required this.serviceCenter,
      required this.notes});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['vehicle_id'] = Variable<String>(vehicleId);
    map['service_type'] = Variable<String>(serviceType);
    map['service_date'] = Variable<DateTime>(serviceDate);
    map['odometer_km'] = Variable<int>(odometerKm);
    map['cost'] = Variable<double>(cost);
    map['parts_replaced'] = Variable<String>(partsReplaced);
    map['technician'] = Variable<String>(technician);
    map['service_center'] = Variable<String>(serviceCenter);
    map['notes'] = Variable<String>(notes);
    return map;
  }

  MaintenanceRecordsCompanion toCompanion(bool nullToAbsent) {
    return MaintenanceRecordsCompanion(
      id: Value(id),
      vehicleId: Value(vehicleId),
      serviceType: Value(serviceType),
      serviceDate: Value(serviceDate),
      odometerKm: Value(odometerKm),
      cost: Value(cost),
      partsReplaced: Value(partsReplaced),
      technician: Value(technician),
      serviceCenter: Value(serviceCenter),
      notes: Value(notes),
    );
  }

  factory MaintenanceRecord.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MaintenanceRecord(
      id: serializer.fromJson<String>(json['id']),
      vehicleId: serializer.fromJson<String>(json['vehicleId']),
      serviceType: serializer.fromJson<String>(json['serviceType']),
      serviceDate: serializer.fromJson<DateTime>(json['serviceDate']),
      odometerKm: serializer.fromJson<int>(json['odometerKm']),
      cost: serializer.fromJson<double>(json['cost']),
      partsReplaced: serializer.fromJson<String>(json['partsReplaced']),
      technician: serializer.fromJson<String>(json['technician']),
      serviceCenter: serializer.fromJson<String>(json['serviceCenter']),
      notes: serializer.fromJson<String>(json['notes']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'vehicleId': serializer.toJson<String>(vehicleId),
      'serviceType': serializer.toJson<String>(serviceType),
      'serviceDate': serializer.toJson<DateTime>(serviceDate),
      'odometerKm': serializer.toJson<int>(odometerKm),
      'cost': serializer.toJson<double>(cost),
      'partsReplaced': serializer.toJson<String>(partsReplaced),
      'technician': serializer.toJson<String>(technician),
      'serviceCenter': serializer.toJson<String>(serviceCenter),
      'notes': serializer.toJson<String>(notes),
    };
  }

  MaintenanceRecord copyWith(
          {String? id,
          String? vehicleId,
          String? serviceType,
          DateTime? serviceDate,
          int? odometerKm,
          double? cost,
          String? partsReplaced,
          String? technician,
          String? serviceCenter,
          String? notes}) =>
      MaintenanceRecord(
        id: id ?? this.id,
        vehicleId: vehicleId ?? this.vehicleId,
        serviceType: serviceType ?? this.serviceType,
        serviceDate: serviceDate ?? this.serviceDate,
        odometerKm: odometerKm ?? this.odometerKm,
        cost: cost ?? this.cost,
        partsReplaced: partsReplaced ?? this.partsReplaced,
        technician: technician ?? this.technician,
        serviceCenter: serviceCenter ?? this.serviceCenter,
        notes: notes ?? this.notes,
      );
  MaintenanceRecord copyWithCompanion(MaintenanceRecordsCompanion data) {
    return MaintenanceRecord(
      id: data.id.present ? data.id.value : this.id,
      vehicleId: data.vehicleId.present ? data.vehicleId.value : this.vehicleId,
      serviceType:
          data.serviceType.present ? data.serviceType.value : this.serviceType,
      serviceDate:
          data.serviceDate.present ? data.serviceDate.value : this.serviceDate,
      odometerKm:
          data.odometerKm.present ? data.odometerKm.value : this.odometerKm,
      cost: data.cost.present ? data.cost.value : this.cost,
      partsReplaced: data.partsReplaced.present
          ? data.partsReplaced.value
          : this.partsReplaced,
      technician:
          data.technician.present ? data.technician.value : this.technician,
      serviceCenter: data.serviceCenter.present
          ? data.serviceCenter.value
          : this.serviceCenter,
      notes: data.notes.present ? data.notes.value : this.notes,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MaintenanceRecord(')
          ..write('id: $id, ')
          ..write('vehicleId: $vehicleId, ')
          ..write('serviceType: $serviceType, ')
          ..write('serviceDate: $serviceDate, ')
          ..write('odometerKm: $odometerKm, ')
          ..write('cost: $cost, ')
          ..write('partsReplaced: $partsReplaced, ')
          ..write('technician: $technician, ')
          ..write('serviceCenter: $serviceCenter, ')
          ..write('notes: $notes')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, vehicleId, serviceType, serviceDate,
      odometerKm, cost, partsReplaced, technician, serviceCenter, notes);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MaintenanceRecord &&
          other.id == this.id &&
          other.vehicleId == this.vehicleId &&
          other.serviceType == this.serviceType &&
          other.serviceDate == this.serviceDate &&
          other.odometerKm == this.odometerKm &&
          other.cost == this.cost &&
          other.partsReplaced == this.partsReplaced &&
          other.technician == this.technician &&
          other.serviceCenter == this.serviceCenter &&
          other.notes == this.notes);
}

class MaintenanceRecordsCompanion extends UpdateCompanion<MaintenanceRecord> {
  final Value<String> id;
  final Value<String> vehicleId;
  final Value<String> serviceType;
  final Value<DateTime> serviceDate;
  final Value<int> odometerKm;
  final Value<double> cost;
  final Value<String> partsReplaced;
  final Value<String> technician;
  final Value<String> serviceCenter;
  final Value<String> notes;
  final Value<int> rowid;
  const MaintenanceRecordsCompanion({
    this.id = const Value.absent(),
    this.vehicleId = const Value.absent(),
    this.serviceType = const Value.absent(),
    this.serviceDate = const Value.absent(),
    this.odometerKm = const Value.absent(),
    this.cost = const Value.absent(),
    this.partsReplaced = const Value.absent(),
    this.technician = const Value.absent(),
    this.serviceCenter = const Value.absent(),
    this.notes = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MaintenanceRecordsCompanion.insert({
    required String id,
    required String vehicleId,
    required String serviceType,
    required DateTime serviceDate,
    required int odometerKm,
    required double cost,
    required String partsReplaced,
    required String technician,
    required String serviceCenter,
    required String notes,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        vehicleId = Value(vehicleId),
        serviceType = Value(serviceType),
        serviceDate = Value(serviceDate),
        odometerKm = Value(odometerKm),
        cost = Value(cost),
        partsReplaced = Value(partsReplaced),
        technician = Value(technician),
        serviceCenter = Value(serviceCenter),
        notes = Value(notes);
  static Insertable<MaintenanceRecord> custom({
    Expression<String>? id,
    Expression<String>? vehicleId,
    Expression<String>? serviceType,
    Expression<DateTime>? serviceDate,
    Expression<int>? odometerKm,
    Expression<double>? cost,
    Expression<String>? partsReplaced,
    Expression<String>? technician,
    Expression<String>? serviceCenter,
    Expression<String>? notes,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (vehicleId != null) 'vehicle_id': vehicleId,
      if (serviceType != null) 'service_type': serviceType,
      if (serviceDate != null) 'service_date': serviceDate,
      if (odometerKm != null) 'odometer_km': odometerKm,
      if (cost != null) 'cost': cost,
      if (partsReplaced != null) 'parts_replaced': partsReplaced,
      if (technician != null) 'technician': technician,
      if (serviceCenter != null) 'service_center': serviceCenter,
      if (notes != null) 'notes': notes,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MaintenanceRecordsCompanion copyWith(
      {Value<String>? id,
      Value<String>? vehicleId,
      Value<String>? serviceType,
      Value<DateTime>? serviceDate,
      Value<int>? odometerKm,
      Value<double>? cost,
      Value<String>? partsReplaced,
      Value<String>? technician,
      Value<String>? serviceCenter,
      Value<String>? notes,
      Value<int>? rowid}) {
    return MaintenanceRecordsCompanion(
      id: id ?? this.id,
      vehicleId: vehicleId ?? this.vehicleId,
      serviceType: serviceType ?? this.serviceType,
      serviceDate: serviceDate ?? this.serviceDate,
      odometerKm: odometerKm ?? this.odometerKm,
      cost: cost ?? this.cost,
      partsReplaced: partsReplaced ?? this.partsReplaced,
      technician: technician ?? this.technician,
      serviceCenter: serviceCenter ?? this.serviceCenter,
      notes: notes ?? this.notes,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (vehicleId.present) {
      map['vehicle_id'] = Variable<String>(vehicleId.value);
    }
    if (serviceType.present) {
      map['service_type'] = Variable<String>(serviceType.value);
    }
    if (serviceDate.present) {
      map['service_date'] = Variable<DateTime>(serviceDate.value);
    }
    if (odometerKm.present) {
      map['odometer_km'] = Variable<int>(odometerKm.value);
    }
    if (cost.present) {
      map['cost'] = Variable<double>(cost.value);
    }
    if (partsReplaced.present) {
      map['parts_replaced'] = Variable<String>(partsReplaced.value);
    }
    if (technician.present) {
      map['technician'] = Variable<String>(technician.value);
    }
    if (serviceCenter.present) {
      map['service_center'] = Variable<String>(serviceCenter.value);
    }
    if (notes.present) {
      map['notes'] = Variable<String>(notes.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MaintenanceRecordsCompanion(')
          ..write('id: $id, ')
          ..write('vehicleId: $vehicleId, ')
          ..write('serviceType: $serviceType, ')
          ..write('serviceDate: $serviceDate, ')
          ..write('odometerKm: $odometerKm, ')
          ..write('cost: $cost, ')
          ..write('partsReplaced: $partsReplaced, ')
          ..write('technician: $technician, ')
          ..write('serviceCenter: $serviceCenter, ')
          ..write('notes: $notes, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $SyncQueueTable extends SyncQueue
    with TableInfo<$SyncQueueTable, SyncQueueData> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $SyncQueueTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _targetTableMeta =
      const VerificationMeta('targetTable');
  @override
  late final GeneratedColumn<String> targetTable = GeneratedColumn<String>(
      'table_name', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 50),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _recordIdMeta =
      const VerificationMeta('recordId');
  @override
  late final GeneratedColumn<String> recordId = GeneratedColumn<String>(
      'record_id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _operationMeta =
      const VerificationMeta('operation');
  @override
  late final GeneratedColumn<String> operation = GeneratedColumn<String>(
      'operation', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 20),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _payloadMeta =
      const VerificationMeta('payload');
  @override
  late final GeneratedColumn<String> payload =
      GeneratedColumn<String>('payload', aliasedName, false,
          additionalChecks: GeneratedColumn.checkTextLength(
            minTextLength: 0,
          ),
          type: DriftSqlType.string,
          requiredDuringInsert: true);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns =>
      [id, targetTable, recordId, operation, payload, createdAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'sync_queue';
  @override
  VerificationContext validateIntegrity(Insertable<SyncQueueData> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('table_name')) {
      context.handle(
          _targetTableMeta,
          targetTable.isAcceptableOrUnknown(
              data['table_name']!, _targetTableMeta));
    } else if (isInserting) {
      context.missing(_targetTableMeta);
    }
    if (data.containsKey('record_id')) {
      context.handle(_recordIdMeta,
          recordId.isAcceptableOrUnknown(data['record_id']!, _recordIdMeta));
    } else if (isInserting) {
      context.missing(_recordIdMeta);
    }
    if (data.containsKey('operation')) {
      context.handle(_operationMeta,
          operation.isAcceptableOrUnknown(data['operation']!, _operationMeta));
    } else if (isInserting) {
      context.missing(_operationMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(_payloadMeta,
          payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta));
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  SyncQueueData map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return SyncQueueData(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      targetTable: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}table_name'])!,
      recordId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}record_id'])!,
      operation: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}operation'])!,
      payload: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}payload'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $SyncQueueTable createAlias(String alias) {
    return $SyncQueueTable(attachedDatabase, alias);
  }
}

class SyncQueueData extends DataClass implements Insertable<SyncQueueData> {
  final int id;
  final String targetTable;
  final String recordId;
  final String operation;
  final String payload;
  final DateTime createdAt;
  const SyncQueueData(
      {required this.id,
      required this.targetTable,
      required this.recordId,
      required this.operation,
      required this.payload,
      required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['table_name'] = Variable<String>(targetTable);
    map['record_id'] = Variable<String>(recordId);
    map['operation'] = Variable<String>(operation);
    map['payload'] = Variable<String>(payload);
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  SyncQueueCompanion toCompanion(bool nullToAbsent) {
    return SyncQueueCompanion(
      id: Value(id),
      targetTable: Value(targetTable),
      recordId: Value(recordId),
      operation: Value(operation),
      payload: Value(payload),
      createdAt: Value(createdAt),
    );
  }

  factory SyncQueueData.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return SyncQueueData(
      id: serializer.fromJson<int>(json['id']),
      targetTable: serializer.fromJson<String>(json['targetTable']),
      recordId: serializer.fromJson<String>(json['recordId']),
      operation: serializer.fromJson<String>(json['operation']),
      payload: serializer.fromJson<String>(json['payload']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'targetTable': serializer.toJson<String>(targetTable),
      'recordId': serializer.toJson<String>(recordId),
      'operation': serializer.toJson<String>(operation),
      'payload': serializer.toJson<String>(payload),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  SyncQueueData copyWith(
          {int? id,
          String? targetTable,
          String? recordId,
          String? operation,
          String? payload,
          DateTime? createdAt}) =>
      SyncQueueData(
        id: id ?? this.id,
        targetTable: targetTable ?? this.targetTable,
        recordId: recordId ?? this.recordId,
        operation: operation ?? this.operation,
        payload: payload ?? this.payload,
        createdAt: createdAt ?? this.createdAt,
      );
  SyncQueueData copyWithCompanion(SyncQueueCompanion data) {
    return SyncQueueData(
      id: data.id.present ? data.id.value : this.id,
      targetTable:
          data.targetTable.present ? data.targetTable.value : this.targetTable,
      recordId: data.recordId.present ? data.recordId.value : this.recordId,
      operation: data.operation.present ? data.operation.value : this.operation,
      payload: data.payload.present ? data.payload.value : this.payload,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('SyncQueueData(')
          ..write('id: $id, ')
          ..write('targetTable: $targetTable, ')
          ..write('recordId: $recordId, ')
          ..write('operation: $operation, ')
          ..write('payload: $payload, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, targetTable, recordId, operation, payload, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is SyncQueueData &&
          other.id == this.id &&
          other.targetTable == this.targetTable &&
          other.recordId == this.recordId &&
          other.operation == this.operation &&
          other.payload == this.payload &&
          other.createdAt == this.createdAt);
}

class SyncQueueCompanion extends UpdateCompanion<SyncQueueData> {
  final Value<int> id;
  final Value<String> targetTable;
  final Value<String> recordId;
  final Value<String> operation;
  final Value<String> payload;
  final Value<DateTime> createdAt;
  const SyncQueueCompanion({
    this.id = const Value.absent(),
    this.targetTable = const Value.absent(),
    this.recordId = const Value.absent(),
    this.operation = const Value.absent(),
    this.payload = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  SyncQueueCompanion.insert({
    this.id = const Value.absent(),
    required String targetTable,
    required String recordId,
    required String operation,
    required String payload,
    required DateTime createdAt,
  })  : targetTable = Value(targetTable),
        recordId = Value(recordId),
        operation = Value(operation),
        payload = Value(payload),
        createdAt = Value(createdAt);
  static Insertable<SyncQueueData> custom({
    Expression<int>? id,
    Expression<String>? targetTable,
    Expression<String>? recordId,
    Expression<String>? operation,
    Expression<String>? payload,
    Expression<DateTime>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (targetTable != null) 'table_name': targetTable,
      if (recordId != null) 'record_id': recordId,
      if (operation != null) 'operation': operation,
      if (payload != null) 'payload': payload,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  SyncQueueCompanion copyWith(
      {Value<int>? id,
      Value<String>? targetTable,
      Value<String>? recordId,
      Value<String>? operation,
      Value<String>? payload,
      Value<DateTime>? createdAt}) {
    return SyncQueueCompanion(
      id: id ?? this.id,
      targetTable: targetTable ?? this.targetTable,
      recordId: recordId ?? this.recordId,
      operation: operation ?? this.operation,
      payload: payload ?? this.payload,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (targetTable.present) {
      map['table_name'] = Variable<String>(targetTable.value);
    }
    if (recordId.present) {
      map['record_id'] = Variable<String>(recordId.value);
    }
    if (operation.present) {
      map['operation'] = Variable<String>(operation.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('SyncQueueCompanion(')
          ..write('id: $id, ')
          ..write('targetTable: $targetTable, ')
          ..write('recordId: $recordId, ')
          ..write('operation: $operation, ')
          ..write('payload: $payload, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $MapCategoriesTable extends MapCategories
    with TableInfo<$MapCategoriesTable, MapCategoryRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MapCategoriesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 50),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 60),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _iconMeta = const VerificationMeta('icon');
  @override
  late final GeneratedColumn<String> icon = GeneratedColumn<String>(
      'icon', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 40),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _colorMeta = const VerificationMeta('color');
  @override
  late final GeneratedColumn<String> color = GeneratedColumn<String>(
      'color', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 9),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _attributeSchemaMeta =
      const VerificationMeta('attributeSchema');
  @override
  late final GeneratedColumn<String> attributeSchema = GeneratedColumn<String>(
      'attribute_schema', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('{}'));
  static const VerificationMeta _isActiveMeta =
      const VerificationMeta('isActive');
  @override
  late final GeneratedColumn<bool> isActive = GeneratedColumn<bool>(
      'is_active', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("is_active" IN (0, 1))'),
      defaultValue: const Constant(true));
  static const VerificationMeta _sortOrderMeta =
      const VerificationMeta('sortOrder');
  @override
  late final GeneratedColumn<int> sortOrder = GeneratedColumn<int>(
      'sort_order', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  @override
  List<GeneratedColumn> get $columns =>
      [id, name, icon, color, attributeSchema, isActive, sortOrder];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'map_categories';
  @override
  VerificationContext validateIntegrity(Insertable<MapCategoryRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('icon')) {
      context.handle(
          _iconMeta, icon.isAcceptableOrUnknown(data['icon']!, _iconMeta));
    } else if (isInserting) {
      context.missing(_iconMeta);
    }
    if (data.containsKey('color')) {
      context.handle(
          _colorMeta, color.isAcceptableOrUnknown(data['color']!, _colorMeta));
    } else if (isInserting) {
      context.missing(_colorMeta);
    }
    if (data.containsKey('attribute_schema')) {
      context.handle(
          _attributeSchemaMeta,
          attributeSchema.isAcceptableOrUnknown(
              data['attribute_schema']!, _attributeSchemaMeta));
    }
    if (data.containsKey('is_active')) {
      context.handle(_isActiveMeta,
          isActive.isAcceptableOrUnknown(data['is_active']!, _isActiveMeta));
    }
    if (data.containsKey('sort_order')) {
      context.handle(_sortOrderMeta,
          sortOrder.isAcceptableOrUnknown(data['sort_order']!, _sortOrderMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MapCategoryRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MapCategoryRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      icon: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}icon'])!,
      color: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}color'])!,
      attributeSchema: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}attribute_schema'])!,
      isActive: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_active'])!,
      sortOrder: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}sort_order'])!,
    );
  }

  @override
  $MapCategoriesTable createAlias(String alias) {
    return $MapCategoriesTable(attachedDatabase, alias);
  }
}

class MapCategoryRow extends DataClass implements Insertable<MapCategoryRow> {
  final String id;
  final String name;
  final String icon;
  final String color;
  final String attributeSchema;
  final bool isActive;
  final int sortOrder;
  const MapCategoryRow(
      {required this.id,
      required this.name,
      required this.icon,
      required this.color,
      required this.attributeSchema,
      required this.isActive,
      required this.sortOrder});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['icon'] = Variable<String>(icon);
    map['color'] = Variable<String>(color);
    map['attribute_schema'] = Variable<String>(attributeSchema);
    map['is_active'] = Variable<bool>(isActive);
    map['sort_order'] = Variable<int>(sortOrder);
    return map;
  }

  MapCategoriesCompanion toCompanion(bool nullToAbsent) {
    return MapCategoriesCompanion(
      id: Value(id),
      name: Value(name),
      icon: Value(icon),
      color: Value(color),
      attributeSchema: Value(attributeSchema),
      isActive: Value(isActive),
      sortOrder: Value(sortOrder),
    );
  }

  factory MapCategoryRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MapCategoryRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      icon: serializer.fromJson<String>(json['icon']),
      color: serializer.fromJson<String>(json['color']),
      attributeSchema: serializer.fromJson<String>(json['attributeSchema']),
      isActive: serializer.fromJson<bool>(json['isActive']),
      sortOrder: serializer.fromJson<int>(json['sortOrder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'icon': serializer.toJson<String>(icon),
      'color': serializer.toJson<String>(color),
      'attributeSchema': serializer.toJson<String>(attributeSchema),
      'isActive': serializer.toJson<bool>(isActive),
      'sortOrder': serializer.toJson<int>(sortOrder),
    };
  }

  MapCategoryRow copyWith(
          {String? id,
          String? name,
          String? icon,
          String? color,
          String? attributeSchema,
          bool? isActive,
          int? sortOrder}) =>
      MapCategoryRow(
        id: id ?? this.id,
        name: name ?? this.name,
        icon: icon ?? this.icon,
        color: color ?? this.color,
        attributeSchema: attributeSchema ?? this.attributeSchema,
        isActive: isActive ?? this.isActive,
        sortOrder: sortOrder ?? this.sortOrder,
      );
  MapCategoryRow copyWithCompanion(MapCategoriesCompanion data) {
    return MapCategoryRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      icon: data.icon.present ? data.icon.value : this.icon,
      color: data.color.present ? data.color.value : this.color,
      attributeSchema: data.attributeSchema.present
          ? data.attributeSchema.value
          : this.attributeSchema,
      isActive: data.isActive.present ? data.isActive.value : this.isActive,
      sortOrder: data.sortOrder.present ? data.sortOrder.value : this.sortOrder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MapCategoryRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('icon: $icon, ')
          ..write('color: $color, ')
          ..write('attributeSchema: $attributeSchema, ')
          ..write('isActive: $isActive, ')
          ..write('sortOrder: $sortOrder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, name, icon, color, attributeSchema, isActive, sortOrder);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MapCategoryRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.icon == this.icon &&
          other.color == this.color &&
          other.attributeSchema == this.attributeSchema &&
          other.isActive == this.isActive &&
          other.sortOrder == this.sortOrder);
}

class MapCategoriesCompanion extends UpdateCompanion<MapCategoryRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> icon;
  final Value<String> color;
  final Value<String> attributeSchema;
  final Value<bool> isActive;
  final Value<int> sortOrder;
  final Value<int> rowid;
  const MapCategoriesCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.icon = const Value.absent(),
    this.color = const Value.absent(),
    this.attributeSchema = const Value.absent(),
    this.isActive = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MapCategoriesCompanion.insert({
    required String id,
    required String name,
    required String icon,
    required String color,
    this.attributeSchema = const Value.absent(),
    this.isActive = const Value.absent(),
    this.sortOrder = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        name = Value(name),
        icon = Value(icon),
        color = Value(color);
  static Insertable<MapCategoryRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? icon,
    Expression<String>? color,
    Expression<String>? attributeSchema,
    Expression<bool>? isActive,
    Expression<int>? sortOrder,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (icon != null) 'icon': icon,
      if (color != null) 'color': color,
      if (attributeSchema != null) 'attribute_schema': attributeSchema,
      if (isActive != null) 'is_active': isActive,
      if (sortOrder != null) 'sort_order': sortOrder,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MapCategoriesCompanion copyWith(
      {Value<String>? id,
      Value<String>? name,
      Value<String>? icon,
      Value<String>? color,
      Value<String>? attributeSchema,
      Value<bool>? isActive,
      Value<int>? sortOrder,
      Value<int>? rowid}) {
    return MapCategoriesCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      icon: icon ?? this.icon,
      color: color ?? this.color,
      attributeSchema: attributeSchema ?? this.attributeSchema,
      isActive: isActive ?? this.isActive,
      sortOrder: sortOrder ?? this.sortOrder,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (icon.present) {
      map['icon'] = Variable<String>(icon.value);
    }
    if (color.present) {
      map['color'] = Variable<String>(color.value);
    }
    if (attributeSchema.present) {
      map['attribute_schema'] = Variable<String>(attributeSchema.value);
    }
    if (isActive.present) {
      map['is_active'] = Variable<bool>(isActive.value);
    }
    if (sortOrder.present) {
      map['sort_order'] = Variable<int>(sortOrder.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MapCategoriesCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('icon: $icon, ')
          ..write('color: $color, ')
          ..write('attributeSchema: $attributeSchema, ')
          ..write('isActive: $isActive, ')
          ..write('sortOrder: $sortOrder, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MapSpecializationsTable extends MapSpecializations
    with TableInfo<$MapSpecializationsTable, MapSpecializationRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MapSpecializationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 50),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _categoryIdMeta =
      const VerificationMeta('categoryId');
  @override
  late final GeneratedColumn<String> categoryId = GeneratedColumn<String>(
      'category_id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 50),
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES map_categories (id)'));
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 60),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _descriptionMeta =
      const VerificationMeta('description');
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
      'description', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _isActiveMeta =
      const VerificationMeta('isActive');
  @override
  late final GeneratedColumn<bool> isActive = GeneratedColumn<bool>(
      'is_active', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("is_active" IN (0, 1))'),
      defaultValue: const Constant(true));
  @override
  List<GeneratedColumn> get $columns =>
      [id, categoryId, name, description, isActive];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'map_specializations';
  @override
  VerificationContext validateIntegrity(
      Insertable<MapSpecializationRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('category_id')) {
      context.handle(
          _categoryIdMeta,
          categoryId.isAcceptableOrUnknown(
              data['category_id']!, _categoryIdMeta));
    } else if (isInserting) {
      context.missing(_categoryIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
          _descriptionMeta,
          description.isAcceptableOrUnknown(
              data['description']!, _descriptionMeta));
    }
    if (data.containsKey('is_active')) {
      context.handle(_isActiveMeta,
          isActive.isAcceptableOrUnknown(data['is_active']!, _isActiveMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id, categoryId};
  @override
  MapSpecializationRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MapSpecializationRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      categoryId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}category_id'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      description: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}description'])!,
      isActive: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}is_active'])!,
    );
  }

  @override
  $MapSpecializationsTable createAlias(String alias) {
    return $MapSpecializationsTable(attachedDatabase, alias);
  }
}

class MapSpecializationRow extends DataClass
    implements Insertable<MapSpecializationRow> {
  final String id;
  final String categoryId;
  final String name;
  final String description;
  final bool isActive;
  const MapSpecializationRow(
      {required this.id,
      required this.categoryId,
      required this.name,
      required this.description,
      required this.isActive});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['category_id'] = Variable<String>(categoryId);
    map['name'] = Variable<String>(name);
    map['description'] = Variable<String>(description);
    map['is_active'] = Variable<bool>(isActive);
    return map;
  }

  MapSpecializationsCompanion toCompanion(bool nullToAbsent) {
    return MapSpecializationsCompanion(
      id: Value(id),
      categoryId: Value(categoryId),
      name: Value(name),
      description: Value(description),
      isActive: Value(isActive),
    );
  }

  factory MapSpecializationRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MapSpecializationRow(
      id: serializer.fromJson<String>(json['id']),
      categoryId: serializer.fromJson<String>(json['categoryId']),
      name: serializer.fromJson<String>(json['name']),
      description: serializer.fromJson<String>(json['description']),
      isActive: serializer.fromJson<bool>(json['isActive']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'categoryId': serializer.toJson<String>(categoryId),
      'name': serializer.toJson<String>(name),
      'description': serializer.toJson<String>(description),
      'isActive': serializer.toJson<bool>(isActive),
    };
  }

  MapSpecializationRow copyWith(
          {String? id,
          String? categoryId,
          String? name,
          String? description,
          bool? isActive}) =>
      MapSpecializationRow(
        id: id ?? this.id,
        categoryId: categoryId ?? this.categoryId,
        name: name ?? this.name,
        description: description ?? this.description,
        isActive: isActive ?? this.isActive,
      );
  MapSpecializationRow copyWithCompanion(MapSpecializationsCompanion data) {
    return MapSpecializationRow(
      id: data.id.present ? data.id.value : this.id,
      categoryId:
          data.categoryId.present ? data.categoryId.value : this.categoryId,
      name: data.name.present ? data.name.value : this.name,
      description:
          data.description.present ? data.description.value : this.description,
      isActive: data.isActive.present ? data.isActive.value : this.isActive,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MapSpecializationRow(')
          ..write('id: $id, ')
          ..write('categoryId: $categoryId, ')
          ..write('name: $name, ')
          ..write('description: $description, ')
          ..write('isActive: $isActive')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, categoryId, name, description, isActive);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MapSpecializationRow &&
          other.id == this.id &&
          other.categoryId == this.categoryId &&
          other.name == this.name &&
          other.description == this.description &&
          other.isActive == this.isActive);
}

class MapSpecializationsCompanion
    extends UpdateCompanion<MapSpecializationRow> {
  final Value<String> id;
  final Value<String> categoryId;
  final Value<String> name;
  final Value<String> description;
  final Value<bool> isActive;
  final Value<int> rowid;
  const MapSpecializationsCompanion({
    this.id = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.name = const Value.absent(),
    this.description = const Value.absent(),
    this.isActive = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MapSpecializationsCompanion.insert({
    required String id,
    required String categoryId,
    required String name,
    this.description = const Value.absent(),
    this.isActive = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        categoryId = Value(categoryId),
        name = Value(name);
  static Insertable<MapSpecializationRow> custom({
    Expression<String>? id,
    Expression<String>? categoryId,
    Expression<String>? name,
    Expression<String>? description,
    Expression<bool>? isActive,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (categoryId != null) 'category_id': categoryId,
      if (name != null) 'name': name,
      if (description != null) 'description': description,
      if (isActive != null) 'is_active': isActive,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MapSpecializationsCompanion copyWith(
      {Value<String>? id,
      Value<String>? categoryId,
      Value<String>? name,
      Value<String>? description,
      Value<bool>? isActive,
      Value<int>? rowid}) {
    return MapSpecializationsCompanion(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      name: name ?? this.name,
      description: description ?? this.description,
      isActive: isActive ?? this.isActive,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<String>(categoryId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (isActive.present) {
      map['is_active'] = Variable<bool>(isActive.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MapSpecializationsCompanion(')
          ..write('id: $id, ')
          ..write('categoryId: $categoryId, ')
          ..write('name: $name, ')
          ..write('description: $description, ')
          ..write('isActive: $isActive, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MapPlacesTable extends MapPlaces
    with TableInfo<$MapPlacesTable, MapPlaceRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MapPlacesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _categoryIdMeta =
      const VerificationMeta('categoryId');
  @override
  late final GeneratedColumn<String> categoryId = GeneratedColumn<String>(
      'category_id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 50),
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES map_categories (id)'));
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 160),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _descriptionMeta =
      const VerificationMeta('description');
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
      'description', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _latitudeMeta =
      const VerificationMeta('latitude');
  @override
  late final GeneratedColumn<double> latitude = GeneratedColumn<double>(
      'latitude', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _longitudeMeta =
      const VerificationMeta('longitude');
  @override
  late final GeneratedColumn<double> longitude = GeneratedColumn<double>(
      'longitude', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _addressTextMeta =
      const VerificationMeta('addressText');
  @override
  late final GeneratedColumn<String> addressText = GeneratedColumn<String>(
      'address_text', aliasedName, true,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 0, maxTextLength: 240),
      type: DriftSqlType.string,
      requiredDuringInsert: false);
  static const VerificationMeta _phoneMeta = const VerificationMeta('phone');
  @override
  late final GeneratedColumn<String> phone = GeneratedColumn<String>(
      'phone', aliasedName, true,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 0, maxTextLength: 32),
      type: DriftSqlType.string,
      requiredDuringInsert: false);
  static const VerificationMeta _whatsappMeta =
      const VerificationMeta('whatsapp');
  @override
  late final GeneratedColumn<String> whatsapp = GeneratedColumn<String>(
      'whatsapp', aliasedName, true,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 0, maxTextLength: 32),
      type: DriftSqlType.string,
      requiredDuringInsert: false);
  static const VerificationMeta _emailMeta = const VerificationMeta('email');
  @override
  late final GeneratedColumn<String> email = GeneratedColumn<String>(
      'email', aliasedName, true,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 0, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: false);
  static const VerificationMeta _hoursMeta = const VerificationMeta('hours');
  @override
  late final GeneratedColumn<String> hours = GeneratedColumn<String>(
      'hours', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('{}'));
  static const VerificationMeta _attributesMeta =
      const VerificationMeta('attributes');
  @override
  late final GeneratedColumn<String> attributes = GeneratedColumn<String>(
      'attributes', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('{}'));
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
      'source', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 20),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _externalIdMeta =
      const VerificationMeta('externalId');
  @override
  late final GeneratedColumn<String> externalId = GeneratedColumn<String>(
      'external_id', aliasedName, true,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 0, maxTextLength: 40),
      type: DriftSqlType.string,
      requiredDuringInsert: false);
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 20),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _verifiedMeta =
      const VerificationMeta('verified');
  @override
  late final GeneratedColumn<bool> verified = GeneratedColumn<bool>(
      'verified', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("verified" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _ratingAvgMeta =
      const VerificationMeta('ratingAvg');
  @override
  late final GeneratedColumn<double> ratingAvg = GeneratedColumn<double>(
      'rating_avg', aliasedName, false,
      type: DriftSqlType.double,
      requiredDuringInsert: false,
      defaultValue: const Constant(0.0));
  static const VerificationMeta _ratingCountMeta =
      const VerificationMeta('ratingCount');
  @override
  late final GeneratedColumn<int> ratingCount = GeneratedColumn<int>(
      'rating_count', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _createdByMeta =
      const VerificationMeta('createdBy');
  @override
  late final GeneratedColumn<String> createdBy = GeneratedColumn<String>(
      'created_by', aliasedName, true,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 0, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: false);
  static const VerificationMeta _serverUpdatedAtMeta =
      const VerificationMeta('serverUpdatedAt');
  @override
  late final GeneratedColumn<DateTime> serverUpdatedAt =
      GeneratedColumn<DateTime>('server_updated_at', aliasedName, false,
          type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _deletedAtMeta =
      const VerificationMeta('deletedAt');
  @override
  late final GeneratedColumn<DateTime> deletedAt = GeneratedColumn<DateTime>(
      'deleted_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _geohashMeta =
      const VerificationMeta('geohash');
  @override
  late final GeneratedColumn<String> geohash = GeneratedColumn<String>(
      'geohash', aliasedName, true,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 0, maxTextLength: 12),
      type: DriftSqlType.string,
      requiredDuringInsert: false);
  static const VerificationMeta _distanceMeta =
      const VerificationMeta('distance');
  @override
  late final GeneratedColumn<double> distance = GeneratedColumn<double>(
      'distance', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        categoryId,
        name,
        description,
        latitude,
        longitude,
        addressText,
        phone,
        whatsapp,
        email,
        hours,
        attributes,
        source,
        externalId,
        status,
        verified,
        ratingAvg,
        ratingCount,
        createdBy,
        serverUpdatedAt,
        deletedAt,
        geohash,
        distance
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'map_places';
  @override
  VerificationContext validateIntegrity(Insertable<MapPlaceRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('category_id')) {
      context.handle(
          _categoryIdMeta,
          categoryId.isAcceptableOrUnknown(
              data['category_id']!, _categoryIdMeta));
    } else if (isInserting) {
      context.missing(_categoryIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('description')) {
      context.handle(
          _descriptionMeta,
          description.isAcceptableOrUnknown(
              data['description']!, _descriptionMeta));
    }
    if (data.containsKey('latitude')) {
      context.handle(_latitudeMeta,
          latitude.isAcceptableOrUnknown(data['latitude']!, _latitudeMeta));
    } else if (isInserting) {
      context.missing(_latitudeMeta);
    }
    if (data.containsKey('longitude')) {
      context.handle(_longitudeMeta,
          longitude.isAcceptableOrUnknown(data['longitude']!, _longitudeMeta));
    } else if (isInserting) {
      context.missing(_longitudeMeta);
    }
    if (data.containsKey('address_text')) {
      context.handle(
          _addressTextMeta,
          addressText.isAcceptableOrUnknown(
              data['address_text']!, _addressTextMeta));
    }
    if (data.containsKey('phone')) {
      context.handle(
          _phoneMeta, phone.isAcceptableOrUnknown(data['phone']!, _phoneMeta));
    }
    if (data.containsKey('whatsapp')) {
      context.handle(_whatsappMeta,
          whatsapp.isAcceptableOrUnknown(data['whatsapp']!, _whatsappMeta));
    }
    if (data.containsKey('email')) {
      context.handle(
          _emailMeta, email.isAcceptableOrUnknown(data['email']!, _emailMeta));
    }
    if (data.containsKey('hours')) {
      context.handle(
          _hoursMeta, hours.isAcceptableOrUnknown(data['hours']!, _hoursMeta));
    }
    if (data.containsKey('attributes')) {
      context.handle(
          _attributesMeta,
          attributes.isAcceptableOrUnknown(
              data['attributes']!, _attributesMeta));
    }
    if (data.containsKey('source')) {
      context.handle(_sourceMeta,
          source.isAcceptableOrUnknown(data['source']!, _sourceMeta));
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('external_id')) {
      context.handle(
          _externalIdMeta,
          externalId.isAcceptableOrUnknown(
              data['external_id']!, _externalIdMeta));
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('verified')) {
      context.handle(_verifiedMeta,
          verified.isAcceptableOrUnknown(data['verified']!, _verifiedMeta));
    }
    if (data.containsKey('rating_avg')) {
      context.handle(_ratingAvgMeta,
          ratingAvg.isAcceptableOrUnknown(data['rating_avg']!, _ratingAvgMeta));
    }
    if (data.containsKey('rating_count')) {
      context.handle(
          _ratingCountMeta,
          ratingCount.isAcceptableOrUnknown(
              data['rating_count']!, _ratingCountMeta));
    }
    if (data.containsKey('created_by')) {
      context.handle(_createdByMeta,
          createdBy.isAcceptableOrUnknown(data['created_by']!, _createdByMeta));
    }
    if (data.containsKey('server_updated_at')) {
      context.handle(
          _serverUpdatedAtMeta,
          serverUpdatedAt.isAcceptableOrUnknown(
              data['server_updated_at']!, _serverUpdatedAtMeta));
    } else if (isInserting) {
      context.missing(_serverUpdatedAtMeta);
    }
    if (data.containsKey('deleted_at')) {
      context.handle(_deletedAtMeta,
          deletedAt.isAcceptableOrUnknown(data['deleted_at']!, _deletedAtMeta));
    }
    if (data.containsKey('geohash')) {
      context.handle(_geohashMeta,
          geohash.isAcceptableOrUnknown(data['geohash']!, _geohashMeta));
    }
    if (data.containsKey('distance')) {
      context.handle(_distanceMeta,
          distance.isAcceptableOrUnknown(data['distance']!, _distanceMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MapPlaceRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MapPlaceRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      categoryId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}category_id'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      description: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}description'])!,
      latitude: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}latitude'])!,
      longitude: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}longitude'])!,
      addressText: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}address_text']),
      phone: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}phone']),
      whatsapp: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}whatsapp']),
      email: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}email']),
      hours: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}hours'])!,
      attributes: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}attributes'])!,
      source: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}source'])!,
      externalId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}external_id']),
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      verified: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}verified'])!,
      ratingAvg: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}rating_avg'])!,
      ratingCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}rating_count'])!,
      createdBy: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}created_by']),
      serverUpdatedAt: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}server_updated_at'])!,
      deletedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}deleted_at']),
      geohash: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}geohash']),
      distance: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}distance']),
    );
  }

  @override
  $MapPlacesTable createAlias(String alias) {
    return $MapPlacesTable(attachedDatabase, alias);
  }
}

class MapPlaceRow extends DataClass implements Insertable<MapPlaceRow> {
  final String id;
  final String categoryId;
  final String name;
  final String description;
  final double latitude;
  final double longitude;
  final String? addressText;
  final String? phone;
  final String? whatsapp;
  final String? email;
  final String hours;
  final String attributes;
  final String source;
  final String? externalId;
  final String status;
  final bool verified;
  final double ratingAvg;
  final int ratingCount;
  final String? createdBy;
  final DateTime serverUpdatedAt;
  final DateTime? deletedAt;
  final String? geohash;
  final double? distance;
  const MapPlaceRow(
      {required this.id,
      required this.categoryId,
      required this.name,
      required this.description,
      required this.latitude,
      required this.longitude,
      this.addressText,
      this.phone,
      this.whatsapp,
      this.email,
      required this.hours,
      required this.attributes,
      required this.source,
      this.externalId,
      required this.status,
      required this.verified,
      required this.ratingAvg,
      required this.ratingCount,
      this.createdBy,
      required this.serverUpdatedAt,
      this.deletedAt,
      this.geohash,
      this.distance});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['category_id'] = Variable<String>(categoryId);
    map['name'] = Variable<String>(name);
    map['description'] = Variable<String>(description);
    map['latitude'] = Variable<double>(latitude);
    map['longitude'] = Variable<double>(longitude);
    if (!nullToAbsent || addressText != null) {
      map['address_text'] = Variable<String>(addressText);
    }
    if (!nullToAbsent || phone != null) {
      map['phone'] = Variable<String>(phone);
    }
    if (!nullToAbsent || whatsapp != null) {
      map['whatsapp'] = Variable<String>(whatsapp);
    }
    if (!nullToAbsent || email != null) {
      map['email'] = Variable<String>(email);
    }
    map['hours'] = Variable<String>(hours);
    map['attributes'] = Variable<String>(attributes);
    map['source'] = Variable<String>(source);
    if (!nullToAbsent || externalId != null) {
      map['external_id'] = Variable<String>(externalId);
    }
    map['status'] = Variable<String>(status);
    map['verified'] = Variable<bool>(verified);
    map['rating_avg'] = Variable<double>(ratingAvg);
    map['rating_count'] = Variable<int>(ratingCount);
    if (!nullToAbsent || createdBy != null) {
      map['created_by'] = Variable<String>(createdBy);
    }
    map['server_updated_at'] = Variable<DateTime>(serverUpdatedAt);
    if (!nullToAbsent || deletedAt != null) {
      map['deleted_at'] = Variable<DateTime>(deletedAt);
    }
    if (!nullToAbsent || geohash != null) {
      map['geohash'] = Variable<String>(geohash);
    }
    if (!nullToAbsent || distance != null) {
      map['distance'] = Variable<double>(distance);
    }
    return map;
  }

  MapPlacesCompanion toCompanion(bool nullToAbsent) {
    return MapPlacesCompanion(
      id: Value(id),
      categoryId: Value(categoryId),
      name: Value(name),
      description: Value(description),
      latitude: Value(latitude),
      longitude: Value(longitude),
      addressText: addressText == null && nullToAbsent
          ? const Value.absent()
          : Value(addressText),
      phone:
          phone == null && nullToAbsent ? const Value.absent() : Value(phone),
      whatsapp: whatsapp == null && nullToAbsent
          ? const Value.absent()
          : Value(whatsapp),
      email:
          email == null && nullToAbsent ? const Value.absent() : Value(email),
      hours: Value(hours),
      attributes: Value(attributes),
      source: Value(source),
      externalId: externalId == null && nullToAbsent
          ? const Value.absent()
          : Value(externalId),
      status: Value(status),
      verified: Value(verified),
      ratingAvg: Value(ratingAvg),
      ratingCount: Value(ratingCount),
      createdBy: createdBy == null && nullToAbsent
          ? const Value.absent()
          : Value(createdBy),
      serverUpdatedAt: Value(serverUpdatedAt),
      deletedAt: deletedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(deletedAt),
      geohash: geohash == null && nullToAbsent
          ? const Value.absent()
          : Value(geohash),
      distance: distance == null && nullToAbsent
          ? const Value.absent()
          : Value(distance),
    );
  }

  factory MapPlaceRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MapPlaceRow(
      id: serializer.fromJson<String>(json['id']),
      categoryId: serializer.fromJson<String>(json['categoryId']),
      name: serializer.fromJson<String>(json['name']),
      description: serializer.fromJson<String>(json['description']),
      latitude: serializer.fromJson<double>(json['latitude']),
      longitude: serializer.fromJson<double>(json['longitude']),
      addressText: serializer.fromJson<String?>(json['addressText']),
      phone: serializer.fromJson<String?>(json['phone']),
      whatsapp: serializer.fromJson<String?>(json['whatsapp']),
      email: serializer.fromJson<String?>(json['email']),
      hours: serializer.fromJson<String>(json['hours']),
      attributes: serializer.fromJson<String>(json['attributes']),
      source: serializer.fromJson<String>(json['source']),
      externalId: serializer.fromJson<String?>(json['externalId']),
      status: serializer.fromJson<String>(json['status']),
      verified: serializer.fromJson<bool>(json['verified']),
      ratingAvg: serializer.fromJson<double>(json['ratingAvg']),
      ratingCount: serializer.fromJson<int>(json['ratingCount']),
      createdBy: serializer.fromJson<String?>(json['createdBy']),
      serverUpdatedAt: serializer.fromJson<DateTime>(json['serverUpdatedAt']),
      deletedAt: serializer.fromJson<DateTime?>(json['deletedAt']),
      geohash: serializer.fromJson<String?>(json['geohash']),
      distance: serializer.fromJson<double?>(json['distance']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'categoryId': serializer.toJson<String>(categoryId),
      'name': serializer.toJson<String>(name),
      'description': serializer.toJson<String>(description),
      'latitude': serializer.toJson<double>(latitude),
      'longitude': serializer.toJson<double>(longitude),
      'addressText': serializer.toJson<String?>(addressText),
      'phone': serializer.toJson<String?>(phone),
      'whatsapp': serializer.toJson<String?>(whatsapp),
      'email': serializer.toJson<String?>(email),
      'hours': serializer.toJson<String>(hours),
      'attributes': serializer.toJson<String>(attributes),
      'source': serializer.toJson<String>(source),
      'externalId': serializer.toJson<String?>(externalId),
      'status': serializer.toJson<String>(status),
      'verified': serializer.toJson<bool>(verified),
      'ratingAvg': serializer.toJson<double>(ratingAvg),
      'ratingCount': serializer.toJson<int>(ratingCount),
      'createdBy': serializer.toJson<String?>(createdBy),
      'serverUpdatedAt': serializer.toJson<DateTime>(serverUpdatedAt),
      'deletedAt': serializer.toJson<DateTime?>(deletedAt),
      'geohash': serializer.toJson<String?>(geohash),
      'distance': serializer.toJson<double?>(distance),
    };
  }

  MapPlaceRow copyWith(
          {String? id,
          String? categoryId,
          String? name,
          String? description,
          double? latitude,
          double? longitude,
          Value<String?> addressText = const Value.absent(),
          Value<String?> phone = const Value.absent(),
          Value<String?> whatsapp = const Value.absent(),
          Value<String?> email = const Value.absent(),
          String? hours,
          String? attributes,
          String? source,
          Value<String?> externalId = const Value.absent(),
          String? status,
          bool? verified,
          double? ratingAvg,
          int? ratingCount,
          Value<String?> createdBy = const Value.absent(),
          DateTime? serverUpdatedAt,
          Value<DateTime?> deletedAt = const Value.absent(),
          Value<String?> geohash = const Value.absent(),
          Value<double?> distance = const Value.absent()}) =>
      MapPlaceRow(
        id: id ?? this.id,
        categoryId: categoryId ?? this.categoryId,
        name: name ?? this.name,
        description: description ?? this.description,
        latitude: latitude ?? this.latitude,
        longitude: longitude ?? this.longitude,
        addressText: addressText.present ? addressText.value : this.addressText,
        phone: phone.present ? phone.value : this.phone,
        whatsapp: whatsapp.present ? whatsapp.value : this.whatsapp,
        email: email.present ? email.value : this.email,
        hours: hours ?? this.hours,
        attributes: attributes ?? this.attributes,
        source: source ?? this.source,
        externalId: externalId.present ? externalId.value : this.externalId,
        status: status ?? this.status,
        verified: verified ?? this.verified,
        ratingAvg: ratingAvg ?? this.ratingAvg,
        ratingCount: ratingCount ?? this.ratingCount,
        createdBy: createdBy.present ? createdBy.value : this.createdBy,
        serverUpdatedAt: serverUpdatedAt ?? this.serverUpdatedAt,
        deletedAt: deletedAt.present ? deletedAt.value : this.deletedAt,
        geohash: geohash.present ? geohash.value : this.geohash,
        distance: distance.present ? distance.value : this.distance,
      );
  MapPlaceRow copyWithCompanion(MapPlacesCompanion data) {
    return MapPlaceRow(
      id: data.id.present ? data.id.value : this.id,
      categoryId:
          data.categoryId.present ? data.categoryId.value : this.categoryId,
      name: data.name.present ? data.name.value : this.name,
      description:
          data.description.present ? data.description.value : this.description,
      latitude: data.latitude.present ? data.latitude.value : this.latitude,
      longitude: data.longitude.present ? data.longitude.value : this.longitude,
      addressText:
          data.addressText.present ? data.addressText.value : this.addressText,
      phone: data.phone.present ? data.phone.value : this.phone,
      whatsapp: data.whatsapp.present ? data.whatsapp.value : this.whatsapp,
      email: data.email.present ? data.email.value : this.email,
      hours: data.hours.present ? data.hours.value : this.hours,
      attributes:
          data.attributes.present ? data.attributes.value : this.attributes,
      source: data.source.present ? data.source.value : this.source,
      externalId:
          data.externalId.present ? data.externalId.value : this.externalId,
      status: data.status.present ? data.status.value : this.status,
      verified: data.verified.present ? data.verified.value : this.verified,
      ratingAvg: data.ratingAvg.present ? data.ratingAvg.value : this.ratingAvg,
      ratingCount:
          data.ratingCount.present ? data.ratingCount.value : this.ratingCount,
      createdBy: data.createdBy.present ? data.createdBy.value : this.createdBy,
      serverUpdatedAt: data.serverUpdatedAt.present
          ? data.serverUpdatedAt.value
          : this.serverUpdatedAt,
      deletedAt: data.deletedAt.present ? data.deletedAt.value : this.deletedAt,
      geohash: data.geohash.present ? data.geohash.value : this.geohash,
      distance: data.distance.present ? data.distance.value : this.distance,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MapPlaceRow(')
          ..write('id: $id, ')
          ..write('categoryId: $categoryId, ')
          ..write('name: $name, ')
          ..write('description: $description, ')
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude, ')
          ..write('addressText: $addressText, ')
          ..write('phone: $phone, ')
          ..write('whatsapp: $whatsapp, ')
          ..write('email: $email, ')
          ..write('hours: $hours, ')
          ..write('attributes: $attributes, ')
          ..write('source: $source, ')
          ..write('externalId: $externalId, ')
          ..write('status: $status, ')
          ..write('verified: $verified, ')
          ..write('ratingAvg: $ratingAvg, ')
          ..write('ratingCount: $ratingCount, ')
          ..write('createdBy: $createdBy, ')
          ..write('serverUpdatedAt: $serverUpdatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('geohash: $geohash, ')
          ..write('distance: $distance')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
        id,
        categoryId,
        name,
        description,
        latitude,
        longitude,
        addressText,
        phone,
        whatsapp,
        email,
        hours,
        attributes,
        source,
        externalId,
        status,
        verified,
        ratingAvg,
        ratingCount,
        createdBy,
        serverUpdatedAt,
        deletedAt,
        geohash,
        distance
      ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MapPlaceRow &&
          other.id == this.id &&
          other.categoryId == this.categoryId &&
          other.name == this.name &&
          other.description == this.description &&
          other.latitude == this.latitude &&
          other.longitude == this.longitude &&
          other.addressText == this.addressText &&
          other.phone == this.phone &&
          other.whatsapp == this.whatsapp &&
          other.email == this.email &&
          other.hours == this.hours &&
          other.attributes == this.attributes &&
          other.source == this.source &&
          other.externalId == this.externalId &&
          other.status == this.status &&
          other.verified == this.verified &&
          other.ratingAvg == this.ratingAvg &&
          other.ratingCount == this.ratingCount &&
          other.createdBy == this.createdBy &&
          other.serverUpdatedAt == this.serverUpdatedAt &&
          other.deletedAt == this.deletedAt &&
          other.geohash == this.geohash &&
          other.distance == this.distance);
}

class MapPlacesCompanion extends UpdateCompanion<MapPlaceRow> {
  final Value<String> id;
  final Value<String> categoryId;
  final Value<String> name;
  final Value<String> description;
  final Value<double> latitude;
  final Value<double> longitude;
  final Value<String?> addressText;
  final Value<String?> phone;
  final Value<String?> whatsapp;
  final Value<String?> email;
  final Value<String> hours;
  final Value<String> attributes;
  final Value<String> source;
  final Value<String?> externalId;
  final Value<String> status;
  final Value<bool> verified;
  final Value<double> ratingAvg;
  final Value<int> ratingCount;
  final Value<String?> createdBy;
  final Value<DateTime> serverUpdatedAt;
  final Value<DateTime?> deletedAt;
  final Value<String?> geohash;
  final Value<double?> distance;
  final Value<int> rowid;
  const MapPlacesCompanion({
    this.id = const Value.absent(),
    this.categoryId = const Value.absent(),
    this.name = const Value.absent(),
    this.description = const Value.absent(),
    this.latitude = const Value.absent(),
    this.longitude = const Value.absent(),
    this.addressText = const Value.absent(),
    this.phone = const Value.absent(),
    this.whatsapp = const Value.absent(),
    this.email = const Value.absent(),
    this.hours = const Value.absent(),
    this.attributes = const Value.absent(),
    this.source = const Value.absent(),
    this.externalId = const Value.absent(),
    this.status = const Value.absent(),
    this.verified = const Value.absent(),
    this.ratingAvg = const Value.absent(),
    this.ratingCount = const Value.absent(),
    this.createdBy = const Value.absent(),
    this.serverUpdatedAt = const Value.absent(),
    this.deletedAt = const Value.absent(),
    this.geohash = const Value.absent(),
    this.distance = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MapPlacesCompanion.insert({
    required String id,
    required String categoryId,
    required String name,
    this.description = const Value.absent(),
    required double latitude,
    required double longitude,
    this.addressText = const Value.absent(),
    this.phone = const Value.absent(),
    this.whatsapp = const Value.absent(),
    this.email = const Value.absent(),
    this.hours = const Value.absent(),
    this.attributes = const Value.absent(),
    required String source,
    this.externalId = const Value.absent(),
    required String status,
    this.verified = const Value.absent(),
    this.ratingAvg = const Value.absent(),
    this.ratingCount = const Value.absent(),
    this.createdBy = const Value.absent(),
    required DateTime serverUpdatedAt,
    this.deletedAt = const Value.absent(),
    this.geohash = const Value.absent(),
    this.distance = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        categoryId = Value(categoryId),
        name = Value(name),
        latitude = Value(latitude),
        longitude = Value(longitude),
        source = Value(source),
        status = Value(status),
        serverUpdatedAt = Value(serverUpdatedAt);
  static Insertable<MapPlaceRow> custom({
    Expression<String>? id,
    Expression<String>? categoryId,
    Expression<String>? name,
    Expression<String>? description,
    Expression<double>? latitude,
    Expression<double>? longitude,
    Expression<String>? addressText,
    Expression<String>? phone,
    Expression<String>? whatsapp,
    Expression<String>? email,
    Expression<String>? hours,
    Expression<String>? attributes,
    Expression<String>? source,
    Expression<String>? externalId,
    Expression<String>? status,
    Expression<bool>? verified,
    Expression<double>? ratingAvg,
    Expression<int>? ratingCount,
    Expression<String>? createdBy,
    Expression<DateTime>? serverUpdatedAt,
    Expression<DateTime>? deletedAt,
    Expression<String>? geohash,
    Expression<double>? distance,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (categoryId != null) 'category_id': categoryId,
      if (name != null) 'name': name,
      if (description != null) 'description': description,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      if (addressText != null) 'address_text': addressText,
      if (phone != null) 'phone': phone,
      if (whatsapp != null) 'whatsapp': whatsapp,
      if (email != null) 'email': email,
      if (hours != null) 'hours': hours,
      if (attributes != null) 'attributes': attributes,
      if (source != null) 'source': source,
      if (externalId != null) 'external_id': externalId,
      if (status != null) 'status': status,
      if (verified != null) 'verified': verified,
      if (ratingAvg != null) 'rating_avg': ratingAvg,
      if (ratingCount != null) 'rating_count': ratingCount,
      if (createdBy != null) 'created_by': createdBy,
      if (serverUpdatedAt != null) 'server_updated_at': serverUpdatedAt,
      if (deletedAt != null) 'deleted_at': deletedAt,
      if (geohash != null) 'geohash': geohash,
      if (distance != null) 'distance': distance,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MapPlacesCompanion copyWith(
      {Value<String>? id,
      Value<String>? categoryId,
      Value<String>? name,
      Value<String>? description,
      Value<double>? latitude,
      Value<double>? longitude,
      Value<String?>? addressText,
      Value<String?>? phone,
      Value<String?>? whatsapp,
      Value<String?>? email,
      Value<String>? hours,
      Value<String>? attributes,
      Value<String>? source,
      Value<String?>? externalId,
      Value<String>? status,
      Value<bool>? verified,
      Value<double>? ratingAvg,
      Value<int>? ratingCount,
      Value<String?>? createdBy,
      Value<DateTime>? serverUpdatedAt,
      Value<DateTime?>? deletedAt,
      Value<String?>? geohash,
      Value<double?>? distance,
      Value<int>? rowid}) {
    return MapPlacesCompanion(
      id: id ?? this.id,
      categoryId: categoryId ?? this.categoryId,
      name: name ?? this.name,
      description: description ?? this.description,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      addressText: addressText ?? this.addressText,
      phone: phone ?? this.phone,
      whatsapp: whatsapp ?? this.whatsapp,
      email: email ?? this.email,
      hours: hours ?? this.hours,
      attributes: attributes ?? this.attributes,
      source: source ?? this.source,
      externalId: externalId ?? this.externalId,
      status: status ?? this.status,
      verified: verified ?? this.verified,
      ratingAvg: ratingAvg ?? this.ratingAvg,
      ratingCount: ratingCount ?? this.ratingCount,
      createdBy: createdBy ?? this.createdBy,
      serverUpdatedAt: serverUpdatedAt ?? this.serverUpdatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      geohash: geohash ?? this.geohash,
      distance: distance ?? this.distance,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (categoryId.present) {
      map['category_id'] = Variable<String>(categoryId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (latitude.present) {
      map['latitude'] = Variable<double>(latitude.value);
    }
    if (longitude.present) {
      map['longitude'] = Variable<double>(longitude.value);
    }
    if (addressText.present) {
      map['address_text'] = Variable<String>(addressText.value);
    }
    if (phone.present) {
      map['phone'] = Variable<String>(phone.value);
    }
    if (whatsapp.present) {
      map['whatsapp'] = Variable<String>(whatsapp.value);
    }
    if (email.present) {
      map['email'] = Variable<String>(email.value);
    }
    if (hours.present) {
      map['hours'] = Variable<String>(hours.value);
    }
    if (attributes.present) {
      map['attributes'] = Variable<String>(attributes.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (externalId.present) {
      map['external_id'] = Variable<String>(externalId.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (verified.present) {
      map['verified'] = Variable<bool>(verified.value);
    }
    if (ratingAvg.present) {
      map['rating_avg'] = Variable<double>(ratingAvg.value);
    }
    if (ratingCount.present) {
      map['rating_count'] = Variable<int>(ratingCount.value);
    }
    if (createdBy.present) {
      map['created_by'] = Variable<String>(createdBy.value);
    }
    if (serverUpdatedAt.present) {
      map['server_updated_at'] = Variable<DateTime>(serverUpdatedAt.value);
    }
    if (deletedAt.present) {
      map['deleted_at'] = Variable<DateTime>(deletedAt.value);
    }
    if (geohash.present) {
      map['geohash'] = Variable<String>(geohash.value);
    }
    if (distance.present) {
      map['distance'] = Variable<double>(distance.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MapPlacesCompanion(')
          ..write('id: $id, ')
          ..write('categoryId: $categoryId, ')
          ..write('name: $name, ')
          ..write('description: $description, ')
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude, ')
          ..write('addressText: $addressText, ')
          ..write('phone: $phone, ')
          ..write('whatsapp: $whatsapp, ')
          ..write('email: $email, ')
          ..write('hours: $hours, ')
          ..write('attributes: $attributes, ')
          ..write('source: $source, ')
          ..write('externalId: $externalId, ')
          ..write('status: $status, ')
          ..write('verified: $verified, ')
          ..write('ratingAvg: $ratingAvg, ')
          ..write('ratingCount: $ratingCount, ')
          ..write('createdBy: $createdBy, ')
          ..write('serverUpdatedAt: $serverUpdatedAt, ')
          ..write('deletedAt: $deletedAt, ')
          ..write('geohash: $geohash, ')
          ..write('distance: $distance, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MapPlaceSpecializationsTable extends MapPlaceSpecializations
    with TableInfo<$MapPlaceSpecializationsTable, MapPlaceSpecializationRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MapPlaceSpecializationsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _placeIdMeta =
      const VerificationMeta('placeId');
  @override
  late final GeneratedColumn<String> placeId = GeneratedColumn<String>(
      'place_id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES map_places (id)'));
  static const VerificationMeta _specializationIdMeta =
      const VerificationMeta('specializationId');
  @override
  late final GeneratedColumn<String> specializationId = GeneratedColumn<String>(
      'specialization_id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 50),
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'REFERENCES map_specializations (id)'));
  static const VerificationMeta _specializationCategoryIdMeta =
      const VerificationMeta('specializationCategoryId');
  @override
  late final GeneratedColumn<String> specializationCategoryId =
      GeneratedColumn<String>(
          'specialization_category_id', aliasedName, false,
          additionalChecks: GeneratedColumn.checkTextLength(
              minTextLength: 1, maxTextLength: 50),
          type: DriftSqlType.string,
          requiredDuringInsert: true,
          defaultConstraints: GeneratedColumn.constraintIsAlways(
              'REFERENCES map_specializations (category_id)'));
  @override
  List<GeneratedColumn> get $columns =>
      [placeId, specializationId, specializationCategoryId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'map_place_specializations';
  @override
  VerificationContext validateIntegrity(
      Insertable<MapPlaceSpecializationRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('place_id')) {
      context.handle(_placeIdMeta,
          placeId.isAcceptableOrUnknown(data['place_id']!, _placeIdMeta));
    } else if (isInserting) {
      context.missing(_placeIdMeta);
    }
    if (data.containsKey('specialization_id')) {
      context.handle(
          _specializationIdMeta,
          specializationId.isAcceptableOrUnknown(
              data['specialization_id']!, _specializationIdMeta));
    } else if (isInserting) {
      context.missing(_specializationIdMeta);
    }
    if (data.containsKey('specialization_category_id')) {
      context.handle(
          _specializationCategoryIdMeta,
          specializationCategoryId.isAcceptableOrUnknown(
              data['specialization_category_id']!,
              _specializationCategoryIdMeta));
    } else if (isInserting) {
      context.missing(_specializationCategoryIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey =>
      {placeId, specializationId, specializationCategoryId};
  @override
  MapPlaceSpecializationRow map(Map<String, dynamic> data,
      {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MapPlaceSpecializationRow(
      placeId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}place_id'])!,
      specializationId: attachedDatabase.typeMapping.read(
          DriftSqlType.string, data['${effectivePrefix}specialization_id'])!,
      specializationCategoryId: attachedDatabase.typeMapping.read(
          DriftSqlType.string,
          data['${effectivePrefix}specialization_category_id'])!,
    );
  }

  @override
  $MapPlaceSpecializationsTable createAlias(String alias) {
    return $MapPlaceSpecializationsTable(attachedDatabase, alias);
  }
}

class MapPlaceSpecializationRow extends DataClass
    implements Insertable<MapPlaceSpecializationRow> {
  final String placeId;
  final String specializationId;
  final String specializationCategoryId;
  const MapPlaceSpecializationRow(
      {required this.placeId,
      required this.specializationId,
      required this.specializationCategoryId});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['place_id'] = Variable<String>(placeId);
    map['specialization_id'] = Variable<String>(specializationId);
    map['specialization_category_id'] =
        Variable<String>(specializationCategoryId);
    return map;
  }

  MapPlaceSpecializationsCompanion toCompanion(bool nullToAbsent) {
    return MapPlaceSpecializationsCompanion(
      placeId: Value(placeId),
      specializationId: Value(specializationId),
      specializationCategoryId: Value(specializationCategoryId),
    );
  }

  factory MapPlaceSpecializationRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MapPlaceSpecializationRow(
      placeId: serializer.fromJson<String>(json['placeId']),
      specializationId: serializer.fromJson<String>(json['specializationId']),
      specializationCategoryId:
          serializer.fromJson<String>(json['specializationCategoryId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'placeId': serializer.toJson<String>(placeId),
      'specializationId': serializer.toJson<String>(specializationId),
      'specializationCategoryId':
          serializer.toJson<String>(specializationCategoryId),
    };
  }

  MapPlaceSpecializationRow copyWith(
          {String? placeId,
          String? specializationId,
          String? specializationCategoryId}) =>
      MapPlaceSpecializationRow(
        placeId: placeId ?? this.placeId,
        specializationId: specializationId ?? this.specializationId,
        specializationCategoryId:
            specializationCategoryId ?? this.specializationCategoryId,
      );
  MapPlaceSpecializationRow copyWithCompanion(
      MapPlaceSpecializationsCompanion data) {
    return MapPlaceSpecializationRow(
      placeId: data.placeId.present ? data.placeId.value : this.placeId,
      specializationId: data.specializationId.present
          ? data.specializationId.value
          : this.specializationId,
      specializationCategoryId: data.specializationCategoryId.present
          ? data.specializationCategoryId.value
          : this.specializationCategoryId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MapPlaceSpecializationRow(')
          ..write('placeId: $placeId, ')
          ..write('specializationId: $specializationId, ')
          ..write('specializationCategoryId: $specializationCategoryId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(placeId, specializationId, specializationCategoryId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MapPlaceSpecializationRow &&
          other.placeId == this.placeId &&
          other.specializationId == this.specializationId &&
          other.specializationCategoryId == this.specializationCategoryId);
}

class MapPlaceSpecializationsCompanion
    extends UpdateCompanion<MapPlaceSpecializationRow> {
  final Value<String> placeId;
  final Value<String> specializationId;
  final Value<String> specializationCategoryId;
  final Value<int> rowid;
  const MapPlaceSpecializationsCompanion({
    this.placeId = const Value.absent(),
    this.specializationId = const Value.absent(),
    this.specializationCategoryId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MapPlaceSpecializationsCompanion.insert({
    required String placeId,
    required String specializationId,
    required String specializationCategoryId,
    this.rowid = const Value.absent(),
  })  : placeId = Value(placeId),
        specializationId = Value(specializationId),
        specializationCategoryId = Value(specializationCategoryId);
  static Insertable<MapPlaceSpecializationRow> custom({
    Expression<String>? placeId,
    Expression<String>? specializationId,
    Expression<String>? specializationCategoryId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (placeId != null) 'place_id': placeId,
      if (specializationId != null) 'specialization_id': specializationId,
      if (specializationCategoryId != null)
        'specialization_category_id': specializationCategoryId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MapPlaceSpecializationsCompanion copyWith(
      {Value<String>? placeId,
      Value<String>? specializationId,
      Value<String>? specializationCategoryId,
      Value<int>? rowid}) {
    return MapPlaceSpecializationsCompanion(
      placeId: placeId ?? this.placeId,
      specializationId: specializationId ?? this.specializationId,
      specializationCategoryId:
          specializationCategoryId ?? this.specializationCategoryId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (placeId.present) {
      map['place_id'] = Variable<String>(placeId.value);
    }
    if (specializationId.present) {
      map['specialization_id'] = Variable<String>(specializationId.value);
    }
    if (specializationCategoryId.present) {
      map['specialization_category_id'] =
          Variable<String>(specializationCategoryId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MapPlaceSpecializationsCompanion(')
          ..write('placeId: $placeId, ')
          ..write('specializationId: $specializationId, ')
          ..write('specializationCategoryId: $specializationCategoryId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MapReviewsTable extends MapReviews
    with TableInfo<$MapReviewsTable, MapReviewRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MapReviewsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _placeIdMeta =
      const VerificationMeta('placeId');
  @override
  late final GeneratedColumn<String> placeId = GeneratedColumn<String>(
      'place_id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES map_places (id)'));
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
      'user_id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _ratingMeta = const VerificationMeta('rating');
  @override
  late final GeneratedColumn<int> rating = GeneratedColumn<int>(
      'rating', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _reviewTextMeta =
      const VerificationMeta('reviewText');
  @override
  late final GeneratedColumn<String> reviewText = GeneratedColumn<String>(
      'review_text', aliasedName, false,
      additionalChecks: GeneratedColumn.checkTextLength(
          minTextLength: 0, maxTextLength: 1500),
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _visitedVerifiedMeta =
      const VerificationMeta('visitedVerified');
  @override
  late final GeneratedColumn<bool> visitedVerified = GeneratedColumn<bool>(
      'visited_verified', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: false,
      defaultConstraints: GeneratedColumn.constraintIsAlways(
          'CHECK ("visited_verified" IN (0, 1))'),
      defaultValue: const Constant(false));
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 20),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _clientIdMeta =
      const VerificationMeta('clientId');
  @override
  late final GeneratedColumn<String> clientId = GeneratedColumn<String>(
      'client_id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 64),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _editedAtMeta =
      const VerificationMeta('editedAt');
  @override
  late final GeneratedColumn<DateTime> editedAt = GeneratedColumn<DateTime>(
      'edited_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _serverUpdatedAtMeta =
      const VerificationMeta('serverUpdatedAt');
  @override
  late final GeneratedColumn<DateTime> serverUpdatedAt =
      GeneratedColumn<DateTime>('server_updated_at', aliasedName, false,
          type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        placeId,
        userId,
        rating,
        reviewText,
        visitedVerified,
        status,
        clientId,
        createdAt,
        editedAt,
        serverUpdatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'map_reviews';
  @override
  VerificationContext validateIntegrity(Insertable<MapReviewRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('place_id')) {
      context.handle(_placeIdMeta,
          placeId.isAcceptableOrUnknown(data['place_id']!, _placeIdMeta));
    } else if (isInserting) {
      context.missing(_placeIdMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(_userIdMeta,
          userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta));
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('rating')) {
      context.handle(_ratingMeta,
          rating.isAcceptableOrUnknown(data['rating']!, _ratingMeta));
    } else if (isInserting) {
      context.missing(_ratingMeta);
    }
    if (data.containsKey('review_text')) {
      context.handle(
          _reviewTextMeta,
          reviewText.isAcceptableOrUnknown(
              data['review_text']!, _reviewTextMeta));
    }
    if (data.containsKey('visited_verified')) {
      context.handle(
          _visitedVerifiedMeta,
          visitedVerified.isAcceptableOrUnknown(
              data['visited_verified']!, _visitedVerifiedMeta));
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('client_id')) {
      context.handle(_clientIdMeta,
          clientId.isAcceptableOrUnknown(data['client_id']!, _clientIdMeta));
    } else if (isInserting) {
      context.missing(_clientIdMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('edited_at')) {
      context.handle(_editedAtMeta,
          editedAt.isAcceptableOrUnknown(data['edited_at']!, _editedAtMeta));
    }
    if (data.containsKey('server_updated_at')) {
      context.handle(
          _serverUpdatedAtMeta,
          serverUpdatedAt.isAcceptableOrUnknown(
              data['server_updated_at']!, _serverUpdatedAtMeta));
    } else if (isInserting) {
      context.missing(_serverUpdatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MapReviewRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MapReviewRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      placeId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}place_id'])!,
      userId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}user_id'])!,
      rating: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}rating'])!,
      reviewText: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}review_text'])!,
      visitedVerified: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}visited_verified'])!,
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      clientId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}client_id'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      editedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}edited_at']),
      serverUpdatedAt: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}server_updated_at'])!,
    );
  }

  @override
  $MapReviewsTable createAlias(String alias) {
    return $MapReviewsTable(attachedDatabase, alias);
  }
}

class MapReviewRow extends DataClass implements Insertable<MapReviewRow> {
  final String id;
  final String placeId;
  final String userId;
  final int rating;
  final String reviewText;
  final bool visitedVerified;
  final String status;
  final String clientId;
  final DateTime createdAt;
  final DateTime? editedAt;
  final DateTime serverUpdatedAt;
  const MapReviewRow(
      {required this.id,
      required this.placeId,
      required this.userId,
      required this.rating,
      required this.reviewText,
      required this.visitedVerified,
      required this.status,
      required this.clientId,
      required this.createdAt,
      this.editedAt,
      required this.serverUpdatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['place_id'] = Variable<String>(placeId);
    map['user_id'] = Variable<String>(userId);
    map['rating'] = Variable<int>(rating);
    map['review_text'] = Variable<String>(reviewText);
    map['visited_verified'] = Variable<bool>(visitedVerified);
    map['status'] = Variable<String>(status);
    map['client_id'] = Variable<String>(clientId);
    map['created_at'] = Variable<DateTime>(createdAt);
    if (!nullToAbsent || editedAt != null) {
      map['edited_at'] = Variable<DateTime>(editedAt);
    }
    map['server_updated_at'] = Variable<DateTime>(serverUpdatedAt);
    return map;
  }

  MapReviewsCompanion toCompanion(bool nullToAbsent) {
    return MapReviewsCompanion(
      id: Value(id),
      placeId: Value(placeId),
      userId: Value(userId),
      rating: Value(rating),
      reviewText: Value(reviewText),
      visitedVerified: Value(visitedVerified),
      status: Value(status),
      clientId: Value(clientId),
      createdAt: Value(createdAt),
      editedAt: editedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(editedAt),
      serverUpdatedAt: Value(serverUpdatedAt),
    );
  }

  factory MapReviewRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MapReviewRow(
      id: serializer.fromJson<String>(json['id']),
      placeId: serializer.fromJson<String>(json['placeId']),
      userId: serializer.fromJson<String>(json['userId']),
      rating: serializer.fromJson<int>(json['rating']),
      reviewText: serializer.fromJson<String>(json['reviewText']),
      visitedVerified: serializer.fromJson<bool>(json['visitedVerified']),
      status: serializer.fromJson<String>(json['status']),
      clientId: serializer.fromJson<String>(json['clientId']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      editedAt: serializer.fromJson<DateTime?>(json['editedAt']),
      serverUpdatedAt: serializer.fromJson<DateTime>(json['serverUpdatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'placeId': serializer.toJson<String>(placeId),
      'userId': serializer.toJson<String>(userId),
      'rating': serializer.toJson<int>(rating),
      'reviewText': serializer.toJson<String>(reviewText),
      'visitedVerified': serializer.toJson<bool>(visitedVerified),
      'status': serializer.toJson<String>(status),
      'clientId': serializer.toJson<String>(clientId),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'editedAt': serializer.toJson<DateTime?>(editedAt),
      'serverUpdatedAt': serializer.toJson<DateTime>(serverUpdatedAt),
    };
  }

  MapReviewRow copyWith(
          {String? id,
          String? placeId,
          String? userId,
          int? rating,
          String? reviewText,
          bool? visitedVerified,
          String? status,
          String? clientId,
          DateTime? createdAt,
          Value<DateTime?> editedAt = const Value.absent(),
          DateTime? serverUpdatedAt}) =>
      MapReviewRow(
        id: id ?? this.id,
        placeId: placeId ?? this.placeId,
        userId: userId ?? this.userId,
        rating: rating ?? this.rating,
        reviewText: reviewText ?? this.reviewText,
        visitedVerified: visitedVerified ?? this.visitedVerified,
        status: status ?? this.status,
        clientId: clientId ?? this.clientId,
        createdAt: createdAt ?? this.createdAt,
        editedAt: editedAt.present ? editedAt.value : this.editedAt,
        serverUpdatedAt: serverUpdatedAt ?? this.serverUpdatedAt,
      );
  MapReviewRow copyWithCompanion(MapReviewsCompanion data) {
    return MapReviewRow(
      id: data.id.present ? data.id.value : this.id,
      placeId: data.placeId.present ? data.placeId.value : this.placeId,
      userId: data.userId.present ? data.userId.value : this.userId,
      rating: data.rating.present ? data.rating.value : this.rating,
      reviewText:
          data.reviewText.present ? data.reviewText.value : this.reviewText,
      visitedVerified: data.visitedVerified.present
          ? data.visitedVerified.value
          : this.visitedVerified,
      status: data.status.present ? data.status.value : this.status,
      clientId: data.clientId.present ? data.clientId.value : this.clientId,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      editedAt: data.editedAt.present ? data.editedAt.value : this.editedAt,
      serverUpdatedAt: data.serverUpdatedAt.present
          ? data.serverUpdatedAt.value
          : this.serverUpdatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MapReviewRow(')
          ..write('id: $id, ')
          ..write('placeId: $placeId, ')
          ..write('userId: $userId, ')
          ..write('rating: $rating, ')
          ..write('reviewText: $reviewText, ')
          ..write('visitedVerified: $visitedVerified, ')
          ..write('status: $status, ')
          ..write('clientId: $clientId, ')
          ..write('createdAt: $createdAt, ')
          ..write('editedAt: $editedAt, ')
          ..write('serverUpdatedAt: $serverUpdatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, placeId, userId, rating, reviewText,
      visitedVerified, status, clientId, createdAt, editedAt, serverUpdatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MapReviewRow &&
          other.id == this.id &&
          other.placeId == this.placeId &&
          other.userId == this.userId &&
          other.rating == this.rating &&
          other.reviewText == this.reviewText &&
          other.visitedVerified == this.visitedVerified &&
          other.status == this.status &&
          other.clientId == this.clientId &&
          other.createdAt == this.createdAt &&
          other.editedAt == this.editedAt &&
          other.serverUpdatedAt == this.serverUpdatedAt);
}

class MapReviewsCompanion extends UpdateCompanion<MapReviewRow> {
  final Value<String> id;
  final Value<String> placeId;
  final Value<String> userId;
  final Value<int> rating;
  final Value<String> reviewText;
  final Value<bool> visitedVerified;
  final Value<String> status;
  final Value<String> clientId;
  final Value<DateTime> createdAt;
  final Value<DateTime?> editedAt;
  final Value<DateTime> serverUpdatedAt;
  final Value<int> rowid;
  const MapReviewsCompanion({
    this.id = const Value.absent(),
    this.placeId = const Value.absent(),
    this.userId = const Value.absent(),
    this.rating = const Value.absent(),
    this.reviewText = const Value.absent(),
    this.visitedVerified = const Value.absent(),
    this.status = const Value.absent(),
    this.clientId = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.editedAt = const Value.absent(),
    this.serverUpdatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MapReviewsCompanion.insert({
    required String id,
    required String placeId,
    required String userId,
    required int rating,
    this.reviewText = const Value.absent(),
    this.visitedVerified = const Value.absent(),
    required String status,
    required String clientId,
    required DateTime createdAt,
    this.editedAt = const Value.absent(),
    required DateTime serverUpdatedAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        placeId = Value(placeId),
        userId = Value(userId),
        rating = Value(rating),
        status = Value(status),
        clientId = Value(clientId),
        createdAt = Value(createdAt),
        serverUpdatedAt = Value(serverUpdatedAt);
  static Insertable<MapReviewRow> custom({
    Expression<String>? id,
    Expression<String>? placeId,
    Expression<String>? userId,
    Expression<int>? rating,
    Expression<String>? reviewText,
    Expression<bool>? visitedVerified,
    Expression<String>? status,
    Expression<String>? clientId,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? editedAt,
    Expression<DateTime>? serverUpdatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (placeId != null) 'place_id': placeId,
      if (userId != null) 'user_id': userId,
      if (rating != null) 'rating': rating,
      if (reviewText != null) 'review_text': reviewText,
      if (visitedVerified != null) 'visited_verified': visitedVerified,
      if (status != null) 'status': status,
      if (clientId != null) 'client_id': clientId,
      if (createdAt != null) 'created_at': createdAt,
      if (editedAt != null) 'edited_at': editedAt,
      if (serverUpdatedAt != null) 'server_updated_at': serverUpdatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MapReviewsCompanion copyWith(
      {Value<String>? id,
      Value<String>? placeId,
      Value<String>? userId,
      Value<int>? rating,
      Value<String>? reviewText,
      Value<bool>? visitedVerified,
      Value<String>? status,
      Value<String>? clientId,
      Value<DateTime>? createdAt,
      Value<DateTime?>? editedAt,
      Value<DateTime>? serverUpdatedAt,
      Value<int>? rowid}) {
    return MapReviewsCompanion(
      id: id ?? this.id,
      placeId: placeId ?? this.placeId,
      userId: userId ?? this.userId,
      rating: rating ?? this.rating,
      reviewText: reviewText ?? this.reviewText,
      visitedVerified: visitedVerified ?? this.visitedVerified,
      status: status ?? this.status,
      clientId: clientId ?? this.clientId,
      createdAt: createdAt ?? this.createdAt,
      editedAt: editedAt ?? this.editedAt,
      serverUpdatedAt: serverUpdatedAt ?? this.serverUpdatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (placeId.present) {
      map['place_id'] = Variable<String>(placeId.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (rating.present) {
      map['rating'] = Variable<int>(rating.value);
    }
    if (reviewText.present) {
      map['review_text'] = Variable<String>(reviewText.value);
    }
    if (visitedVerified.present) {
      map['visited_verified'] = Variable<bool>(visitedVerified.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (clientId.present) {
      map['client_id'] = Variable<String>(clientId.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (editedAt.present) {
      map['edited_at'] = Variable<DateTime>(editedAt.value);
    }
    if (serverUpdatedAt.present) {
      map['server_updated_at'] = Variable<DateTime>(serverUpdatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MapReviewsCompanion(')
          ..write('id: $id, ')
          ..write('placeId: $placeId, ')
          ..write('userId: $userId, ')
          ..write('rating: $rating, ')
          ..write('reviewText: $reviewText, ')
          ..write('visitedVerified: $visitedVerified, ')
          ..write('status: $status, ')
          ..write('clientId: $clientId, ')
          ..write('createdAt: $createdAt, ')
          ..write('editedAt: $editedAt, ')
          ..write('serverUpdatedAt: $serverUpdatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MapReviewVotesTable extends MapReviewVotes
    with TableInfo<$MapReviewVotesTable, MapReviewVoteRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MapReviewVotesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _reviewIdMeta =
      const VerificationMeta('reviewId');
  @override
  late final GeneratedColumn<String> reviewId = GeneratedColumn<String>(
      'review_id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES map_reviews (id)'));
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
      'user_id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _helpfulMeta =
      const VerificationMeta('helpful');
  @override
  late final GeneratedColumn<bool> helpful = GeneratedColumn<bool>(
      'helpful', aliasedName, false,
      type: DriftSqlType.bool,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('CHECK ("helpful" IN (0, 1))'));
  @override
  List<GeneratedColumn> get $columns => [reviewId, userId, helpful];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'map_review_votes';
  @override
  VerificationContext validateIntegrity(Insertable<MapReviewVoteRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('review_id')) {
      context.handle(_reviewIdMeta,
          reviewId.isAcceptableOrUnknown(data['review_id']!, _reviewIdMeta));
    } else if (isInserting) {
      context.missing(_reviewIdMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(_userIdMeta,
          userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta));
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('helpful')) {
      context.handle(_helpfulMeta,
          helpful.isAcceptableOrUnknown(data['helpful']!, _helpfulMeta));
    } else if (isInserting) {
      context.missing(_helpfulMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {reviewId, userId};
  @override
  MapReviewVoteRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MapReviewVoteRow(
      reviewId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}review_id'])!,
      userId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}user_id'])!,
      helpful: attachedDatabase.typeMapping
          .read(DriftSqlType.bool, data['${effectivePrefix}helpful'])!,
    );
  }

  @override
  $MapReviewVotesTable createAlias(String alias) {
    return $MapReviewVotesTable(attachedDatabase, alias);
  }
}

class MapReviewVoteRow extends DataClass
    implements Insertable<MapReviewVoteRow> {
  final String reviewId;
  final String userId;
  final bool helpful;
  const MapReviewVoteRow(
      {required this.reviewId, required this.userId, required this.helpful});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['review_id'] = Variable<String>(reviewId);
    map['user_id'] = Variable<String>(userId);
    map['helpful'] = Variable<bool>(helpful);
    return map;
  }

  MapReviewVotesCompanion toCompanion(bool nullToAbsent) {
    return MapReviewVotesCompanion(
      reviewId: Value(reviewId),
      userId: Value(userId),
      helpful: Value(helpful),
    );
  }

  factory MapReviewVoteRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MapReviewVoteRow(
      reviewId: serializer.fromJson<String>(json['reviewId']),
      userId: serializer.fromJson<String>(json['userId']),
      helpful: serializer.fromJson<bool>(json['helpful']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'reviewId': serializer.toJson<String>(reviewId),
      'userId': serializer.toJson<String>(userId),
      'helpful': serializer.toJson<bool>(helpful),
    };
  }

  MapReviewVoteRow copyWith(
          {String? reviewId, String? userId, bool? helpful}) =>
      MapReviewVoteRow(
        reviewId: reviewId ?? this.reviewId,
        userId: userId ?? this.userId,
        helpful: helpful ?? this.helpful,
      );
  MapReviewVoteRow copyWithCompanion(MapReviewVotesCompanion data) {
    return MapReviewVoteRow(
      reviewId: data.reviewId.present ? data.reviewId.value : this.reviewId,
      userId: data.userId.present ? data.userId.value : this.userId,
      helpful: data.helpful.present ? data.helpful.value : this.helpful,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MapReviewVoteRow(')
          ..write('reviewId: $reviewId, ')
          ..write('userId: $userId, ')
          ..write('helpful: $helpful')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(reviewId, userId, helpful);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MapReviewVoteRow &&
          other.reviewId == this.reviewId &&
          other.userId == this.userId &&
          other.helpful == this.helpful);
}

class MapReviewVotesCompanion extends UpdateCompanion<MapReviewVoteRow> {
  final Value<String> reviewId;
  final Value<String> userId;
  final Value<bool> helpful;
  final Value<int> rowid;
  const MapReviewVotesCompanion({
    this.reviewId = const Value.absent(),
    this.userId = const Value.absent(),
    this.helpful = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MapReviewVotesCompanion.insert({
    required String reviewId,
    required String userId,
    required bool helpful,
    this.rowid = const Value.absent(),
  })  : reviewId = Value(reviewId),
        userId = Value(userId),
        helpful = Value(helpful);
  static Insertable<MapReviewVoteRow> custom({
    Expression<String>? reviewId,
    Expression<String>? userId,
    Expression<bool>? helpful,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (reviewId != null) 'review_id': reviewId,
      if (userId != null) 'user_id': userId,
      if (helpful != null) 'helpful': helpful,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MapReviewVotesCompanion copyWith(
      {Value<String>? reviewId,
      Value<String>? userId,
      Value<bool>? helpful,
      Value<int>? rowid}) {
    return MapReviewVotesCompanion(
      reviewId: reviewId ?? this.reviewId,
      userId: userId ?? this.userId,
      helpful: helpful ?? this.helpful,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (reviewId.present) {
      map['review_id'] = Variable<String>(reviewId.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (helpful.present) {
      map['helpful'] = Variable<bool>(helpful.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MapReviewVotesCompanion(')
          ..write('reviewId: $reviewId, ')
          ..write('userId: $userId, ')
          ..write('helpful: $helpful, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MapFuelPriceReportsTable extends MapFuelPriceReports
    with TableInfo<$MapFuelPriceReportsTable, MapFuelPriceReportRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MapFuelPriceReportsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _placeIdMeta =
      const VerificationMeta('placeId');
  @override
  late final GeneratedColumn<String> placeId = GeneratedColumn<String>(
      'place_id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES map_places (id)'));
  static const VerificationMeta _fuelTypeMeta =
      const VerificationMeta('fuelType');
  @override
  late final GeneratedColumn<String> fuelType = GeneratedColumn<String>(
      'fuel_type', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 50),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _priceMeta = const VerificationMeta('price');
  @override
  late final GeneratedColumn<double> price = GeneratedColumn<double>(
      'price', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _currencyMeta =
      const VerificationMeta('currency');
  @override
  late final GeneratedColumn<String> currency = GeneratedColumn<String>(
      'currency', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 3, maxTextLength: 3),
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('USD'));
  static const VerificationMeta _reportedByMeta =
      const VerificationMeta('reportedBy');
  @override
  late final GeneratedColumn<String> reportedBy = GeneratedColumn<String>(
      'reported_by', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _reportedAtMeta =
      const VerificationMeta('reportedAt');
  @override
  late final GeneratedColumn<DateTime> reportedAt = GeneratedColumn<DateTime>(
      'reported_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _clientIdMeta =
      const VerificationMeta('clientId');
  @override
  late final GeneratedColumn<String> clientId = GeneratedColumn<String>(
      'client_id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 64),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _serverUpdatedAtMeta =
      const VerificationMeta('serverUpdatedAt');
  @override
  late final GeneratedColumn<DateTime> serverUpdatedAt =
      GeneratedColumn<DateTime>('server_updated_at', aliasedName, false,
          type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        placeId,
        fuelType,
        price,
        currency,
        reportedBy,
        reportedAt,
        clientId,
        serverUpdatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'map_fuel_price_reports';
  @override
  VerificationContext validateIntegrity(
      Insertable<MapFuelPriceReportRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('place_id')) {
      context.handle(_placeIdMeta,
          placeId.isAcceptableOrUnknown(data['place_id']!, _placeIdMeta));
    } else if (isInserting) {
      context.missing(_placeIdMeta);
    }
    if (data.containsKey('fuel_type')) {
      context.handle(_fuelTypeMeta,
          fuelType.isAcceptableOrUnknown(data['fuel_type']!, _fuelTypeMeta));
    } else if (isInserting) {
      context.missing(_fuelTypeMeta);
    }
    if (data.containsKey('price')) {
      context.handle(
          _priceMeta, price.isAcceptableOrUnknown(data['price']!, _priceMeta));
    } else if (isInserting) {
      context.missing(_priceMeta);
    }
    if (data.containsKey('currency')) {
      context.handle(_currencyMeta,
          currency.isAcceptableOrUnknown(data['currency']!, _currencyMeta));
    }
    if (data.containsKey('reported_by')) {
      context.handle(
          _reportedByMeta,
          reportedBy.isAcceptableOrUnknown(
              data['reported_by']!, _reportedByMeta));
    } else if (isInserting) {
      context.missing(_reportedByMeta);
    }
    if (data.containsKey('reported_at')) {
      context.handle(
          _reportedAtMeta,
          reportedAt.isAcceptableOrUnknown(
              data['reported_at']!, _reportedAtMeta));
    } else if (isInserting) {
      context.missing(_reportedAtMeta);
    }
    if (data.containsKey('client_id')) {
      context.handle(_clientIdMeta,
          clientId.isAcceptableOrUnknown(data['client_id']!, _clientIdMeta));
    } else if (isInserting) {
      context.missing(_clientIdMeta);
    }
    if (data.containsKey('server_updated_at')) {
      context.handle(
          _serverUpdatedAtMeta,
          serverUpdatedAt.isAcceptableOrUnknown(
              data['server_updated_at']!, _serverUpdatedAtMeta));
    } else if (isInserting) {
      context.missing(_serverUpdatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MapFuelPriceReportRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MapFuelPriceReportRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      placeId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}place_id'])!,
      fuelType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}fuel_type'])!,
      price: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}price'])!,
      currency: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}currency'])!,
      reportedBy: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}reported_by'])!,
      reportedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}reported_at'])!,
      clientId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}client_id'])!,
      serverUpdatedAt: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}server_updated_at'])!,
    );
  }

  @override
  $MapFuelPriceReportsTable createAlias(String alias) {
    return $MapFuelPriceReportsTable(attachedDatabase, alias);
  }
}

class MapFuelPriceReportRow extends DataClass
    implements Insertable<MapFuelPriceReportRow> {
  final String id;
  final String placeId;
  final String fuelType;
  final double price;
  final String currency;
  final String reportedBy;
  final DateTime reportedAt;
  final String clientId;
  final DateTime serverUpdatedAt;
  const MapFuelPriceReportRow(
      {required this.id,
      required this.placeId,
      required this.fuelType,
      required this.price,
      required this.currency,
      required this.reportedBy,
      required this.reportedAt,
      required this.clientId,
      required this.serverUpdatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['place_id'] = Variable<String>(placeId);
    map['fuel_type'] = Variable<String>(fuelType);
    map['price'] = Variable<double>(price);
    map['currency'] = Variable<String>(currency);
    map['reported_by'] = Variable<String>(reportedBy);
    map['reported_at'] = Variable<DateTime>(reportedAt);
    map['client_id'] = Variable<String>(clientId);
    map['server_updated_at'] = Variable<DateTime>(serverUpdatedAt);
    return map;
  }

  MapFuelPriceReportsCompanion toCompanion(bool nullToAbsent) {
    return MapFuelPriceReportsCompanion(
      id: Value(id),
      placeId: Value(placeId),
      fuelType: Value(fuelType),
      price: Value(price),
      currency: Value(currency),
      reportedBy: Value(reportedBy),
      reportedAt: Value(reportedAt),
      clientId: Value(clientId),
      serverUpdatedAt: Value(serverUpdatedAt),
    );
  }

  factory MapFuelPriceReportRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MapFuelPriceReportRow(
      id: serializer.fromJson<String>(json['id']),
      placeId: serializer.fromJson<String>(json['placeId']),
      fuelType: serializer.fromJson<String>(json['fuelType']),
      price: serializer.fromJson<double>(json['price']),
      currency: serializer.fromJson<String>(json['currency']),
      reportedBy: serializer.fromJson<String>(json['reportedBy']),
      reportedAt: serializer.fromJson<DateTime>(json['reportedAt']),
      clientId: serializer.fromJson<String>(json['clientId']),
      serverUpdatedAt: serializer.fromJson<DateTime>(json['serverUpdatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'placeId': serializer.toJson<String>(placeId),
      'fuelType': serializer.toJson<String>(fuelType),
      'price': serializer.toJson<double>(price),
      'currency': serializer.toJson<String>(currency),
      'reportedBy': serializer.toJson<String>(reportedBy),
      'reportedAt': serializer.toJson<DateTime>(reportedAt),
      'clientId': serializer.toJson<String>(clientId),
      'serverUpdatedAt': serializer.toJson<DateTime>(serverUpdatedAt),
    };
  }

  MapFuelPriceReportRow copyWith(
          {String? id,
          String? placeId,
          String? fuelType,
          double? price,
          String? currency,
          String? reportedBy,
          DateTime? reportedAt,
          String? clientId,
          DateTime? serverUpdatedAt}) =>
      MapFuelPriceReportRow(
        id: id ?? this.id,
        placeId: placeId ?? this.placeId,
        fuelType: fuelType ?? this.fuelType,
        price: price ?? this.price,
        currency: currency ?? this.currency,
        reportedBy: reportedBy ?? this.reportedBy,
        reportedAt: reportedAt ?? this.reportedAt,
        clientId: clientId ?? this.clientId,
        serverUpdatedAt: serverUpdatedAt ?? this.serverUpdatedAt,
      );
  MapFuelPriceReportRow copyWithCompanion(MapFuelPriceReportsCompanion data) {
    return MapFuelPriceReportRow(
      id: data.id.present ? data.id.value : this.id,
      placeId: data.placeId.present ? data.placeId.value : this.placeId,
      fuelType: data.fuelType.present ? data.fuelType.value : this.fuelType,
      price: data.price.present ? data.price.value : this.price,
      currency: data.currency.present ? data.currency.value : this.currency,
      reportedBy:
          data.reportedBy.present ? data.reportedBy.value : this.reportedBy,
      reportedAt:
          data.reportedAt.present ? data.reportedAt.value : this.reportedAt,
      clientId: data.clientId.present ? data.clientId.value : this.clientId,
      serverUpdatedAt: data.serverUpdatedAt.present
          ? data.serverUpdatedAt.value
          : this.serverUpdatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MapFuelPriceReportRow(')
          ..write('id: $id, ')
          ..write('placeId: $placeId, ')
          ..write('fuelType: $fuelType, ')
          ..write('price: $price, ')
          ..write('currency: $currency, ')
          ..write('reportedBy: $reportedBy, ')
          ..write('reportedAt: $reportedAt, ')
          ..write('clientId: $clientId, ')
          ..write('serverUpdatedAt: $serverUpdatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, placeId, fuelType, price, currency,
      reportedBy, reportedAt, clientId, serverUpdatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MapFuelPriceReportRow &&
          other.id == this.id &&
          other.placeId == this.placeId &&
          other.fuelType == this.fuelType &&
          other.price == this.price &&
          other.currency == this.currency &&
          other.reportedBy == this.reportedBy &&
          other.reportedAt == this.reportedAt &&
          other.clientId == this.clientId &&
          other.serverUpdatedAt == this.serverUpdatedAt);
}

class MapFuelPriceReportsCompanion
    extends UpdateCompanion<MapFuelPriceReportRow> {
  final Value<String> id;
  final Value<String> placeId;
  final Value<String> fuelType;
  final Value<double> price;
  final Value<String> currency;
  final Value<String> reportedBy;
  final Value<DateTime> reportedAt;
  final Value<String> clientId;
  final Value<DateTime> serverUpdatedAt;
  final Value<int> rowid;
  const MapFuelPriceReportsCompanion({
    this.id = const Value.absent(),
    this.placeId = const Value.absent(),
    this.fuelType = const Value.absent(),
    this.price = const Value.absent(),
    this.currency = const Value.absent(),
    this.reportedBy = const Value.absent(),
    this.reportedAt = const Value.absent(),
    this.clientId = const Value.absent(),
    this.serverUpdatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MapFuelPriceReportsCompanion.insert({
    required String id,
    required String placeId,
    required String fuelType,
    required double price,
    this.currency = const Value.absent(),
    required String reportedBy,
    required DateTime reportedAt,
    required String clientId,
    required DateTime serverUpdatedAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        placeId = Value(placeId),
        fuelType = Value(fuelType),
        price = Value(price),
        reportedBy = Value(reportedBy),
        reportedAt = Value(reportedAt),
        clientId = Value(clientId),
        serverUpdatedAt = Value(serverUpdatedAt);
  static Insertable<MapFuelPriceReportRow> custom({
    Expression<String>? id,
    Expression<String>? placeId,
    Expression<String>? fuelType,
    Expression<double>? price,
    Expression<String>? currency,
    Expression<String>? reportedBy,
    Expression<DateTime>? reportedAt,
    Expression<String>? clientId,
    Expression<DateTime>? serverUpdatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (placeId != null) 'place_id': placeId,
      if (fuelType != null) 'fuel_type': fuelType,
      if (price != null) 'price': price,
      if (currency != null) 'currency': currency,
      if (reportedBy != null) 'reported_by': reportedBy,
      if (reportedAt != null) 'reported_at': reportedAt,
      if (clientId != null) 'client_id': clientId,
      if (serverUpdatedAt != null) 'server_updated_at': serverUpdatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MapFuelPriceReportsCompanion copyWith(
      {Value<String>? id,
      Value<String>? placeId,
      Value<String>? fuelType,
      Value<double>? price,
      Value<String>? currency,
      Value<String>? reportedBy,
      Value<DateTime>? reportedAt,
      Value<String>? clientId,
      Value<DateTime>? serverUpdatedAt,
      Value<int>? rowid}) {
    return MapFuelPriceReportsCompanion(
      id: id ?? this.id,
      placeId: placeId ?? this.placeId,
      fuelType: fuelType ?? this.fuelType,
      price: price ?? this.price,
      currency: currency ?? this.currency,
      reportedBy: reportedBy ?? this.reportedBy,
      reportedAt: reportedAt ?? this.reportedAt,
      clientId: clientId ?? this.clientId,
      serverUpdatedAt: serverUpdatedAt ?? this.serverUpdatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (placeId.present) {
      map['place_id'] = Variable<String>(placeId.value);
    }
    if (fuelType.present) {
      map['fuel_type'] = Variable<String>(fuelType.value);
    }
    if (price.present) {
      map['price'] = Variable<double>(price.value);
    }
    if (currency.present) {
      map['currency'] = Variable<String>(currency.value);
    }
    if (reportedBy.present) {
      map['reported_by'] = Variable<String>(reportedBy.value);
    }
    if (reportedAt.present) {
      map['reported_at'] = Variable<DateTime>(reportedAt.value);
    }
    if (clientId.present) {
      map['client_id'] = Variable<String>(clientId.value);
    }
    if (serverUpdatedAt.present) {
      map['server_updated_at'] = Variable<DateTime>(serverUpdatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MapFuelPriceReportsCompanion(')
          ..write('id: $id, ')
          ..write('placeId: $placeId, ')
          ..write('fuelType: $fuelType, ')
          ..write('price: $price, ')
          ..write('currency: $currency, ')
          ..write('reportedBy: $reportedBy, ')
          ..write('reportedAt: $reportedAt, ')
          ..write('clientId: $clientId, ')
          ..write('serverUpdatedAt: $serverUpdatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MapPlaceEditProposalsTable extends MapPlaceEditProposals
    with TableInfo<$MapPlaceEditProposalsTable, MapPlaceEditProposalRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MapPlaceEditProposalsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _placeIdMeta =
      const VerificationMeta('placeId');
  @override
  late final GeneratedColumn<String> placeId = GeneratedColumn<String>(
      'place_id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES map_places (id)'));
  static const VerificationMeta _proposedByMeta =
      const VerificationMeta('proposedBy');
  @override
  late final GeneratedColumn<String> proposedBy = GeneratedColumn<String>(
      'proposed_by', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _changesMeta =
      const VerificationMeta('changes');
  @override
  late final GeneratedColumn<String> changes = GeneratedColumn<String>(
      'changes', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 20),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _reviewedByMeta =
      const VerificationMeta('reviewedBy');
  @override
  late final GeneratedColumn<String> reviewedBy = GeneratedColumn<String>(
      'reviewed_by', aliasedName, true,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 0, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: false);
  static const VerificationMeta _reviewedAtMeta =
      const VerificationMeta('reviewedAt');
  @override
  late final GeneratedColumn<DateTime> reviewedAt = GeneratedColumn<DateTime>(
      'reviewed_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _reasonMeta = const VerificationMeta('reason');
  @override
  late final GeneratedColumn<String> reason = GeneratedColumn<String>(
      'reason', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _clientIdMeta =
      const VerificationMeta('clientId');
  @override
  late final GeneratedColumn<String> clientId = GeneratedColumn<String>(
      'client_id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 64),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _serverUpdatedAtMeta =
      const VerificationMeta('serverUpdatedAt');
  @override
  late final GeneratedColumn<DateTime> serverUpdatedAt =
      GeneratedColumn<DateTime>('server_updated_at', aliasedName, false,
          type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        placeId,
        proposedBy,
        changes,
        status,
        reviewedBy,
        reviewedAt,
        reason,
        clientId,
        serverUpdatedAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'map_place_edit_proposals';
  @override
  VerificationContext validateIntegrity(
      Insertable<MapPlaceEditProposalRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('place_id')) {
      context.handle(_placeIdMeta,
          placeId.isAcceptableOrUnknown(data['place_id']!, _placeIdMeta));
    } else if (isInserting) {
      context.missing(_placeIdMeta);
    }
    if (data.containsKey('proposed_by')) {
      context.handle(
          _proposedByMeta,
          proposedBy.isAcceptableOrUnknown(
              data['proposed_by']!, _proposedByMeta));
    } else if (isInserting) {
      context.missing(_proposedByMeta);
    }
    if (data.containsKey('changes')) {
      context.handle(_changesMeta,
          changes.isAcceptableOrUnknown(data['changes']!, _changesMeta));
    } else if (isInserting) {
      context.missing(_changesMeta);
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('reviewed_by')) {
      context.handle(
          _reviewedByMeta,
          reviewedBy.isAcceptableOrUnknown(
              data['reviewed_by']!, _reviewedByMeta));
    }
    if (data.containsKey('reviewed_at')) {
      context.handle(
          _reviewedAtMeta,
          reviewedAt.isAcceptableOrUnknown(
              data['reviewed_at']!, _reviewedAtMeta));
    }
    if (data.containsKey('reason')) {
      context.handle(_reasonMeta,
          reason.isAcceptableOrUnknown(data['reason']!, _reasonMeta));
    }
    if (data.containsKey('client_id')) {
      context.handle(_clientIdMeta,
          clientId.isAcceptableOrUnknown(data['client_id']!, _clientIdMeta));
    } else if (isInserting) {
      context.missing(_clientIdMeta);
    }
    if (data.containsKey('server_updated_at')) {
      context.handle(
          _serverUpdatedAtMeta,
          serverUpdatedAt.isAcceptableOrUnknown(
              data['server_updated_at']!, _serverUpdatedAtMeta));
    } else if (isInserting) {
      context.missing(_serverUpdatedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MapPlaceEditProposalRow map(Map<String, dynamic> data,
      {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MapPlaceEditProposalRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      placeId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}place_id'])!,
      proposedBy: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}proposed_by'])!,
      changes: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}changes'])!,
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      reviewedBy: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}reviewed_by']),
      reviewedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}reviewed_at']),
      reason: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}reason']),
      clientId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}client_id'])!,
      serverUpdatedAt: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}server_updated_at'])!,
    );
  }

  @override
  $MapPlaceEditProposalsTable createAlias(String alias) {
    return $MapPlaceEditProposalsTable(attachedDatabase, alias);
  }
}

class MapPlaceEditProposalRow extends DataClass
    implements Insertable<MapPlaceEditProposalRow> {
  final String id;
  final String placeId;
  final String proposedBy;
  final String changes;
  final String status;
  final String? reviewedBy;
  final DateTime? reviewedAt;
  final String? reason;
  final String clientId;
  final DateTime serverUpdatedAt;
  const MapPlaceEditProposalRow(
      {required this.id,
      required this.placeId,
      required this.proposedBy,
      required this.changes,
      required this.status,
      this.reviewedBy,
      this.reviewedAt,
      this.reason,
      required this.clientId,
      required this.serverUpdatedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['place_id'] = Variable<String>(placeId);
    map['proposed_by'] = Variable<String>(proposedBy);
    map['changes'] = Variable<String>(changes);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || reviewedBy != null) {
      map['reviewed_by'] = Variable<String>(reviewedBy);
    }
    if (!nullToAbsent || reviewedAt != null) {
      map['reviewed_at'] = Variable<DateTime>(reviewedAt);
    }
    if (!nullToAbsent || reason != null) {
      map['reason'] = Variable<String>(reason);
    }
    map['client_id'] = Variable<String>(clientId);
    map['server_updated_at'] = Variable<DateTime>(serverUpdatedAt);
    return map;
  }

  MapPlaceEditProposalsCompanion toCompanion(bool nullToAbsent) {
    return MapPlaceEditProposalsCompanion(
      id: Value(id),
      placeId: Value(placeId),
      proposedBy: Value(proposedBy),
      changes: Value(changes),
      status: Value(status),
      reviewedBy: reviewedBy == null && nullToAbsent
          ? const Value.absent()
          : Value(reviewedBy),
      reviewedAt: reviewedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(reviewedAt),
      reason:
          reason == null && nullToAbsent ? const Value.absent() : Value(reason),
      clientId: Value(clientId),
      serverUpdatedAt: Value(serverUpdatedAt),
    );
  }

  factory MapPlaceEditProposalRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MapPlaceEditProposalRow(
      id: serializer.fromJson<String>(json['id']),
      placeId: serializer.fromJson<String>(json['placeId']),
      proposedBy: serializer.fromJson<String>(json['proposedBy']),
      changes: serializer.fromJson<String>(json['changes']),
      status: serializer.fromJson<String>(json['status']),
      reviewedBy: serializer.fromJson<String?>(json['reviewedBy']),
      reviewedAt: serializer.fromJson<DateTime?>(json['reviewedAt']),
      reason: serializer.fromJson<String?>(json['reason']),
      clientId: serializer.fromJson<String>(json['clientId']),
      serverUpdatedAt: serializer.fromJson<DateTime>(json['serverUpdatedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'placeId': serializer.toJson<String>(placeId),
      'proposedBy': serializer.toJson<String>(proposedBy),
      'changes': serializer.toJson<String>(changes),
      'status': serializer.toJson<String>(status),
      'reviewedBy': serializer.toJson<String?>(reviewedBy),
      'reviewedAt': serializer.toJson<DateTime?>(reviewedAt),
      'reason': serializer.toJson<String?>(reason),
      'clientId': serializer.toJson<String>(clientId),
      'serverUpdatedAt': serializer.toJson<DateTime>(serverUpdatedAt),
    };
  }

  MapPlaceEditProposalRow copyWith(
          {String? id,
          String? placeId,
          String? proposedBy,
          String? changes,
          String? status,
          Value<String?> reviewedBy = const Value.absent(),
          Value<DateTime?> reviewedAt = const Value.absent(),
          Value<String?> reason = const Value.absent(),
          String? clientId,
          DateTime? serverUpdatedAt}) =>
      MapPlaceEditProposalRow(
        id: id ?? this.id,
        placeId: placeId ?? this.placeId,
        proposedBy: proposedBy ?? this.proposedBy,
        changes: changes ?? this.changes,
        status: status ?? this.status,
        reviewedBy: reviewedBy.present ? reviewedBy.value : this.reviewedBy,
        reviewedAt: reviewedAt.present ? reviewedAt.value : this.reviewedAt,
        reason: reason.present ? reason.value : this.reason,
        clientId: clientId ?? this.clientId,
        serverUpdatedAt: serverUpdatedAt ?? this.serverUpdatedAt,
      );
  MapPlaceEditProposalRow copyWithCompanion(
      MapPlaceEditProposalsCompanion data) {
    return MapPlaceEditProposalRow(
      id: data.id.present ? data.id.value : this.id,
      placeId: data.placeId.present ? data.placeId.value : this.placeId,
      proposedBy:
          data.proposedBy.present ? data.proposedBy.value : this.proposedBy,
      changes: data.changes.present ? data.changes.value : this.changes,
      status: data.status.present ? data.status.value : this.status,
      reviewedBy:
          data.reviewedBy.present ? data.reviewedBy.value : this.reviewedBy,
      reviewedAt:
          data.reviewedAt.present ? data.reviewedAt.value : this.reviewedAt,
      reason: data.reason.present ? data.reason.value : this.reason,
      clientId: data.clientId.present ? data.clientId.value : this.clientId,
      serverUpdatedAt: data.serverUpdatedAt.present
          ? data.serverUpdatedAt.value
          : this.serverUpdatedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MapPlaceEditProposalRow(')
          ..write('id: $id, ')
          ..write('placeId: $placeId, ')
          ..write('proposedBy: $proposedBy, ')
          ..write('changes: $changes, ')
          ..write('status: $status, ')
          ..write('reviewedBy: $reviewedBy, ')
          ..write('reviewedAt: $reviewedAt, ')
          ..write('reason: $reason, ')
          ..write('clientId: $clientId, ')
          ..write('serverUpdatedAt: $serverUpdatedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, placeId, proposedBy, changes, status,
      reviewedBy, reviewedAt, reason, clientId, serverUpdatedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MapPlaceEditProposalRow &&
          other.id == this.id &&
          other.placeId == this.placeId &&
          other.proposedBy == this.proposedBy &&
          other.changes == this.changes &&
          other.status == this.status &&
          other.reviewedBy == this.reviewedBy &&
          other.reviewedAt == this.reviewedAt &&
          other.reason == this.reason &&
          other.clientId == this.clientId &&
          other.serverUpdatedAt == this.serverUpdatedAt);
}

class MapPlaceEditProposalsCompanion
    extends UpdateCompanion<MapPlaceEditProposalRow> {
  final Value<String> id;
  final Value<String> placeId;
  final Value<String> proposedBy;
  final Value<String> changes;
  final Value<String> status;
  final Value<String?> reviewedBy;
  final Value<DateTime?> reviewedAt;
  final Value<String?> reason;
  final Value<String> clientId;
  final Value<DateTime> serverUpdatedAt;
  final Value<int> rowid;
  const MapPlaceEditProposalsCompanion({
    this.id = const Value.absent(),
    this.placeId = const Value.absent(),
    this.proposedBy = const Value.absent(),
    this.changes = const Value.absent(),
    this.status = const Value.absent(),
    this.reviewedBy = const Value.absent(),
    this.reviewedAt = const Value.absent(),
    this.reason = const Value.absent(),
    this.clientId = const Value.absent(),
    this.serverUpdatedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MapPlaceEditProposalsCompanion.insert({
    required String id,
    required String placeId,
    required String proposedBy,
    required String changes,
    required String status,
    this.reviewedBy = const Value.absent(),
    this.reviewedAt = const Value.absent(),
    this.reason = const Value.absent(),
    required String clientId,
    required DateTime serverUpdatedAt,
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        placeId = Value(placeId),
        proposedBy = Value(proposedBy),
        changes = Value(changes),
        status = Value(status),
        clientId = Value(clientId),
        serverUpdatedAt = Value(serverUpdatedAt);
  static Insertable<MapPlaceEditProposalRow> custom({
    Expression<String>? id,
    Expression<String>? placeId,
    Expression<String>? proposedBy,
    Expression<String>? changes,
    Expression<String>? status,
    Expression<String>? reviewedBy,
    Expression<DateTime>? reviewedAt,
    Expression<String>? reason,
    Expression<String>? clientId,
    Expression<DateTime>? serverUpdatedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (placeId != null) 'place_id': placeId,
      if (proposedBy != null) 'proposed_by': proposedBy,
      if (changes != null) 'changes': changes,
      if (status != null) 'status': status,
      if (reviewedBy != null) 'reviewed_by': reviewedBy,
      if (reviewedAt != null) 'reviewed_at': reviewedAt,
      if (reason != null) 'reason': reason,
      if (clientId != null) 'client_id': clientId,
      if (serverUpdatedAt != null) 'server_updated_at': serverUpdatedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MapPlaceEditProposalsCompanion copyWith(
      {Value<String>? id,
      Value<String>? placeId,
      Value<String>? proposedBy,
      Value<String>? changes,
      Value<String>? status,
      Value<String?>? reviewedBy,
      Value<DateTime?>? reviewedAt,
      Value<String?>? reason,
      Value<String>? clientId,
      Value<DateTime>? serverUpdatedAt,
      Value<int>? rowid}) {
    return MapPlaceEditProposalsCompanion(
      id: id ?? this.id,
      placeId: placeId ?? this.placeId,
      proposedBy: proposedBy ?? this.proposedBy,
      changes: changes ?? this.changes,
      status: status ?? this.status,
      reviewedBy: reviewedBy ?? this.reviewedBy,
      reviewedAt: reviewedAt ?? this.reviewedAt,
      reason: reason ?? this.reason,
      clientId: clientId ?? this.clientId,
      serverUpdatedAt: serverUpdatedAt ?? this.serverUpdatedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (placeId.present) {
      map['place_id'] = Variable<String>(placeId.value);
    }
    if (proposedBy.present) {
      map['proposed_by'] = Variable<String>(proposedBy.value);
    }
    if (changes.present) {
      map['changes'] = Variable<String>(changes.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (reviewedBy.present) {
      map['reviewed_by'] = Variable<String>(reviewedBy.value);
    }
    if (reviewedAt.present) {
      map['reviewed_at'] = Variable<DateTime>(reviewedAt.value);
    }
    if (reason.present) {
      map['reason'] = Variable<String>(reason.value);
    }
    if (clientId.present) {
      map['client_id'] = Variable<String>(clientId.value);
    }
    if (serverUpdatedAt.present) {
      map['server_updated_at'] = Variable<DateTime>(serverUpdatedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MapPlaceEditProposalsCompanion(')
          ..write('id: $id, ')
          ..write('placeId: $placeId, ')
          ..write('proposedBy: $proposedBy, ')
          ..write('changes: $changes, ')
          ..write('status: $status, ')
          ..write('reviewedBy: $reviewedBy, ')
          ..write('reviewedAt: $reviewedAt, ')
          ..write('reason: $reason, ')
          ..write('clientId: $clientId, ')
          ..write('serverUpdatedAt: $serverUpdatedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MapReportsTable extends MapReports
    with TableInfo<$MapReportsTable, MapReportRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MapReportsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
      'type', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 20),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _latitudeMeta =
      const VerificationMeta('latitude');
  @override
  late final GeneratedColumn<double> latitude = GeneratedColumn<double>(
      'latitude', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _longitudeMeta =
      const VerificationMeta('longitude');
  @override
  late final GeneratedColumn<double> longitude = GeneratedColumn<double>(
      'longitude', aliasedName, false,
      type: DriftSqlType.double, requiredDuringInsert: true);
  static const VerificationMeta _radiusMMeta =
      const VerificationMeta('radiusM');
  @override
  late final GeneratedColumn<int> radiusM = GeneratedColumn<int>(
      'radius_m', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(200));
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
      'note', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 0, maxTextLength: 240),
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _severityMeta =
      const VerificationMeta('severity');
  @override
  late final GeneratedColumn<int> severity = GeneratedColumn<int>(
      'severity', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(1));
  static const VerificationMeta _createdByMeta =
      const VerificationMeta('createdBy');
  @override
  late final GeneratedColumn<String> createdBy = GeneratedColumn<String>(
      'created_by', aliasedName, true,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 0, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: false);
  static const VerificationMeta _sourceMeta = const VerificationMeta('source');
  @override
  late final GeneratedColumn<String> source = GeneratedColumn<String>(
      'source', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 10),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _expiresAtMeta =
      const VerificationMeta('expiresAt');
  @override
  late final GeneratedColumn<DateTime> expiresAt = GeneratedColumn<DateTime>(
      'expires_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _confirmationsMeta =
      const VerificationMeta('confirmations');
  @override
  late final GeneratedColumn<int> confirmations = GeneratedColumn<int>(
      'confirmations', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _dismissalsMeta =
      const VerificationMeta('dismissals');
  @override
  late final GeneratedColumn<int> dismissals = GeneratedColumn<int>(
      'dismissals', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 20),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _serverUpdatedAtMeta =
      const VerificationMeta('serverUpdatedAt');
  @override
  late final GeneratedColumn<DateTime> serverUpdatedAt =
      GeneratedColumn<DateTime>('server_updated_at', aliasedName, false,
          type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _geohashMeta =
      const VerificationMeta('geohash');
  @override
  late final GeneratedColumn<String> geohash = GeneratedColumn<String>(
      'geohash', aliasedName, true,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 0, maxTextLength: 12),
      type: DriftSqlType.string,
      requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        type,
        latitude,
        longitude,
        radiusM,
        note,
        severity,
        createdBy,
        source,
        createdAt,
        expiresAt,
        confirmations,
        dismissals,
        status,
        serverUpdatedAt,
        geohash
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'map_reports';
  @override
  VerificationContext validateIntegrity(Insertable<MapReportRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('type')) {
      context.handle(
          _typeMeta, type.isAcceptableOrUnknown(data['type']!, _typeMeta));
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('latitude')) {
      context.handle(_latitudeMeta,
          latitude.isAcceptableOrUnknown(data['latitude']!, _latitudeMeta));
    } else if (isInserting) {
      context.missing(_latitudeMeta);
    }
    if (data.containsKey('longitude')) {
      context.handle(_longitudeMeta,
          longitude.isAcceptableOrUnknown(data['longitude']!, _longitudeMeta));
    } else if (isInserting) {
      context.missing(_longitudeMeta);
    }
    if (data.containsKey('radius_m')) {
      context.handle(_radiusMMeta,
          radiusM.isAcceptableOrUnknown(data['radius_m']!, _radiusMMeta));
    }
    if (data.containsKey('note')) {
      context.handle(
          _noteMeta, note.isAcceptableOrUnknown(data['note']!, _noteMeta));
    }
    if (data.containsKey('severity')) {
      context.handle(_severityMeta,
          severity.isAcceptableOrUnknown(data['severity']!, _severityMeta));
    }
    if (data.containsKey('created_by')) {
      context.handle(_createdByMeta,
          createdBy.isAcceptableOrUnknown(data['created_by']!, _createdByMeta));
    }
    if (data.containsKey('source')) {
      context.handle(_sourceMeta,
          source.isAcceptableOrUnknown(data['source']!, _sourceMeta));
    } else if (isInserting) {
      context.missing(_sourceMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('expires_at')) {
      context.handle(_expiresAtMeta,
          expiresAt.isAcceptableOrUnknown(data['expires_at']!, _expiresAtMeta));
    } else if (isInserting) {
      context.missing(_expiresAtMeta);
    }
    if (data.containsKey('confirmations')) {
      context.handle(
          _confirmationsMeta,
          confirmations.isAcceptableOrUnknown(
              data['confirmations']!, _confirmationsMeta));
    }
    if (data.containsKey('dismissals')) {
      context.handle(
          _dismissalsMeta,
          dismissals.isAcceptableOrUnknown(
              data['dismissals']!, _dismissalsMeta));
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('server_updated_at')) {
      context.handle(
          _serverUpdatedAtMeta,
          serverUpdatedAt.isAcceptableOrUnknown(
              data['server_updated_at']!, _serverUpdatedAtMeta));
    } else if (isInserting) {
      context.missing(_serverUpdatedAtMeta);
    }
    if (data.containsKey('geohash')) {
      context.handle(_geohashMeta,
          geohash.isAcceptableOrUnknown(data['geohash']!, _geohashMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MapReportRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MapReportRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      type: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}type'])!,
      latitude: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}latitude'])!,
      longitude: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}longitude'])!,
      radiusM: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}radius_m'])!,
      note: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}note'])!,
      severity: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}severity'])!,
      createdBy: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}created_by']),
      source: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}source'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      expiresAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}expires_at'])!,
      confirmations: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}confirmations'])!,
      dismissals: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}dismissals'])!,
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      serverUpdatedAt: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}server_updated_at'])!,
      geohash: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}geohash']),
    );
  }

  @override
  $MapReportsTable createAlias(String alias) {
    return $MapReportsTable(attachedDatabase, alias);
  }
}

class MapReportRow extends DataClass implements Insertable<MapReportRow> {
  final String id;
  final String type;
  final double latitude;
  final double longitude;
  final int radiusM;
  final String note;
  final int severity;
  final String? createdBy;
  final String source;
  final DateTime createdAt;
  final DateTime expiresAt;
  final int confirmations;
  final int dismissals;
  final String status;
  final DateTime serverUpdatedAt;
  final String? geohash;
  const MapReportRow(
      {required this.id,
      required this.type,
      required this.latitude,
      required this.longitude,
      required this.radiusM,
      required this.note,
      required this.severity,
      this.createdBy,
      required this.source,
      required this.createdAt,
      required this.expiresAt,
      required this.confirmations,
      required this.dismissals,
      required this.status,
      required this.serverUpdatedAt,
      this.geohash});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['type'] = Variable<String>(type);
    map['latitude'] = Variable<double>(latitude);
    map['longitude'] = Variable<double>(longitude);
    map['radius_m'] = Variable<int>(radiusM);
    map['note'] = Variable<String>(note);
    map['severity'] = Variable<int>(severity);
    if (!nullToAbsent || createdBy != null) {
      map['created_by'] = Variable<String>(createdBy);
    }
    map['source'] = Variable<String>(source);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['expires_at'] = Variable<DateTime>(expiresAt);
    map['confirmations'] = Variable<int>(confirmations);
    map['dismissals'] = Variable<int>(dismissals);
    map['status'] = Variable<String>(status);
    map['server_updated_at'] = Variable<DateTime>(serverUpdatedAt);
    if (!nullToAbsent || geohash != null) {
      map['geohash'] = Variable<String>(geohash);
    }
    return map;
  }

  MapReportsCompanion toCompanion(bool nullToAbsent) {
    return MapReportsCompanion(
      id: Value(id),
      type: Value(type),
      latitude: Value(latitude),
      longitude: Value(longitude),
      radiusM: Value(radiusM),
      note: Value(note),
      severity: Value(severity),
      createdBy: createdBy == null && nullToAbsent
          ? const Value.absent()
          : Value(createdBy),
      source: Value(source),
      createdAt: Value(createdAt),
      expiresAt: Value(expiresAt),
      confirmations: Value(confirmations),
      dismissals: Value(dismissals),
      status: Value(status),
      serverUpdatedAt: Value(serverUpdatedAt),
      geohash: geohash == null && nullToAbsent
          ? const Value.absent()
          : Value(geohash),
    );
  }

  factory MapReportRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MapReportRow(
      id: serializer.fromJson<String>(json['id']),
      type: serializer.fromJson<String>(json['type']),
      latitude: serializer.fromJson<double>(json['latitude']),
      longitude: serializer.fromJson<double>(json['longitude']),
      radiusM: serializer.fromJson<int>(json['radiusM']),
      note: serializer.fromJson<String>(json['note']),
      severity: serializer.fromJson<int>(json['severity']),
      createdBy: serializer.fromJson<String?>(json['createdBy']),
      source: serializer.fromJson<String>(json['source']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      expiresAt: serializer.fromJson<DateTime>(json['expiresAt']),
      confirmations: serializer.fromJson<int>(json['confirmations']),
      dismissals: serializer.fromJson<int>(json['dismissals']),
      status: serializer.fromJson<String>(json['status']),
      serverUpdatedAt: serializer.fromJson<DateTime>(json['serverUpdatedAt']),
      geohash: serializer.fromJson<String?>(json['geohash']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'type': serializer.toJson<String>(type),
      'latitude': serializer.toJson<double>(latitude),
      'longitude': serializer.toJson<double>(longitude),
      'radiusM': serializer.toJson<int>(radiusM),
      'note': serializer.toJson<String>(note),
      'severity': serializer.toJson<int>(severity),
      'createdBy': serializer.toJson<String?>(createdBy),
      'source': serializer.toJson<String>(source),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'expiresAt': serializer.toJson<DateTime>(expiresAt),
      'confirmations': serializer.toJson<int>(confirmations),
      'dismissals': serializer.toJson<int>(dismissals),
      'status': serializer.toJson<String>(status),
      'serverUpdatedAt': serializer.toJson<DateTime>(serverUpdatedAt),
      'geohash': serializer.toJson<String?>(geohash),
    };
  }

  MapReportRow copyWith(
          {String? id,
          String? type,
          double? latitude,
          double? longitude,
          int? radiusM,
          String? note,
          int? severity,
          Value<String?> createdBy = const Value.absent(),
          String? source,
          DateTime? createdAt,
          DateTime? expiresAt,
          int? confirmations,
          int? dismissals,
          String? status,
          DateTime? serverUpdatedAt,
          Value<String?> geohash = const Value.absent()}) =>
      MapReportRow(
        id: id ?? this.id,
        type: type ?? this.type,
        latitude: latitude ?? this.latitude,
        longitude: longitude ?? this.longitude,
        radiusM: radiusM ?? this.radiusM,
        note: note ?? this.note,
        severity: severity ?? this.severity,
        createdBy: createdBy.present ? createdBy.value : this.createdBy,
        source: source ?? this.source,
        createdAt: createdAt ?? this.createdAt,
        expiresAt: expiresAt ?? this.expiresAt,
        confirmations: confirmations ?? this.confirmations,
        dismissals: dismissals ?? this.dismissals,
        status: status ?? this.status,
        serverUpdatedAt: serverUpdatedAt ?? this.serverUpdatedAt,
        geohash: geohash.present ? geohash.value : this.geohash,
      );
  MapReportRow copyWithCompanion(MapReportsCompanion data) {
    return MapReportRow(
      id: data.id.present ? data.id.value : this.id,
      type: data.type.present ? data.type.value : this.type,
      latitude: data.latitude.present ? data.latitude.value : this.latitude,
      longitude: data.longitude.present ? data.longitude.value : this.longitude,
      radiusM: data.radiusM.present ? data.radiusM.value : this.radiusM,
      note: data.note.present ? data.note.value : this.note,
      severity: data.severity.present ? data.severity.value : this.severity,
      createdBy: data.createdBy.present ? data.createdBy.value : this.createdBy,
      source: data.source.present ? data.source.value : this.source,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      expiresAt: data.expiresAt.present ? data.expiresAt.value : this.expiresAt,
      confirmations: data.confirmations.present
          ? data.confirmations.value
          : this.confirmations,
      dismissals:
          data.dismissals.present ? data.dismissals.value : this.dismissals,
      status: data.status.present ? data.status.value : this.status,
      serverUpdatedAt: data.serverUpdatedAt.present
          ? data.serverUpdatedAt.value
          : this.serverUpdatedAt,
      geohash: data.geohash.present ? data.geohash.value : this.geohash,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MapReportRow(')
          ..write('id: $id, ')
          ..write('type: $type, ')
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude, ')
          ..write('radiusM: $radiusM, ')
          ..write('note: $note, ')
          ..write('severity: $severity, ')
          ..write('createdBy: $createdBy, ')
          ..write('source: $source, ')
          ..write('createdAt: $createdAt, ')
          ..write('expiresAt: $expiresAt, ')
          ..write('confirmations: $confirmations, ')
          ..write('dismissals: $dismissals, ')
          ..write('status: $status, ')
          ..write('serverUpdatedAt: $serverUpdatedAt, ')
          ..write('geohash: $geohash')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id,
      type,
      latitude,
      longitude,
      radiusM,
      note,
      severity,
      createdBy,
      source,
      createdAt,
      expiresAt,
      confirmations,
      dismissals,
      status,
      serverUpdatedAt,
      geohash);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MapReportRow &&
          other.id == this.id &&
          other.type == this.type &&
          other.latitude == this.latitude &&
          other.longitude == this.longitude &&
          other.radiusM == this.radiusM &&
          other.note == this.note &&
          other.severity == this.severity &&
          other.createdBy == this.createdBy &&
          other.source == this.source &&
          other.createdAt == this.createdAt &&
          other.expiresAt == this.expiresAt &&
          other.confirmations == this.confirmations &&
          other.dismissals == this.dismissals &&
          other.status == this.status &&
          other.serverUpdatedAt == this.serverUpdatedAt &&
          other.geohash == this.geohash);
}

class MapReportsCompanion extends UpdateCompanion<MapReportRow> {
  final Value<String> id;
  final Value<String> type;
  final Value<double> latitude;
  final Value<double> longitude;
  final Value<int> radiusM;
  final Value<String> note;
  final Value<int> severity;
  final Value<String?> createdBy;
  final Value<String> source;
  final Value<DateTime> createdAt;
  final Value<DateTime> expiresAt;
  final Value<int> confirmations;
  final Value<int> dismissals;
  final Value<String> status;
  final Value<DateTime> serverUpdatedAt;
  final Value<String?> geohash;
  final Value<int> rowid;
  const MapReportsCompanion({
    this.id = const Value.absent(),
    this.type = const Value.absent(),
    this.latitude = const Value.absent(),
    this.longitude = const Value.absent(),
    this.radiusM = const Value.absent(),
    this.note = const Value.absent(),
    this.severity = const Value.absent(),
    this.createdBy = const Value.absent(),
    this.source = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.expiresAt = const Value.absent(),
    this.confirmations = const Value.absent(),
    this.dismissals = const Value.absent(),
    this.status = const Value.absent(),
    this.serverUpdatedAt = const Value.absent(),
    this.geohash = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MapReportsCompanion.insert({
    required String id,
    required String type,
    required double latitude,
    required double longitude,
    this.radiusM = const Value.absent(),
    this.note = const Value.absent(),
    this.severity = const Value.absent(),
    this.createdBy = const Value.absent(),
    required String source,
    required DateTime createdAt,
    required DateTime expiresAt,
    this.confirmations = const Value.absent(),
    this.dismissals = const Value.absent(),
    required String status,
    required DateTime serverUpdatedAt,
    this.geohash = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        type = Value(type),
        latitude = Value(latitude),
        longitude = Value(longitude),
        source = Value(source),
        createdAt = Value(createdAt),
        expiresAt = Value(expiresAt),
        status = Value(status),
        serverUpdatedAt = Value(serverUpdatedAt);
  static Insertable<MapReportRow> custom({
    Expression<String>? id,
    Expression<String>? type,
    Expression<double>? latitude,
    Expression<double>? longitude,
    Expression<int>? radiusM,
    Expression<String>? note,
    Expression<int>? severity,
    Expression<String>? createdBy,
    Expression<String>? source,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? expiresAt,
    Expression<int>? confirmations,
    Expression<int>? dismissals,
    Expression<String>? status,
    Expression<DateTime>? serverUpdatedAt,
    Expression<String>? geohash,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (type != null) 'type': type,
      if (latitude != null) 'latitude': latitude,
      if (longitude != null) 'longitude': longitude,
      if (radiusM != null) 'radius_m': radiusM,
      if (note != null) 'note': note,
      if (severity != null) 'severity': severity,
      if (createdBy != null) 'created_by': createdBy,
      if (source != null) 'source': source,
      if (createdAt != null) 'created_at': createdAt,
      if (expiresAt != null) 'expires_at': expiresAt,
      if (confirmations != null) 'confirmations': confirmations,
      if (dismissals != null) 'dismissals': dismissals,
      if (status != null) 'status': status,
      if (serverUpdatedAt != null) 'server_updated_at': serverUpdatedAt,
      if (geohash != null) 'geohash': geohash,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MapReportsCompanion copyWith(
      {Value<String>? id,
      Value<String>? type,
      Value<double>? latitude,
      Value<double>? longitude,
      Value<int>? radiusM,
      Value<String>? note,
      Value<int>? severity,
      Value<String?>? createdBy,
      Value<String>? source,
      Value<DateTime>? createdAt,
      Value<DateTime>? expiresAt,
      Value<int>? confirmations,
      Value<int>? dismissals,
      Value<String>? status,
      Value<DateTime>? serverUpdatedAt,
      Value<String?>? geohash,
      Value<int>? rowid}) {
    return MapReportsCompanion(
      id: id ?? this.id,
      type: type ?? this.type,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      radiusM: radiusM ?? this.radiusM,
      note: note ?? this.note,
      severity: severity ?? this.severity,
      createdBy: createdBy ?? this.createdBy,
      source: source ?? this.source,
      createdAt: createdAt ?? this.createdAt,
      expiresAt: expiresAt ?? this.expiresAt,
      confirmations: confirmations ?? this.confirmations,
      dismissals: dismissals ?? this.dismissals,
      status: status ?? this.status,
      serverUpdatedAt: serverUpdatedAt ?? this.serverUpdatedAt,
      geohash: geohash ?? this.geohash,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (latitude.present) {
      map['latitude'] = Variable<double>(latitude.value);
    }
    if (longitude.present) {
      map['longitude'] = Variable<double>(longitude.value);
    }
    if (radiusM.present) {
      map['radius_m'] = Variable<int>(radiusM.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (severity.present) {
      map['severity'] = Variable<int>(severity.value);
    }
    if (createdBy.present) {
      map['created_by'] = Variable<String>(createdBy.value);
    }
    if (source.present) {
      map['source'] = Variable<String>(source.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (expiresAt.present) {
      map['expires_at'] = Variable<DateTime>(expiresAt.value);
    }
    if (confirmations.present) {
      map['confirmations'] = Variable<int>(confirmations.value);
    }
    if (dismissals.present) {
      map['dismissals'] = Variable<int>(dismissals.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (serverUpdatedAt.present) {
      map['server_updated_at'] = Variable<DateTime>(serverUpdatedAt.value);
    }
    if (geohash.present) {
      map['geohash'] = Variable<String>(geohash.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MapReportsCompanion(')
          ..write('id: $id, ')
          ..write('type: $type, ')
          ..write('latitude: $latitude, ')
          ..write('longitude: $longitude, ')
          ..write('radiusM: $radiusM, ')
          ..write('note: $note, ')
          ..write('severity: $severity, ')
          ..write('createdBy: $createdBy, ')
          ..write('source: $source, ')
          ..write('createdAt: $createdAt, ')
          ..write('expiresAt: $expiresAt, ')
          ..write('confirmations: $confirmations, ')
          ..write('dismissals: $dismissals, ')
          ..write('status: $status, ')
          ..write('serverUpdatedAt: $serverUpdatedAt, ')
          ..write('geohash: $geohash, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MapReportVotesTable extends MapReportVotes
    with TableInfo<$MapReportVotesTable, MapReportVoteRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MapReportVotesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _reportIdMeta =
      const VerificationMeta('reportId');
  @override
  late final GeneratedColumn<String> reportId = GeneratedColumn<String>(
      'report_id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('REFERENCES map_reports (id)'));
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
      'user_id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _valueMeta = const VerificationMeta('value');
  @override
  late final GeneratedColumn<String> value = GeneratedColumn<String>(
      'value', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 10),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [reportId, userId, value];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'map_report_votes';
  @override
  VerificationContext validateIntegrity(Insertable<MapReportVoteRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('report_id')) {
      context.handle(_reportIdMeta,
          reportId.isAcceptableOrUnknown(data['report_id']!, _reportIdMeta));
    } else if (isInserting) {
      context.missing(_reportIdMeta);
    }
    if (data.containsKey('user_id')) {
      context.handle(_userIdMeta,
          userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta));
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('value')) {
      context.handle(
          _valueMeta, value.isAcceptableOrUnknown(data['value']!, _valueMeta));
    } else if (isInserting) {
      context.missing(_valueMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {reportId, userId};
  @override
  MapReportVoteRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MapReportVoteRow(
      reportId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}report_id'])!,
      userId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}user_id'])!,
      value: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}value'])!,
    );
  }

  @override
  $MapReportVotesTable createAlias(String alias) {
    return $MapReportVotesTable(attachedDatabase, alias);
  }
}

class MapReportVoteRow extends DataClass
    implements Insertable<MapReportVoteRow> {
  final String reportId;
  final String userId;
  final String value;
  const MapReportVoteRow(
      {required this.reportId, required this.userId, required this.value});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['report_id'] = Variable<String>(reportId);
    map['user_id'] = Variable<String>(userId);
    map['value'] = Variable<String>(value);
    return map;
  }

  MapReportVotesCompanion toCompanion(bool nullToAbsent) {
    return MapReportVotesCompanion(
      reportId: Value(reportId),
      userId: Value(userId),
      value: Value(value),
    );
  }

  factory MapReportVoteRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MapReportVoteRow(
      reportId: serializer.fromJson<String>(json['reportId']),
      userId: serializer.fromJson<String>(json['userId']),
      value: serializer.fromJson<String>(json['value']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'reportId': serializer.toJson<String>(reportId),
      'userId': serializer.toJson<String>(userId),
      'value': serializer.toJson<String>(value),
    };
  }

  MapReportVoteRow copyWith(
          {String? reportId, String? userId, String? value}) =>
      MapReportVoteRow(
        reportId: reportId ?? this.reportId,
        userId: userId ?? this.userId,
        value: value ?? this.value,
      );
  MapReportVoteRow copyWithCompanion(MapReportVotesCompanion data) {
    return MapReportVoteRow(
      reportId: data.reportId.present ? data.reportId.value : this.reportId,
      userId: data.userId.present ? data.userId.value : this.userId,
      value: data.value.present ? data.value.value : this.value,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MapReportVoteRow(')
          ..write('reportId: $reportId, ')
          ..write('userId: $userId, ')
          ..write('value: $value')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(reportId, userId, value);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MapReportVoteRow &&
          other.reportId == this.reportId &&
          other.userId == this.userId &&
          other.value == this.value);
}

class MapReportVotesCompanion extends UpdateCompanion<MapReportVoteRow> {
  final Value<String> reportId;
  final Value<String> userId;
  final Value<String> value;
  final Value<int> rowid;
  const MapReportVotesCompanion({
    this.reportId = const Value.absent(),
    this.userId = const Value.absent(),
    this.value = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MapReportVotesCompanion.insert({
    required String reportId,
    required String userId,
    required String value,
    this.rowid = const Value.absent(),
  })  : reportId = Value(reportId),
        userId = Value(userId),
        value = Value(value);
  static Insertable<MapReportVoteRow> custom({
    Expression<String>? reportId,
    Expression<String>? userId,
    Expression<String>? value,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (reportId != null) 'report_id': reportId,
      if (userId != null) 'user_id': userId,
      if (value != null) 'value': value,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MapReportVotesCompanion copyWith(
      {Value<String>? reportId,
      Value<String>? userId,
      Value<String>? value,
      Value<int>? rowid}) {
    return MapReportVotesCompanion(
      reportId: reportId ?? this.reportId,
      userId: userId ?? this.userId,
      value: value ?? this.value,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (reportId.present) {
      map['report_id'] = Variable<String>(reportId.value);
    }
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (value.present) {
      map['value'] = Variable<String>(value.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MapReportVotesCompanion(')
          ..write('reportId: $reportId, ')
          ..write('userId: $userId, ')
          ..write('value: $value, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MapFlagsTable extends MapFlags
    with TableInfo<$MapFlagsTable, MapFlagRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MapFlagsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _targetTypeMeta =
      const VerificationMeta('targetType');
  @override
  late final GeneratedColumn<String> targetType = GeneratedColumn<String>(
      'target_type', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 20),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _targetIdMeta =
      const VerificationMeta('targetId');
  @override
  late final GeneratedColumn<String> targetId = GeneratedColumn<String>(
      'target_id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _reasonMeta = const VerificationMeta('reason');
  @override
  late final GeneratedColumn<String> reason = GeneratedColumn<String>(
      'reason', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 20),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _noteMeta = const VerificationMeta('note');
  @override
  late final GeneratedColumn<String> note = GeneratedColumn<String>(
      'note', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 0, maxTextLength: 300),
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant(''));
  static const VerificationMeta _flaggedByMeta =
      const VerificationMeta('flaggedBy');
  @override
  late final GeneratedColumn<String> flaggedBy = GeneratedColumn<String>(
      'flagged_by', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 20),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _handledByMeta =
      const VerificationMeta('handledBy');
  @override
  late final GeneratedColumn<String> handledBy = GeneratedColumn<String>(
      'handled_by', aliasedName, true,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 0, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: false);
  static const VerificationMeta _handledAtMeta =
      const VerificationMeta('handledAt');
  @override
  late final GeneratedColumn<DateTime> handledAt = GeneratedColumn<DateTime>(
      'handled_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _resolutionNoteMeta =
      const VerificationMeta('resolutionNote');
  @override
  late final GeneratedColumn<String> resolutionNote = GeneratedColumn<String>(
      'resolution_note', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        targetType,
        targetId,
        reason,
        note,
        flaggedBy,
        createdAt,
        status,
        handledBy,
        handledAt,
        resolutionNote
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'map_flags';
  @override
  VerificationContext validateIntegrity(Insertable<MapFlagRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('target_type')) {
      context.handle(
          _targetTypeMeta,
          targetType.isAcceptableOrUnknown(
              data['target_type']!, _targetTypeMeta));
    } else if (isInserting) {
      context.missing(_targetTypeMeta);
    }
    if (data.containsKey('target_id')) {
      context.handle(_targetIdMeta,
          targetId.isAcceptableOrUnknown(data['target_id']!, _targetIdMeta));
    } else if (isInserting) {
      context.missing(_targetIdMeta);
    }
    if (data.containsKey('reason')) {
      context.handle(_reasonMeta,
          reason.isAcceptableOrUnknown(data['reason']!, _reasonMeta));
    } else if (isInserting) {
      context.missing(_reasonMeta);
    }
    if (data.containsKey('note')) {
      context.handle(
          _noteMeta, note.isAcceptableOrUnknown(data['note']!, _noteMeta));
    }
    if (data.containsKey('flagged_by')) {
      context.handle(_flaggedByMeta,
          flaggedBy.isAcceptableOrUnknown(data['flagged_by']!, _flaggedByMeta));
    } else if (isInserting) {
      context.missing(_flaggedByMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('handled_by')) {
      context.handle(_handledByMeta,
          handledBy.isAcceptableOrUnknown(data['handled_by']!, _handledByMeta));
    }
    if (data.containsKey('handled_at')) {
      context.handle(_handledAtMeta,
          handledAt.isAcceptableOrUnknown(data['handled_at']!, _handledAtMeta));
    }
    if (data.containsKey('resolution_note')) {
      context.handle(
          _resolutionNoteMeta,
          resolutionNote.isAcceptableOrUnknown(
              data['resolution_note']!, _resolutionNoteMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MapFlagRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MapFlagRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      targetType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}target_type'])!,
      targetId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}target_id'])!,
      reason: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}reason'])!,
      note: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}note'])!,
      flaggedBy: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}flagged_by'])!,
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      handledBy: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}handled_by']),
      handledAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}handled_at']),
      resolutionNote: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}resolution_note']),
    );
  }

  @override
  $MapFlagsTable createAlias(String alias) {
    return $MapFlagsTable(attachedDatabase, alias);
  }
}

class MapFlagRow extends DataClass implements Insertable<MapFlagRow> {
  final String id;
  final String targetType;
  final String targetId;
  final String reason;
  final String note;
  final String flaggedBy;
  final DateTime createdAt;
  final String status;
  final String? handledBy;
  final DateTime? handledAt;
  final String? resolutionNote;
  const MapFlagRow(
      {required this.id,
      required this.targetType,
      required this.targetId,
      required this.reason,
      required this.note,
      required this.flaggedBy,
      required this.createdAt,
      required this.status,
      this.handledBy,
      this.handledAt,
      this.resolutionNote});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['target_type'] = Variable<String>(targetType);
    map['target_id'] = Variable<String>(targetId);
    map['reason'] = Variable<String>(reason);
    map['note'] = Variable<String>(note);
    map['flagged_by'] = Variable<String>(flaggedBy);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || handledBy != null) {
      map['handled_by'] = Variable<String>(handledBy);
    }
    if (!nullToAbsent || handledAt != null) {
      map['handled_at'] = Variable<DateTime>(handledAt);
    }
    if (!nullToAbsent || resolutionNote != null) {
      map['resolution_note'] = Variable<String>(resolutionNote);
    }
    return map;
  }

  MapFlagsCompanion toCompanion(bool nullToAbsent) {
    return MapFlagsCompanion(
      id: Value(id),
      targetType: Value(targetType),
      targetId: Value(targetId),
      reason: Value(reason),
      note: Value(note),
      flaggedBy: Value(flaggedBy),
      createdAt: Value(createdAt),
      status: Value(status),
      handledBy: handledBy == null && nullToAbsent
          ? const Value.absent()
          : Value(handledBy),
      handledAt: handledAt == null && nullToAbsent
          ? const Value.absent()
          : Value(handledAt),
      resolutionNote: resolutionNote == null && nullToAbsent
          ? const Value.absent()
          : Value(resolutionNote),
    );
  }

  factory MapFlagRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MapFlagRow(
      id: serializer.fromJson<String>(json['id']),
      targetType: serializer.fromJson<String>(json['targetType']),
      targetId: serializer.fromJson<String>(json['targetId']),
      reason: serializer.fromJson<String>(json['reason']),
      note: serializer.fromJson<String>(json['note']),
      flaggedBy: serializer.fromJson<String>(json['flaggedBy']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      status: serializer.fromJson<String>(json['status']),
      handledBy: serializer.fromJson<String?>(json['handledBy']),
      handledAt: serializer.fromJson<DateTime?>(json['handledAt']),
      resolutionNote: serializer.fromJson<String?>(json['resolutionNote']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'targetType': serializer.toJson<String>(targetType),
      'targetId': serializer.toJson<String>(targetId),
      'reason': serializer.toJson<String>(reason),
      'note': serializer.toJson<String>(note),
      'flaggedBy': serializer.toJson<String>(flaggedBy),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'status': serializer.toJson<String>(status),
      'handledBy': serializer.toJson<String?>(handledBy),
      'handledAt': serializer.toJson<DateTime?>(handledAt),
      'resolutionNote': serializer.toJson<String?>(resolutionNote),
    };
  }

  MapFlagRow copyWith(
          {String? id,
          String? targetType,
          String? targetId,
          String? reason,
          String? note,
          String? flaggedBy,
          DateTime? createdAt,
          String? status,
          Value<String?> handledBy = const Value.absent(),
          Value<DateTime?> handledAt = const Value.absent(),
          Value<String?> resolutionNote = const Value.absent()}) =>
      MapFlagRow(
        id: id ?? this.id,
        targetType: targetType ?? this.targetType,
        targetId: targetId ?? this.targetId,
        reason: reason ?? this.reason,
        note: note ?? this.note,
        flaggedBy: flaggedBy ?? this.flaggedBy,
        createdAt: createdAt ?? this.createdAt,
        status: status ?? this.status,
        handledBy: handledBy.present ? handledBy.value : this.handledBy,
        handledAt: handledAt.present ? handledAt.value : this.handledAt,
        resolutionNote:
            resolutionNote.present ? resolutionNote.value : this.resolutionNote,
      );
  MapFlagRow copyWithCompanion(MapFlagsCompanion data) {
    return MapFlagRow(
      id: data.id.present ? data.id.value : this.id,
      targetType:
          data.targetType.present ? data.targetType.value : this.targetType,
      targetId: data.targetId.present ? data.targetId.value : this.targetId,
      reason: data.reason.present ? data.reason.value : this.reason,
      note: data.note.present ? data.note.value : this.note,
      flaggedBy: data.flaggedBy.present ? data.flaggedBy.value : this.flaggedBy,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      status: data.status.present ? data.status.value : this.status,
      handledBy: data.handledBy.present ? data.handledBy.value : this.handledBy,
      handledAt: data.handledAt.present ? data.handledAt.value : this.handledAt,
      resolutionNote: data.resolutionNote.present
          ? data.resolutionNote.value
          : this.resolutionNote,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MapFlagRow(')
          ..write('id: $id, ')
          ..write('targetType: $targetType, ')
          ..write('targetId: $targetId, ')
          ..write('reason: $reason, ')
          ..write('note: $note, ')
          ..write('flaggedBy: $flaggedBy, ')
          ..write('createdAt: $createdAt, ')
          ..write('status: $status, ')
          ..write('handledBy: $handledBy, ')
          ..write('handledAt: $handledAt, ')
          ..write('resolutionNote: $resolutionNote')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, targetType, targetId, reason, note,
      flaggedBy, createdAt, status, handledBy, handledAt, resolutionNote);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MapFlagRow &&
          other.id == this.id &&
          other.targetType == this.targetType &&
          other.targetId == this.targetId &&
          other.reason == this.reason &&
          other.note == this.note &&
          other.flaggedBy == this.flaggedBy &&
          other.createdAt == this.createdAt &&
          other.status == this.status &&
          other.handledBy == this.handledBy &&
          other.handledAt == this.handledAt &&
          other.resolutionNote == this.resolutionNote);
}

class MapFlagsCompanion extends UpdateCompanion<MapFlagRow> {
  final Value<String> id;
  final Value<String> targetType;
  final Value<String> targetId;
  final Value<String> reason;
  final Value<String> note;
  final Value<String> flaggedBy;
  final Value<DateTime> createdAt;
  final Value<String> status;
  final Value<String?> handledBy;
  final Value<DateTime?> handledAt;
  final Value<String?> resolutionNote;
  final Value<int> rowid;
  const MapFlagsCompanion({
    this.id = const Value.absent(),
    this.targetType = const Value.absent(),
    this.targetId = const Value.absent(),
    this.reason = const Value.absent(),
    this.note = const Value.absent(),
    this.flaggedBy = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.status = const Value.absent(),
    this.handledBy = const Value.absent(),
    this.handledAt = const Value.absent(),
    this.resolutionNote = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MapFlagsCompanion.insert({
    required String id,
    required String targetType,
    required String targetId,
    required String reason,
    this.note = const Value.absent(),
    required String flaggedBy,
    required DateTime createdAt,
    required String status,
    this.handledBy = const Value.absent(),
    this.handledAt = const Value.absent(),
    this.resolutionNote = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        targetType = Value(targetType),
        targetId = Value(targetId),
        reason = Value(reason),
        flaggedBy = Value(flaggedBy),
        createdAt = Value(createdAt),
        status = Value(status);
  static Insertable<MapFlagRow> custom({
    Expression<String>? id,
    Expression<String>? targetType,
    Expression<String>? targetId,
    Expression<String>? reason,
    Expression<String>? note,
    Expression<String>? flaggedBy,
    Expression<DateTime>? createdAt,
    Expression<String>? status,
    Expression<String>? handledBy,
    Expression<DateTime>? handledAt,
    Expression<String>? resolutionNote,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (targetType != null) 'target_type': targetType,
      if (targetId != null) 'target_id': targetId,
      if (reason != null) 'reason': reason,
      if (note != null) 'note': note,
      if (flaggedBy != null) 'flagged_by': flaggedBy,
      if (createdAt != null) 'created_at': createdAt,
      if (status != null) 'status': status,
      if (handledBy != null) 'handled_by': handledBy,
      if (handledAt != null) 'handled_at': handledAt,
      if (resolutionNote != null) 'resolution_note': resolutionNote,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MapFlagsCompanion copyWith(
      {Value<String>? id,
      Value<String>? targetType,
      Value<String>? targetId,
      Value<String>? reason,
      Value<String>? note,
      Value<String>? flaggedBy,
      Value<DateTime>? createdAt,
      Value<String>? status,
      Value<String?>? handledBy,
      Value<DateTime?>? handledAt,
      Value<String?>? resolutionNote,
      Value<int>? rowid}) {
    return MapFlagsCompanion(
      id: id ?? this.id,
      targetType: targetType ?? this.targetType,
      targetId: targetId ?? this.targetId,
      reason: reason ?? this.reason,
      note: note ?? this.note,
      flaggedBy: flaggedBy ?? this.flaggedBy,
      createdAt: createdAt ?? this.createdAt,
      status: status ?? this.status,
      handledBy: handledBy ?? this.handledBy,
      handledAt: handledAt ?? this.handledAt,
      resolutionNote: resolutionNote ?? this.resolutionNote,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (targetType.present) {
      map['target_type'] = Variable<String>(targetType.value);
    }
    if (targetId.present) {
      map['target_id'] = Variable<String>(targetId.value);
    }
    if (reason.present) {
      map['reason'] = Variable<String>(reason.value);
    }
    if (note.present) {
      map['note'] = Variable<String>(note.value);
    }
    if (flaggedBy.present) {
      map['flagged_by'] = Variable<String>(flaggedBy.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (handledBy.present) {
      map['handled_by'] = Variable<String>(handledBy.value);
    }
    if (handledAt.present) {
      map['handled_at'] = Variable<DateTime>(handledAt.value);
    }
    if (resolutionNote.present) {
      map['resolution_note'] = Variable<String>(resolutionNote.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MapFlagsCompanion(')
          ..write('id: $id, ')
          ..write('targetType: $targetType, ')
          ..write('targetId: $targetId, ')
          ..write('reason: $reason, ')
          ..write('note: $note, ')
          ..write('flaggedBy: $flaggedBy, ')
          ..write('createdAt: $createdAt, ')
          ..write('status: $status, ')
          ..write('handledBy: $handledBy, ')
          ..write('handledAt: $handledAt, ')
          ..write('resolutionNote: $resolutionNote, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MapModerationActionsTable extends MapModerationActions
    with TableInfo<$MapModerationActionsTable, MapModerationActionRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MapModerationActionsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _actorMeta = const VerificationMeta('actor');
  @override
  late final GeneratedColumn<String> actor = GeneratedColumn<String>(
      'actor', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _actionMeta = const VerificationMeta('action');
  @override
  late final GeneratedColumn<String> action = GeneratedColumn<String>(
      'action', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 20),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _targetTypeMeta =
      const VerificationMeta('targetType');
  @override
  late final GeneratedColumn<String> targetType = GeneratedColumn<String>(
      'target_type', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 20),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _targetIdMeta =
      const VerificationMeta('targetId');
  @override
  late final GeneratedColumn<String> targetId = GeneratedColumn<String>(
      'target_id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _beforeMeta = const VerificationMeta('before');
  @override
  late final GeneratedColumn<String> before = GeneratedColumn<String>(
      'before', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('{}'));
  static const VerificationMeta _afterMeta = const VerificationMeta('after');
  @override
  late final GeneratedColumn<String> after = GeneratedColumn<String>(
      'after', aliasedName, false,
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('{}'));
  static const VerificationMeta _reasonMeta = const VerificationMeta('reason');
  @override
  late final GeneratedColumn<String> reason = GeneratedColumn<String>(
      'reason', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [
        id,
        actor,
        action,
        targetType,
        targetId,
        before,
        after,
        reason,
        createdAt
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'map_moderation_actions';
  @override
  VerificationContext validateIntegrity(
      Insertable<MapModerationActionRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('actor')) {
      context.handle(
          _actorMeta, actor.isAcceptableOrUnknown(data['actor']!, _actorMeta));
    } else if (isInserting) {
      context.missing(_actorMeta);
    }
    if (data.containsKey('action')) {
      context.handle(_actionMeta,
          action.isAcceptableOrUnknown(data['action']!, _actionMeta));
    } else if (isInserting) {
      context.missing(_actionMeta);
    }
    if (data.containsKey('target_type')) {
      context.handle(
          _targetTypeMeta,
          targetType.isAcceptableOrUnknown(
              data['target_type']!, _targetTypeMeta));
    } else if (isInserting) {
      context.missing(_targetTypeMeta);
    }
    if (data.containsKey('target_id')) {
      context.handle(_targetIdMeta,
          targetId.isAcceptableOrUnknown(data['target_id']!, _targetIdMeta));
    } else if (isInserting) {
      context.missing(_targetIdMeta);
    }
    if (data.containsKey('before')) {
      context.handle(_beforeMeta,
          before.isAcceptableOrUnknown(data['before']!, _beforeMeta));
    }
    if (data.containsKey('after')) {
      context.handle(
          _afterMeta, after.isAcceptableOrUnknown(data['after']!, _afterMeta));
    }
    if (data.containsKey('reason')) {
      context.handle(_reasonMeta,
          reason.isAcceptableOrUnknown(data['reason']!, _reasonMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MapModerationActionRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MapModerationActionRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      actor: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}actor'])!,
      action: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}action'])!,
      targetType: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}target_type'])!,
      targetId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}target_id'])!,
      before: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}before'])!,
      after: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}after'])!,
      reason: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}reason']),
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
    );
  }

  @override
  $MapModerationActionsTable createAlias(String alias) {
    return $MapModerationActionsTable(attachedDatabase, alias);
  }
}

class MapModerationActionRow extends DataClass
    implements Insertable<MapModerationActionRow> {
  final int id;
  final String actor;
  final String action;
  final String targetType;
  final String targetId;
  final String before;
  final String after;
  final String? reason;
  final DateTime createdAt;
  const MapModerationActionRow(
      {required this.id,
      required this.actor,
      required this.action,
      required this.targetType,
      required this.targetId,
      required this.before,
      required this.after,
      this.reason,
      required this.createdAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['actor'] = Variable<String>(actor);
    map['action'] = Variable<String>(action);
    map['target_type'] = Variable<String>(targetType);
    map['target_id'] = Variable<String>(targetId);
    map['before'] = Variable<String>(before);
    map['after'] = Variable<String>(after);
    if (!nullToAbsent || reason != null) {
      map['reason'] = Variable<String>(reason);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    return map;
  }

  MapModerationActionsCompanion toCompanion(bool nullToAbsent) {
    return MapModerationActionsCompanion(
      id: Value(id),
      actor: Value(actor),
      action: Value(action),
      targetType: Value(targetType),
      targetId: Value(targetId),
      before: Value(before),
      after: Value(after),
      reason:
          reason == null && nullToAbsent ? const Value.absent() : Value(reason),
      createdAt: Value(createdAt),
    );
  }

  factory MapModerationActionRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MapModerationActionRow(
      id: serializer.fromJson<int>(json['id']),
      actor: serializer.fromJson<String>(json['actor']),
      action: serializer.fromJson<String>(json['action']),
      targetType: serializer.fromJson<String>(json['targetType']),
      targetId: serializer.fromJson<String>(json['targetId']),
      before: serializer.fromJson<String>(json['before']),
      after: serializer.fromJson<String>(json['after']),
      reason: serializer.fromJson<String?>(json['reason']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'actor': serializer.toJson<String>(actor),
      'action': serializer.toJson<String>(action),
      'targetType': serializer.toJson<String>(targetType),
      'targetId': serializer.toJson<String>(targetId),
      'before': serializer.toJson<String>(before),
      'after': serializer.toJson<String>(after),
      'reason': serializer.toJson<String?>(reason),
      'createdAt': serializer.toJson<DateTime>(createdAt),
    };
  }

  MapModerationActionRow copyWith(
          {int? id,
          String? actor,
          String? action,
          String? targetType,
          String? targetId,
          String? before,
          String? after,
          Value<String?> reason = const Value.absent(),
          DateTime? createdAt}) =>
      MapModerationActionRow(
        id: id ?? this.id,
        actor: actor ?? this.actor,
        action: action ?? this.action,
        targetType: targetType ?? this.targetType,
        targetId: targetId ?? this.targetId,
        before: before ?? this.before,
        after: after ?? this.after,
        reason: reason.present ? reason.value : this.reason,
        createdAt: createdAt ?? this.createdAt,
      );
  MapModerationActionRow copyWithCompanion(MapModerationActionsCompanion data) {
    return MapModerationActionRow(
      id: data.id.present ? data.id.value : this.id,
      actor: data.actor.present ? data.actor.value : this.actor,
      action: data.action.present ? data.action.value : this.action,
      targetType:
          data.targetType.present ? data.targetType.value : this.targetType,
      targetId: data.targetId.present ? data.targetId.value : this.targetId,
      before: data.before.present ? data.before.value : this.before,
      after: data.after.present ? data.after.value : this.after,
      reason: data.reason.present ? data.reason.value : this.reason,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MapModerationActionRow(')
          ..write('id: $id, ')
          ..write('actor: $actor, ')
          ..write('action: $action, ')
          ..write('targetType: $targetType, ')
          ..write('targetId: $targetId, ')
          ..write('before: $before, ')
          ..write('after: $after, ')
          ..write('reason: $reason, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, actor, action, targetType, targetId,
      before, after, reason, createdAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MapModerationActionRow &&
          other.id == this.id &&
          other.actor == this.actor &&
          other.action == this.action &&
          other.targetType == this.targetType &&
          other.targetId == this.targetId &&
          other.before == this.before &&
          other.after == this.after &&
          other.reason == this.reason &&
          other.createdAt == this.createdAt);
}

class MapModerationActionsCompanion
    extends UpdateCompanion<MapModerationActionRow> {
  final Value<int> id;
  final Value<String> actor;
  final Value<String> action;
  final Value<String> targetType;
  final Value<String> targetId;
  final Value<String> before;
  final Value<String> after;
  final Value<String?> reason;
  final Value<DateTime> createdAt;
  const MapModerationActionsCompanion({
    this.id = const Value.absent(),
    this.actor = const Value.absent(),
    this.action = const Value.absent(),
    this.targetType = const Value.absent(),
    this.targetId = const Value.absent(),
    this.before = const Value.absent(),
    this.after = const Value.absent(),
    this.reason = const Value.absent(),
    this.createdAt = const Value.absent(),
  });
  MapModerationActionsCompanion.insert({
    this.id = const Value.absent(),
    required String actor,
    required String action,
    required String targetType,
    required String targetId,
    this.before = const Value.absent(),
    this.after = const Value.absent(),
    this.reason = const Value.absent(),
    required DateTime createdAt,
  })  : actor = Value(actor),
        action = Value(action),
        targetType = Value(targetType),
        targetId = Value(targetId),
        createdAt = Value(createdAt);
  static Insertable<MapModerationActionRow> custom({
    Expression<int>? id,
    Expression<String>? actor,
    Expression<String>? action,
    Expression<String>? targetType,
    Expression<String>? targetId,
    Expression<String>? before,
    Expression<String>? after,
    Expression<String>? reason,
    Expression<DateTime>? createdAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (actor != null) 'actor': actor,
      if (action != null) 'action': action,
      if (targetType != null) 'target_type': targetType,
      if (targetId != null) 'target_id': targetId,
      if (before != null) 'before': before,
      if (after != null) 'after': after,
      if (reason != null) 'reason': reason,
      if (createdAt != null) 'created_at': createdAt,
    });
  }

  MapModerationActionsCompanion copyWith(
      {Value<int>? id,
      Value<String>? actor,
      Value<String>? action,
      Value<String>? targetType,
      Value<String>? targetId,
      Value<String>? before,
      Value<String>? after,
      Value<String?>? reason,
      Value<DateTime>? createdAt}) {
    return MapModerationActionsCompanion(
      id: id ?? this.id,
      actor: actor ?? this.actor,
      action: action ?? this.action,
      targetType: targetType ?? this.targetType,
      targetId: targetId ?? this.targetId,
      before: before ?? this.before,
      after: after ?? this.after,
      reason: reason ?? this.reason,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (actor.present) {
      map['actor'] = Variable<String>(actor.value);
    }
    if (action.present) {
      map['action'] = Variable<String>(action.value);
    }
    if (targetType.present) {
      map['target_type'] = Variable<String>(targetType.value);
    }
    if (targetId.present) {
      map['target_id'] = Variable<String>(targetId.value);
    }
    if (before.present) {
      map['before'] = Variable<String>(before.value);
    }
    if (after.present) {
      map['after'] = Variable<String>(after.value);
    }
    if (reason.present) {
      map['reason'] = Variable<String>(reason.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MapModerationActionsCompanion(')
          ..write('id: $id, ')
          ..write('actor: $actor, ')
          ..write('action: $action, ')
          ..write('targetType: $targetType, ')
          ..write('targetId: $targetId, ')
          ..write('before: $before, ')
          ..write('after: $after, ')
          ..write('reason: $reason, ')
          ..write('createdAt: $createdAt')
          ..write(')'))
        .toString();
  }
}

class $MapUserTrustTable extends MapUserTrust
    with TableInfo<$MapUserTrustTable, MapUserTrustRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MapUserTrustTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _userIdMeta = const VerificationMeta('userId');
  @override
  late final GeneratedColumn<String> userId = GeneratedColumn<String>(
      'user_id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _levelMeta = const VerificationMeta('level');
  @override
  late final GeneratedColumn<int> level = GeneratedColumn<int>(
      'level', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _approvedCountMeta =
      const VerificationMeta('approvedCount');
  @override
  late final GeneratedColumn<int> approvedCount = GeneratedColumn<int>(
      'approved_count', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _rejectedCountMeta =
      const VerificationMeta('rejectedCount');
  @override
  late final GeneratedColumn<int> rejectedCount = GeneratedColumn<int>(
      'rejected_count', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _upheldFlagsCountMeta =
      const VerificationMeta('upheldFlagsCount');
  @override
  late final GeneratedColumn<int> upheldFlagsCount = GeneratedColumn<int>(
      'upheld_flags_count', aliasedName, false,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultValue: const Constant(0));
  static const VerificationMeta _suspendedUntilMeta =
      const VerificationMeta('suspendedUntil');
  @override
  late final GeneratedColumn<DateTime> suspendedUntil =
      GeneratedColumn<DateTime>('suspended_until', aliasedName, true,
          type: DriftSqlType.dateTime, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns => [
        userId,
        level,
        approvedCount,
        rejectedCount,
        upheldFlagsCount,
        suspendedUntil
      ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'map_user_trust';
  @override
  VerificationContext validateIntegrity(Insertable<MapUserTrustRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('user_id')) {
      context.handle(_userIdMeta,
          userId.isAcceptableOrUnknown(data['user_id']!, _userIdMeta));
    } else if (isInserting) {
      context.missing(_userIdMeta);
    }
    if (data.containsKey('level')) {
      context.handle(
          _levelMeta, level.isAcceptableOrUnknown(data['level']!, _levelMeta));
    }
    if (data.containsKey('approved_count')) {
      context.handle(
          _approvedCountMeta,
          approvedCount.isAcceptableOrUnknown(
              data['approved_count']!, _approvedCountMeta));
    }
    if (data.containsKey('rejected_count')) {
      context.handle(
          _rejectedCountMeta,
          rejectedCount.isAcceptableOrUnknown(
              data['rejected_count']!, _rejectedCountMeta));
    }
    if (data.containsKey('upheld_flags_count')) {
      context.handle(
          _upheldFlagsCountMeta,
          upheldFlagsCount.isAcceptableOrUnknown(
              data['upheld_flags_count']!, _upheldFlagsCountMeta));
    }
    if (data.containsKey('suspended_until')) {
      context.handle(
          _suspendedUntilMeta,
          suspendedUntil.isAcceptableOrUnknown(
              data['suspended_until']!, _suspendedUntilMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {userId};
  @override
  MapUserTrustRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MapUserTrustRow(
      userId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}user_id'])!,
      level: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}level'])!,
      approvedCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}approved_count'])!,
      rejectedCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}rejected_count'])!,
      upheldFlagsCount: attachedDatabase.typeMapping.read(
          DriftSqlType.int, data['${effectivePrefix}upheld_flags_count'])!,
      suspendedUntil: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}suspended_until']),
    );
  }

  @override
  $MapUserTrustTable createAlias(String alias) {
    return $MapUserTrustTable(attachedDatabase, alias);
  }
}

class MapUserTrustRow extends DataClass implements Insertable<MapUserTrustRow> {
  final String userId;
  final int level;
  final int approvedCount;
  final int rejectedCount;
  final int upheldFlagsCount;
  final DateTime? suspendedUntil;
  const MapUserTrustRow(
      {required this.userId,
      required this.level,
      required this.approvedCount,
      required this.rejectedCount,
      required this.upheldFlagsCount,
      this.suspendedUntil});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['user_id'] = Variable<String>(userId);
    map['level'] = Variable<int>(level);
    map['approved_count'] = Variable<int>(approvedCount);
    map['rejected_count'] = Variable<int>(rejectedCount);
    map['upheld_flags_count'] = Variable<int>(upheldFlagsCount);
    if (!nullToAbsent || suspendedUntil != null) {
      map['suspended_until'] = Variable<DateTime>(suspendedUntil);
    }
    return map;
  }

  MapUserTrustCompanion toCompanion(bool nullToAbsent) {
    return MapUserTrustCompanion(
      userId: Value(userId),
      level: Value(level),
      approvedCount: Value(approvedCount),
      rejectedCount: Value(rejectedCount),
      upheldFlagsCount: Value(upheldFlagsCount),
      suspendedUntil: suspendedUntil == null && nullToAbsent
          ? const Value.absent()
          : Value(suspendedUntil),
    );
  }

  factory MapUserTrustRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MapUserTrustRow(
      userId: serializer.fromJson<String>(json['userId']),
      level: serializer.fromJson<int>(json['level']),
      approvedCount: serializer.fromJson<int>(json['approvedCount']),
      rejectedCount: serializer.fromJson<int>(json['rejectedCount']),
      upheldFlagsCount: serializer.fromJson<int>(json['upheldFlagsCount']),
      suspendedUntil: serializer.fromJson<DateTime?>(json['suspendedUntil']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'userId': serializer.toJson<String>(userId),
      'level': serializer.toJson<int>(level),
      'approvedCount': serializer.toJson<int>(approvedCount),
      'rejectedCount': serializer.toJson<int>(rejectedCount),
      'upheldFlagsCount': serializer.toJson<int>(upheldFlagsCount),
      'suspendedUntil': serializer.toJson<DateTime?>(suspendedUntil),
    };
  }

  MapUserTrustRow copyWith(
          {String? userId,
          int? level,
          int? approvedCount,
          int? rejectedCount,
          int? upheldFlagsCount,
          Value<DateTime?> suspendedUntil = const Value.absent()}) =>
      MapUserTrustRow(
        userId: userId ?? this.userId,
        level: level ?? this.level,
        approvedCount: approvedCount ?? this.approvedCount,
        rejectedCount: rejectedCount ?? this.rejectedCount,
        upheldFlagsCount: upheldFlagsCount ?? this.upheldFlagsCount,
        suspendedUntil:
            suspendedUntil.present ? suspendedUntil.value : this.suspendedUntil,
      );
  MapUserTrustRow copyWithCompanion(MapUserTrustCompanion data) {
    return MapUserTrustRow(
      userId: data.userId.present ? data.userId.value : this.userId,
      level: data.level.present ? data.level.value : this.level,
      approvedCount: data.approvedCount.present
          ? data.approvedCount.value
          : this.approvedCount,
      rejectedCount: data.rejectedCount.present
          ? data.rejectedCount.value
          : this.rejectedCount,
      upheldFlagsCount: data.upheldFlagsCount.present
          ? data.upheldFlagsCount.value
          : this.upheldFlagsCount,
      suspendedUntil: data.suspendedUntil.present
          ? data.suspendedUntil.value
          : this.suspendedUntil,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MapUserTrustRow(')
          ..write('userId: $userId, ')
          ..write('level: $level, ')
          ..write('approvedCount: $approvedCount, ')
          ..write('rejectedCount: $rejectedCount, ')
          ..write('upheldFlagsCount: $upheldFlagsCount, ')
          ..write('suspendedUntil: $suspendedUntil')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(userId, level, approvedCount, rejectedCount,
      upheldFlagsCount, suspendedUntil);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MapUserTrustRow &&
          other.userId == this.userId &&
          other.level == this.level &&
          other.approvedCount == this.approvedCount &&
          other.rejectedCount == this.rejectedCount &&
          other.upheldFlagsCount == this.upheldFlagsCount &&
          other.suspendedUntil == this.suspendedUntil);
}

class MapUserTrustCompanion extends UpdateCompanion<MapUserTrustRow> {
  final Value<String> userId;
  final Value<int> level;
  final Value<int> approvedCount;
  final Value<int> rejectedCount;
  final Value<int> upheldFlagsCount;
  final Value<DateTime?> suspendedUntil;
  final Value<int> rowid;
  const MapUserTrustCompanion({
    this.userId = const Value.absent(),
    this.level = const Value.absent(),
    this.approvedCount = const Value.absent(),
    this.rejectedCount = const Value.absent(),
    this.upheldFlagsCount = const Value.absent(),
    this.suspendedUntil = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MapUserTrustCompanion.insert({
    required String userId,
    this.level = const Value.absent(),
    this.approvedCount = const Value.absent(),
    this.rejectedCount = const Value.absent(),
    this.upheldFlagsCount = const Value.absent(),
    this.suspendedUntil = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : userId = Value(userId);
  static Insertable<MapUserTrustRow> custom({
    Expression<String>? userId,
    Expression<int>? level,
    Expression<int>? approvedCount,
    Expression<int>? rejectedCount,
    Expression<int>? upheldFlagsCount,
    Expression<DateTime>? suspendedUntil,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (userId != null) 'user_id': userId,
      if (level != null) 'level': level,
      if (approvedCount != null) 'approved_count': approvedCount,
      if (rejectedCount != null) 'rejected_count': rejectedCount,
      if (upheldFlagsCount != null) 'upheld_flags_count': upheldFlagsCount,
      if (suspendedUntil != null) 'suspended_until': suspendedUntil,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MapUserTrustCompanion copyWith(
      {Value<String>? userId,
      Value<int>? level,
      Value<int>? approvedCount,
      Value<int>? rejectedCount,
      Value<int>? upheldFlagsCount,
      Value<DateTime?>? suspendedUntil,
      Value<int>? rowid}) {
    return MapUserTrustCompanion(
      userId: userId ?? this.userId,
      level: level ?? this.level,
      approvedCount: approvedCount ?? this.approvedCount,
      rejectedCount: rejectedCount ?? this.rejectedCount,
      upheldFlagsCount: upheldFlagsCount ?? this.upheldFlagsCount,
      suspendedUntil: suspendedUntil ?? this.suspendedUntil,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (userId.present) {
      map['user_id'] = Variable<String>(userId.value);
    }
    if (level.present) {
      map['level'] = Variable<int>(level.value);
    }
    if (approvedCount.present) {
      map['approved_count'] = Variable<int>(approvedCount.value);
    }
    if (rejectedCount.present) {
      map['rejected_count'] = Variable<int>(rejectedCount.value);
    }
    if (upheldFlagsCount.present) {
      map['upheld_flags_count'] = Variable<int>(upheldFlagsCount.value);
    }
    if (suspendedUntil.present) {
      map['suspended_until'] = Variable<DateTime>(suspendedUntil.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MapUserTrustCompanion(')
          ..write('userId: $userId, ')
          ..write('level: $level, ')
          ..write('approvedCount: $approvedCount, ')
          ..write('rejectedCount: $rejectedCount, ')
          ..write('upheldFlagsCount: $upheldFlagsCount, ')
          ..write('suspendedUntil: $suspendedUntil, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MapReportTypeConfigsTable extends MapReportTypeConfigs
    with TableInfo<$MapReportTypeConfigsTable, MapReportTypeConfigRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MapReportTypeConfigsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _typeKeyMeta =
      const VerificationMeta('typeKey');
  @override
  late final GeneratedColumn<String> typeKey = GeneratedColumn<String>(
      'type_key', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 20),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 60),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _defaultTtlHoursMeta =
      const VerificationMeta('defaultTtlHours');
  @override
  late final GeneratedColumn<int> defaultTtlHours = GeneratedColumn<int>(
      'default_ttl_hours', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  @override
  List<GeneratedColumn> get $columns => [typeKey, name, defaultTtlHours];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'map_report_type_configs';
  @override
  VerificationContext validateIntegrity(
      Insertable<MapReportTypeConfigRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('type_key')) {
      context.handle(_typeKeyMeta,
          typeKey.isAcceptableOrUnknown(data['type_key']!, _typeKeyMeta));
    } else if (isInserting) {
      context.missing(_typeKeyMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('default_ttl_hours')) {
      context.handle(
          _defaultTtlHoursMeta,
          defaultTtlHours.isAcceptableOrUnknown(
              data['default_ttl_hours']!, _defaultTtlHoursMeta));
    } else if (isInserting) {
      context.missing(_defaultTtlHoursMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {typeKey};
  @override
  MapReportTypeConfigRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MapReportTypeConfigRow(
      typeKey: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}type_key'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      defaultTtlHours: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}default_ttl_hours'])!,
    );
  }

  @override
  $MapReportTypeConfigsTable createAlias(String alias) {
    return $MapReportTypeConfigsTable(attachedDatabase, alias);
  }
}

class MapReportTypeConfigRow extends DataClass
    implements Insertable<MapReportTypeConfigRow> {
  final String typeKey;
  final String name;
  final int defaultTtlHours;
  const MapReportTypeConfigRow(
      {required this.typeKey,
      required this.name,
      required this.defaultTtlHours});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['type_key'] = Variable<String>(typeKey);
    map['name'] = Variable<String>(name);
    map['default_ttl_hours'] = Variable<int>(defaultTtlHours);
    return map;
  }

  MapReportTypeConfigsCompanion toCompanion(bool nullToAbsent) {
    return MapReportTypeConfigsCompanion(
      typeKey: Value(typeKey),
      name: Value(name),
      defaultTtlHours: Value(defaultTtlHours),
    );
  }

  factory MapReportTypeConfigRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MapReportTypeConfigRow(
      typeKey: serializer.fromJson<String>(json['typeKey']),
      name: serializer.fromJson<String>(json['name']),
      defaultTtlHours: serializer.fromJson<int>(json['defaultTtlHours']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'typeKey': serializer.toJson<String>(typeKey),
      'name': serializer.toJson<String>(name),
      'defaultTtlHours': serializer.toJson<int>(defaultTtlHours),
    };
  }

  MapReportTypeConfigRow copyWith(
          {String? typeKey, String? name, int? defaultTtlHours}) =>
      MapReportTypeConfigRow(
        typeKey: typeKey ?? this.typeKey,
        name: name ?? this.name,
        defaultTtlHours: defaultTtlHours ?? this.defaultTtlHours,
      );
  MapReportTypeConfigRow copyWithCompanion(MapReportTypeConfigsCompanion data) {
    return MapReportTypeConfigRow(
      typeKey: data.typeKey.present ? data.typeKey.value : this.typeKey,
      name: data.name.present ? data.name.value : this.name,
      defaultTtlHours: data.defaultTtlHours.present
          ? data.defaultTtlHours.value
          : this.defaultTtlHours,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MapReportTypeConfigRow(')
          ..write('typeKey: $typeKey, ')
          ..write('name: $name, ')
          ..write('defaultTtlHours: $defaultTtlHours')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(typeKey, name, defaultTtlHours);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MapReportTypeConfigRow &&
          other.typeKey == this.typeKey &&
          other.name == this.name &&
          other.defaultTtlHours == this.defaultTtlHours);
}

class MapReportTypeConfigsCompanion
    extends UpdateCompanion<MapReportTypeConfigRow> {
  final Value<String> typeKey;
  final Value<String> name;
  final Value<int> defaultTtlHours;
  final Value<int> rowid;
  const MapReportTypeConfigsCompanion({
    this.typeKey = const Value.absent(),
    this.name = const Value.absent(),
    this.defaultTtlHours = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MapReportTypeConfigsCompanion.insert({
    required String typeKey,
    required String name,
    required int defaultTtlHours,
    this.rowid = const Value.absent(),
  })  : typeKey = Value(typeKey),
        name = Value(name),
        defaultTtlHours = Value(defaultTtlHours);
  static Insertable<MapReportTypeConfigRow> custom({
    Expression<String>? typeKey,
    Expression<String>? name,
    Expression<int>? defaultTtlHours,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (typeKey != null) 'type_key': typeKey,
      if (name != null) 'name': name,
      if (defaultTtlHours != null) 'default_ttl_hours': defaultTtlHours,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MapReportTypeConfigsCompanion copyWith(
      {Value<String>? typeKey,
      Value<String>? name,
      Value<int>? defaultTtlHours,
      Value<int>? rowid}) {
    return MapReportTypeConfigsCompanion(
      typeKey: typeKey ?? this.typeKey,
      name: name ?? this.name,
      defaultTtlHours: defaultTtlHours ?? this.defaultTtlHours,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (typeKey.present) {
      map['type_key'] = Variable<String>(typeKey.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (defaultTtlHours.present) {
      map['default_ttl_hours'] = Variable<int>(defaultTtlHours.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MapReportTypeConfigsCompanion(')
          ..write('typeKey: $typeKey, ')
          ..write('name: $name, ')
          ..write('defaultTtlHours: $defaultTtlHours, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MapPacksTable extends MapPacks
    with TableInfo<$MapPacksTable, MapPackRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MapPacksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
      'id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
      'name', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 100),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _cellsMeta = const VerificationMeta('cells');
  @override
  late final GeneratedColumn<String> cells = GeneratedColumn<String>(
      'cells', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _cellCountMeta =
      const VerificationMeta('cellCount');
  @override
  late final GeneratedColumn<int> cellCount = GeneratedColumn<int>(
      'cell_count', aliasedName, false,
      type: DriftSqlType.int, requiredDuringInsert: true);
  static const VerificationMeta _downloadedAtMeta =
      const VerificationMeta('downloadedAt');
  @override
  late final GeneratedColumn<DateTime> downloadedAt = GeneratedColumn<DateTime>(
      'downloaded_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _lastSyncedAtMeta =
      const VerificationMeta('lastSyncedAt');
  @override
  late final GeneratedColumn<DateTime> lastSyncedAt = GeneratedColumn<DateTime>(
      'last_synced_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  static const VerificationMeta _sizeBytesMeta =
      const VerificationMeta('sizeBytes');
  @override
  late final GeneratedColumn<double> sizeBytes = GeneratedColumn<double>(
      'size_bytes', aliasedName, true,
      type: DriftSqlType.double, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns =>
      [id, name, cells, cellCount, downloadedAt, lastSyncedAt, sizeBytes];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'map_packs';
  @override
  VerificationContext validateIntegrity(Insertable<MapPackRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
          _nameMeta, name.isAcceptableOrUnknown(data['name']!, _nameMeta));
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('cells')) {
      context.handle(
          _cellsMeta, cells.isAcceptableOrUnknown(data['cells']!, _cellsMeta));
    } else if (isInserting) {
      context.missing(_cellsMeta);
    }
    if (data.containsKey('cell_count')) {
      context.handle(_cellCountMeta,
          cellCount.isAcceptableOrUnknown(data['cell_count']!, _cellCountMeta));
    } else if (isInserting) {
      context.missing(_cellCountMeta);
    }
    if (data.containsKey('downloaded_at')) {
      context.handle(
          _downloadedAtMeta,
          downloadedAt.isAcceptableOrUnknown(
              data['downloaded_at']!, _downloadedAtMeta));
    } else if (isInserting) {
      context.missing(_downloadedAtMeta);
    }
    if (data.containsKey('last_synced_at')) {
      context.handle(
          _lastSyncedAtMeta,
          lastSyncedAt.isAcceptableOrUnknown(
              data['last_synced_at']!, _lastSyncedAtMeta));
    }
    if (data.containsKey('size_bytes')) {
      context.handle(_sizeBytesMeta,
          sizeBytes.isAcceptableOrUnknown(data['size_bytes']!, _sizeBytesMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MapPackRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MapPackRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}id'])!,
      name: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}name'])!,
      cells: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}cells'])!,
      cellCount: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}cell_count'])!,
      downloadedAt: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}downloaded_at'])!,
      lastSyncedAt: attachedDatabase.typeMapping.read(
          DriftSqlType.dateTime, data['${effectivePrefix}last_synced_at']),
      sizeBytes: attachedDatabase.typeMapping
          .read(DriftSqlType.double, data['${effectivePrefix}size_bytes']),
    );
  }

  @override
  $MapPacksTable createAlias(String alias) {
    return $MapPacksTable(attachedDatabase, alias);
  }
}

class MapPackRow extends DataClass implements Insertable<MapPackRow> {
  final String id;
  final String name;
  final String cells;
  final int cellCount;
  final DateTime downloadedAt;
  final DateTime? lastSyncedAt;
  final double? sizeBytes;
  const MapPackRow(
      {required this.id,
      required this.name,
      required this.cells,
      required this.cellCount,
      required this.downloadedAt,
      this.lastSyncedAt,
      this.sizeBytes});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['name'] = Variable<String>(name);
    map['cells'] = Variable<String>(cells);
    map['cell_count'] = Variable<int>(cellCount);
    map['downloaded_at'] = Variable<DateTime>(downloadedAt);
    if (!nullToAbsent || lastSyncedAt != null) {
      map['last_synced_at'] = Variable<DateTime>(lastSyncedAt);
    }
    if (!nullToAbsent || sizeBytes != null) {
      map['size_bytes'] = Variable<double>(sizeBytes);
    }
    return map;
  }

  MapPacksCompanion toCompanion(bool nullToAbsent) {
    return MapPacksCompanion(
      id: Value(id),
      name: Value(name),
      cells: Value(cells),
      cellCount: Value(cellCount),
      downloadedAt: Value(downloadedAt),
      lastSyncedAt: lastSyncedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastSyncedAt),
      sizeBytes: sizeBytes == null && nullToAbsent
          ? const Value.absent()
          : Value(sizeBytes),
    );
  }

  factory MapPackRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MapPackRow(
      id: serializer.fromJson<String>(json['id']),
      name: serializer.fromJson<String>(json['name']),
      cells: serializer.fromJson<String>(json['cells']),
      cellCount: serializer.fromJson<int>(json['cellCount']),
      downloadedAt: serializer.fromJson<DateTime>(json['downloadedAt']),
      lastSyncedAt: serializer.fromJson<DateTime?>(json['lastSyncedAt']),
      sizeBytes: serializer.fromJson<double?>(json['sizeBytes']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'name': serializer.toJson<String>(name),
      'cells': serializer.toJson<String>(cells),
      'cellCount': serializer.toJson<int>(cellCount),
      'downloadedAt': serializer.toJson<DateTime>(downloadedAt),
      'lastSyncedAt': serializer.toJson<DateTime?>(lastSyncedAt),
      'sizeBytes': serializer.toJson<double?>(sizeBytes),
    };
  }

  MapPackRow copyWith(
          {String? id,
          String? name,
          String? cells,
          int? cellCount,
          DateTime? downloadedAt,
          Value<DateTime?> lastSyncedAt = const Value.absent(),
          Value<double?> sizeBytes = const Value.absent()}) =>
      MapPackRow(
        id: id ?? this.id,
        name: name ?? this.name,
        cells: cells ?? this.cells,
        cellCount: cellCount ?? this.cellCount,
        downloadedAt: downloadedAt ?? this.downloadedAt,
        lastSyncedAt:
            lastSyncedAt.present ? lastSyncedAt.value : this.lastSyncedAt,
        sizeBytes: sizeBytes.present ? sizeBytes.value : this.sizeBytes,
      );
  MapPackRow copyWithCompanion(MapPacksCompanion data) {
    return MapPackRow(
      id: data.id.present ? data.id.value : this.id,
      name: data.name.present ? data.name.value : this.name,
      cells: data.cells.present ? data.cells.value : this.cells,
      cellCount: data.cellCount.present ? data.cellCount.value : this.cellCount,
      downloadedAt: data.downloadedAt.present
          ? data.downloadedAt.value
          : this.downloadedAt,
      lastSyncedAt: data.lastSyncedAt.present
          ? data.lastSyncedAt.value
          : this.lastSyncedAt,
      sizeBytes: data.sizeBytes.present ? data.sizeBytes.value : this.sizeBytes,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MapPackRow(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('cells: $cells, ')
          ..write('cellCount: $cellCount, ')
          ..write('downloadedAt: $downloadedAt, ')
          ..write('lastSyncedAt: $lastSyncedAt, ')
          ..write('sizeBytes: $sizeBytes')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id, name, cells, cellCount, downloadedAt, lastSyncedAt, sizeBytes);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MapPackRow &&
          other.id == this.id &&
          other.name == this.name &&
          other.cells == this.cells &&
          other.cellCount == this.cellCount &&
          other.downloadedAt == this.downloadedAt &&
          other.lastSyncedAt == this.lastSyncedAt &&
          other.sizeBytes == this.sizeBytes);
}

class MapPacksCompanion extends UpdateCompanion<MapPackRow> {
  final Value<String> id;
  final Value<String> name;
  final Value<String> cells;
  final Value<int> cellCount;
  final Value<DateTime> downloadedAt;
  final Value<DateTime?> lastSyncedAt;
  final Value<double?> sizeBytes;
  final Value<int> rowid;
  const MapPacksCompanion({
    this.id = const Value.absent(),
    this.name = const Value.absent(),
    this.cells = const Value.absent(),
    this.cellCount = const Value.absent(),
    this.downloadedAt = const Value.absent(),
    this.lastSyncedAt = const Value.absent(),
    this.sizeBytes = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MapPacksCompanion.insert({
    required String id,
    required String name,
    required String cells,
    required int cellCount,
    required DateTime downloadedAt,
    this.lastSyncedAt = const Value.absent(),
    this.sizeBytes = const Value.absent(),
    this.rowid = const Value.absent(),
  })  : id = Value(id),
        name = Value(name),
        cells = Value(cells),
        cellCount = Value(cellCount),
        downloadedAt = Value(downloadedAt);
  static Insertable<MapPackRow> custom({
    Expression<String>? id,
    Expression<String>? name,
    Expression<String>? cells,
    Expression<int>? cellCount,
    Expression<DateTime>? downloadedAt,
    Expression<DateTime>? lastSyncedAt,
    Expression<double>? sizeBytes,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (name != null) 'name': name,
      if (cells != null) 'cells': cells,
      if (cellCount != null) 'cell_count': cellCount,
      if (downloadedAt != null) 'downloaded_at': downloadedAt,
      if (lastSyncedAt != null) 'last_synced_at': lastSyncedAt,
      if (sizeBytes != null) 'size_bytes': sizeBytes,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MapPacksCompanion copyWith(
      {Value<String>? id,
      Value<String>? name,
      Value<String>? cells,
      Value<int>? cellCount,
      Value<DateTime>? downloadedAt,
      Value<DateTime?>? lastSyncedAt,
      Value<double?>? sizeBytes,
      Value<int>? rowid}) {
    return MapPacksCompanion(
      id: id ?? this.id,
      name: name ?? this.name,
      cells: cells ?? this.cells,
      cellCount: cellCount ?? this.cellCount,
      downloadedAt: downloadedAt ?? this.downloadedAt,
      lastSyncedAt: lastSyncedAt ?? this.lastSyncedAt,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (cells.present) {
      map['cells'] = Variable<String>(cells.value);
    }
    if (cellCount.present) {
      map['cell_count'] = Variable<int>(cellCount.value);
    }
    if (downloadedAt.present) {
      map['downloaded_at'] = Variable<DateTime>(downloadedAt.value);
    }
    if (lastSyncedAt.present) {
      map['last_synced_at'] = Variable<DateTime>(lastSyncedAt.value);
    }
    if (sizeBytes.present) {
      map['size_bytes'] = Variable<double>(sizeBytes.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MapPacksCompanion(')
          ..write('id: $id, ')
          ..write('name: $name, ')
          ..write('cells: $cells, ')
          ..write('cellCount: $cellCount, ')
          ..write('downloadedAt: $downloadedAt, ')
          ..write('lastSyncedAt: $lastSyncedAt, ')
          ..write('sizeBytes: $sizeBytes, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MapOutboxTable extends MapOutbox
    with TableInfo<$MapOutboxTable, MapOutboxRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MapOutboxTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
      'id', aliasedName, false,
      hasAutoIncrement: true,
      type: DriftSqlType.int,
      requiredDuringInsert: false,
      defaultConstraints:
          GeneratedColumn.constraintIsAlways('PRIMARY KEY AUTOINCREMENT'));
  static const VerificationMeta _typeMeta = const VerificationMeta('type');
  @override
  late final GeneratedColumn<String> type = GeneratedColumn<String>(
      'type', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 30),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _payloadMeta =
      const VerificationMeta('payload');
  @override
  late final GeneratedColumn<String> payload = GeneratedColumn<String>(
      'payload', aliasedName, false,
      type: DriftSqlType.string, requiredDuringInsert: true);
  static const VerificationMeta _clientIdMeta =
      const VerificationMeta('clientId');
  @override
  late final GeneratedColumn<String> clientId = GeneratedColumn<String>(
      'client_id', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 64),
      type: DriftSqlType.string,
      requiredDuringInsert: true);
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
      'status', aliasedName, false,
      additionalChecks:
          GeneratedColumn.checkTextLength(minTextLength: 1, maxTextLength: 20),
      type: DriftSqlType.string,
      requiredDuringInsert: false,
      defaultValue: const Constant('pending'));
  static const VerificationMeta _rejectCodeMeta =
      const VerificationMeta('rejectCode');
  @override
  late final GeneratedColumn<String> rejectCode = GeneratedColumn<String>(
      'reject_code', aliasedName, true,
      type: DriftSqlType.string, requiredDuringInsert: false);
  static const VerificationMeta _createdAtMeta =
      const VerificationMeta('createdAt');
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
      'created_at', aliasedName, false,
      type: DriftSqlType.dateTime, requiredDuringInsert: true);
  static const VerificationMeta _syncedAtMeta =
      const VerificationMeta('syncedAt');
  @override
  late final GeneratedColumn<DateTime> syncedAt = GeneratedColumn<DateTime>(
      'synced_at', aliasedName, true,
      type: DriftSqlType.dateTime, requiredDuringInsert: false);
  @override
  List<GeneratedColumn> get $columns =>
      [id, type, payload, clientId, status, rejectCode, createdAt, syncedAt];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'map_outbox';
  @override
  VerificationContext validateIntegrity(Insertable<MapOutboxRow> instance,
      {bool isInserting = false}) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('type')) {
      context.handle(
          _typeMeta, type.isAcceptableOrUnknown(data['type']!, _typeMeta));
    } else if (isInserting) {
      context.missing(_typeMeta);
    }
    if (data.containsKey('payload')) {
      context.handle(_payloadMeta,
          payload.isAcceptableOrUnknown(data['payload']!, _payloadMeta));
    } else if (isInserting) {
      context.missing(_payloadMeta);
    }
    if (data.containsKey('client_id')) {
      context.handle(_clientIdMeta,
          clientId.isAcceptableOrUnknown(data['client_id']!, _clientIdMeta));
    } else if (isInserting) {
      context.missing(_clientIdMeta);
    }
    if (data.containsKey('status')) {
      context.handle(_statusMeta,
          status.isAcceptableOrUnknown(data['status']!, _statusMeta));
    }
    if (data.containsKey('reject_code')) {
      context.handle(
          _rejectCodeMeta,
          rejectCode.isAcceptableOrUnknown(
              data['reject_code']!, _rejectCodeMeta));
    }
    if (data.containsKey('created_at')) {
      context.handle(_createdAtMeta,
          createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta));
    } else if (isInserting) {
      context.missing(_createdAtMeta);
    }
    if (data.containsKey('synced_at')) {
      context.handle(_syncedAtMeta,
          syncedAt.isAcceptableOrUnknown(data['synced_at']!, _syncedAtMeta));
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  MapOutboxRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MapOutboxRow(
      id: attachedDatabase.typeMapping
          .read(DriftSqlType.int, data['${effectivePrefix}id'])!,
      type: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}type'])!,
      payload: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}payload'])!,
      clientId: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}client_id'])!,
      status: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}status'])!,
      rejectCode: attachedDatabase.typeMapping
          .read(DriftSqlType.string, data['${effectivePrefix}reject_code']),
      createdAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}created_at'])!,
      syncedAt: attachedDatabase.typeMapping
          .read(DriftSqlType.dateTime, data['${effectivePrefix}synced_at']),
    );
  }

  @override
  $MapOutboxTable createAlias(String alias) {
    return $MapOutboxTable(attachedDatabase, alias);
  }
}

class MapOutboxRow extends DataClass implements Insertable<MapOutboxRow> {
  final int id;
  final String type;
  final String payload;
  final String clientId;
  final String status;
  final String? rejectCode;
  final DateTime createdAt;
  final DateTime? syncedAt;
  const MapOutboxRow(
      {required this.id,
      required this.type,
      required this.payload,
      required this.clientId,
      required this.status,
      this.rejectCode,
      required this.createdAt,
      this.syncedAt});
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['type'] = Variable<String>(type);
    map['payload'] = Variable<String>(payload);
    map['client_id'] = Variable<String>(clientId);
    map['status'] = Variable<String>(status);
    if (!nullToAbsent || rejectCode != null) {
      map['reject_code'] = Variable<String>(rejectCode);
    }
    map['created_at'] = Variable<DateTime>(createdAt);
    if (!nullToAbsent || syncedAt != null) {
      map['synced_at'] = Variable<DateTime>(syncedAt);
    }
    return map;
  }

  MapOutboxCompanion toCompanion(bool nullToAbsent) {
    return MapOutboxCompanion(
      id: Value(id),
      type: Value(type),
      payload: Value(payload),
      clientId: Value(clientId),
      status: Value(status),
      rejectCode: rejectCode == null && nullToAbsent
          ? const Value.absent()
          : Value(rejectCode),
      createdAt: Value(createdAt),
      syncedAt: syncedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(syncedAt),
    );
  }

  factory MapOutboxRow.fromJson(Map<String, dynamic> json,
      {ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MapOutboxRow(
      id: serializer.fromJson<int>(json['id']),
      type: serializer.fromJson<String>(json['type']),
      payload: serializer.fromJson<String>(json['payload']),
      clientId: serializer.fromJson<String>(json['clientId']),
      status: serializer.fromJson<String>(json['status']),
      rejectCode: serializer.fromJson<String?>(json['rejectCode']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      syncedAt: serializer.fromJson<DateTime?>(json['syncedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'type': serializer.toJson<String>(type),
      'payload': serializer.toJson<String>(payload),
      'clientId': serializer.toJson<String>(clientId),
      'status': serializer.toJson<String>(status),
      'rejectCode': serializer.toJson<String?>(rejectCode),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'syncedAt': serializer.toJson<DateTime?>(syncedAt),
    };
  }

  MapOutboxRow copyWith(
          {int? id,
          String? type,
          String? payload,
          String? clientId,
          String? status,
          Value<String?> rejectCode = const Value.absent(),
          DateTime? createdAt,
          Value<DateTime?> syncedAt = const Value.absent()}) =>
      MapOutboxRow(
        id: id ?? this.id,
        type: type ?? this.type,
        payload: payload ?? this.payload,
        clientId: clientId ?? this.clientId,
        status: status ?? this.status,
        rejectCode: rejectCode.present ? rejectCode.value : this.rejectCode,
        createdAt: createdAt ?? this.createdAt,
        syncedAt: syncedAt.present ? syncedAt.value : this.syncedAt,
      );
  MapOutboxRow copyWithCompanion(MapOutboxCompanion data) {
    return MapOutboxRow(
      id: data.id.present ? data.id.value : this.id,
      type: data.type.present ? data.type.value : this.type,
      payload: data.payload.present ? data.payload.value : this.payload,
      clientId: data.clientId.present ? data.clientId.value : this.clientId,
      status: data.status.present ? data.status.value : this.status,
      rejectCode:
          data.rejectCode.present ? data.rejectCode.value : this.rejectCode,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      syncedAt: data.syncedAt.present ? data.syncedAt.value : this.syncedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MapOutboxRow(')
          ..write('id: $id, ')
          ..write('type: $type, ')
          ..write('payload: $payload, ')
          ..write('clientId: $clientId, ')
          ..write('status: $status, ')
          ..write('rejectCode: $rejectCode, ')
          ..write('createdAt: $createdAt, ')
          ..write('syncedAt: $syncedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
      id, type, payload, clientId, status, rejectCode, createdAt, syncedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MapOutboxRow &&
          other.id == this.id &&
          other.type == this.type &&
          other.payload == this.payload &&
          other.clientId == this.clientId &&
          other.status == this.status &&
          other.rejectCode == this.rejectCode &&
          other.createdAt == this.createdAt &&
          other.syncedAt == this.syncedAt);
}

class MapOutboxCompanion extends UpdateCompanion<MapOutboxRow> {
  final Value<int> id;
  final Value<String> type;
  final Value<String> payload;
  final Value<String> clientId;
  final Value<String> status;
  final Value<String?> rejectCode;
  final Value<DateTime> createdAt;
  final Value<DateTime?> syncedAt;
  const MapOutboxCompanion({
    this.id = const Value.absent(),
    this.type = const Value.absent(),
    this.payload = const Value.absent(),
    this.clientId = const Value.absent(),
    this.status = const Value.absent(),
    this.rejectCode = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.syncedAt = const Value.absent(),
  });
  MapOutboxCompanion.insert({
    this.id = const Value.absent(),
    required String type,
    required String payload,
    required String clientId,
    this.status = const Value.absent(),
    this.rejectCode = const Value.absent(),
    required DateTime createdAt,
    this.syncedAt = const Value.absent(),
  })  : type = Value(type),
        payload = Value(payload),
        clientId = Value(clientId),
        createdAt = Value(createdAt);
  static Insertable<MapOutboxRow> custom({
    Expression<int>? id,
    Expression<String>? type,
    Expression<String>? payload,
    Expression<String>? clientId,
    Expression<String>? status,
    Expression<String>? rejectCode,
    Expression<DateTime>? createdAt,
    Expression<DateTime>? syncedAt,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (type != null) 'type': type,
      if (payload != null) 'payload': payload,
      if (clientId != null) 'client_id': clientId,
      if (status != null) 'status': status,
      if (rejectCode != null) 'reject_code': rejectCode,
      if (createdAt != null) 'created_at': createdAt,
      if (syncedAt != null) 'synced_at': syncedAt,
    });
  }

  MapOutboxCompanion copyWith(
      {Value<int>? id,
      Value<String>? type,
      Value<String>? payload,
      Value<String>? clientId,
      Value<String>? status,
      Value<String?>? rejectCode,
      Value<DateTime>? createdAt,
      Value<DateTime?>? syncedAt}) {
    return MapOutboxCompanion(
      id: id ?? this.id,
      type: type ?? this.type,
      payload: payload ?? this.payload,
      clientId: clientId ?? this.clientId,
      status: status ?? this.status,
      rejectCode: rejectCode ?? this.rejectCode,
      createdAt: createdAt ?? this.createdAt,
      syncedAt: syncedAt ?? this.syncedAt,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (type.present) {
      map['type'] = Variable<String>(type.value);
    }
    if (payload.present) {
      map['payload'] = Variable<String>(payload.value);
    }
    if (clientId.present) {
      map['client_id'] = Variable<String>(clientId.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (rejectCode.present) {
      map['reject_code'] = Variable<String>(rejectCode.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (syncedAt.present) {
      map['synced_at'] = Variable<DateTime>(syncedAt.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MapOutboxCompanion(')
          ..write('id: $id, ')
          ..write('type: $type, ')
          ..write('payload: $payload, ')
          ..write('clientId: $clientId, ')
          ..write('status: $status, ')
          ..write('rejectCode: $rejectCode, ')
          ..write('createdAt: $createdAt, ')
          ..write('syncedAt: $syncedAt')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $VehiclesTable vehicles = $VehiclesTable(this);
  late final $FuelRecordsTable fuelRecords = $FuelRecordsTable(this);
  late final $TripsTable trips = $TripsTable(this);
  late final $GpsPointsTable gpsPoints = $GpsPointsTable(this);
  late final $MaintenanceRecordsTable maintenanceRecords =
      $MaintenanceRecordsTable(this);
  late final $SyncQueueTable syncQueue = $SyncQueueTable(this);
  late final $MapCategoriesTable mapCategories = $MapCategoriesTable(this);
  late final $MapSpecializationsTable mapSpecializations =
      $MapSpecializationsTable(this);
  late final $MapPlacesTable mapPlaces = $MapPlacesTable(this);
  late final $MapPlaceSpecializationsTable mapPlaceSpecializations =
      $MapPlaceSpecializationsTable(this);
  late final $MapReviewsTable mapReviews = $MapReviewsTable(this);
  late final $MapReviewVotesTable mapReviewVotes = $MapReviewVotesTable(this);
  late final $MapFuelPriceReportsTable mapFuelPriceReports =
      $MapFuelPriceReportsTable(this);
  late final $MapPlaceEditProposalsTable mapPlaceEditProposals =
      $MapPlaceEditProposalsTable(this);
  late final $MapReportsTable mapReports = $MapReportsTable(this);
  late final $MapReportVotesTable mapReportVotes = $MapReportVotesTable(this);
  late final $MapFlagsTable mapFlags = $MapFlagsTable(this);
  late final $MapModerationActionsTable mapModerationActions =
      $MapModerationActionsTable(this);
  late final $MapUserTrustTable mapUserTrust = $MapUserTrustTable(this);
  late final $MapReportTypeConfigsTable mapReportTypeConfigs =
      $MapReportTypeConfigsTable(this);
  late final $MapPacksTable mapPacks = $MapPacksTable(this);
  late final $MapOutboxTable mapOutbox = $MapOutboxTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
        vehicles,
        fuelRecords,
        trips,
        gpsPoints,
        maintenanceRecords,
        syncQueue,
        mapCategories,
        mapSpecializations,
        mapPlaces,
        mapPlaceSpecializations,
        mapReviews,
        mapReviewVotes,
        mapFuelPriceReports,
        mapPlaceEditProposals,
        mapReports,
        mapReportVotes,
        mapFlags,
        mapModerationActions,
        mapUserTrust,
        mapReportTypeConfigs,
        mapPacks,
        mapOutbox
      ];
}

typedef $$VehiclesTableCreateCompanionBuilder = VehiclesCompanion Function({
  required String id,
  required String name,
  required String type,
  required String manufacturer,
  required String model,
  required int year,
  required String engine,
  required String fuelType,
  required double tankCapacityLitres,
  required double referenceConsumption,
  Value<int?> seatingCapacity,
  Value<double?> payloadCapacityKg,
  Value<bool> isActive,
  Value<int> rowid,
});
typedef $$VehiclesTableUpdateCompanionBuilder = VehiclesCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<String> type,
  Value<String> manufacturer,
  Value<String> model,
  Value<int> year,
  Value<String> engine,
  Value<String> fuelType,
  Value<double> tankCapacityLitres,
  Value<double> referenceConsumption,
  Value<int?> seatingCapacity,
  Value<double?> payloadCapacityKg,
  Value<bool> isActive,
  Value<int> rowid,
});

final class $$VehiclesTableReferences
    extends BaseReferences<_$AppDatabase, $VehiclesTable, Vehicle> {
  $$VehiclesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$FuelRecordsTable, List<FuelRecord>>
      _fuelRecordsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
          db.fuelRecords,
          aliasName:
              $_aliasNameGenerator(db.vehicles.id, db.fuelRecords.vehicleId));

  $$FuelRecordsTableProcessedTableManager get fuelRecordsRefs {
    final manager = $$FuelRecordsTableTableManager($_db, $_db.fuelRecords)
        .filter((f) => f.vehicleId.id($_item.id));

    final cache = $_typedResult.readTableOrNull(_fuelRecordsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$TripsTable, List<Trip>> _tripsRefsTable(
          _$AppDatabase db) =>
      MultiTypedResultKey.fromTable(db.trips,
          aliasName: $_aliasNameGenerator(db.vehicles.id, db.trips.vehicleId));

  $$TripsTableProcessedTableManager get tripsRefs {
    final manager = $$TripsTableTableManager($_db, $_db.trips)
        .filter((f) => f.vehicleId.id($_item.id));

    final cache = $_typedResult.readTableOrNull(_tripsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$GpsPointsTable, List<GpsPointRecord>>
      _gpsPointsRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.gpsPoints,
              aliasName:
                  $_aliasNameGenerator(db.vehicles.id, db.gpsPoints.vehicleId));

  $$GpsPointsTableProcessedTableManager get gpsPointsRefs {
    final manager = $$GpsPointsTableTableManager($_db, $_db.gpsPoints)
        .filter((f) => f.vehicleId.id($_item.id));

    final cache = $_typedResult.readTableOrNull(_gpsPointsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$MaintenanceRecordsTable, List<MaintenanceRecord>>
      _maintenanceRecordsRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.maintenanceRecords,
              aliasName: $_aliasNameGenerator(
                  db.vehicles.id, db.maintenanceRecords.vehicleId));

  $$MaintenanceRecordsTableProcessedTableManager get maintenanceRecordsRefs {
    final manager =
        $$MaintenanceRecordsTableTableManager($_db, $_db.maintenanceRecords)
            .filter((f) => f.vehicleId.id($_item.id));

    final cache =
        $_typedResult.readTableOrNull(_maintenanceRecordsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$VehiclesTableFilterComposer
    extends Composer<_$AppDatabase, $VehiclesTable> {
  $$VehiclesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get type => $composableBuilder(
      column: $table.type, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get manufacturer => $composableBuilder(
      column: $table.manufacturer, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get model => $composableBuilder(
      column: $table.model, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get year => $composableBuilder(
      column: $table.year, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get engine => $composableBuilder(
      column: $table.engine, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get fuelType => $composableBuilder(
      column: $table.fuelType, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get tankCapacityLitres => $composableBuilder(
      column: $table.tankCapacityLitres,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get referenceConsumption => $composableBuilder(
      column: $table.referenceConsumption,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get seatingCapacity => $composableBuilder(
      column: $table.seatingCapacity,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get payloadCapacityKg => $composableBuilder(
      column: $table.payloadCapacityKg,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isActive => $composableBuilder(
      column: $table.isActive, builder: (column) => ColumnFilters(column));

  Expression<bool> fuelRecordsRefs(
      Expression<bool> Function($$FuelRecordsTableFilterComposer f) f) {
    final $$FuelRecordsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.fuelRecords,
        getReferencedColumn: (t) => t.vehicleId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$FuelRecordsTableFilterComposer(
              $db: $db,
              $table: $db.fuelRecords,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> tripsRefs(
      Expression<bool> Function($$TripsTableFilterComposer f) f) {
    final $$TripsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.trips,
        getReferencedColumn: (t) => t.vehicleId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TripsTableFilterComposer(
              $db: $db,
              $table: $db.trips,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> gpsPointsRefs(
      Expression<bool> Function($$GpsPointsTableFilterComposer f) f) {
    final $$GpsPointsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.gpsPoints,
        getReferencedColumn: (t) => t.vehicleId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$GpsPointsTableFilterComposer(
              $db: $db,
              $table: $db.gpsPoints,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> maintenanceRecordsRefs(
      Expression<bool> Function($$MaintenanceRecordsTableFilterComposer f) f) {
    final $$MaintenanceRecordsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.maintenanceRecords,
        getReferencedColumn: (t) => t.vehicleId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MaintenanceRecordsTableFilterComposer(
              $db: $db,
              $table: $db.maintenanceRecords,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$VehiclesTableOrderingComposer
    extends Composer<_$AppDatabase, $VehiclesTable> {
  $$VehiclesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get type => $composableBuilder(
      column: $table.type, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get manufacturer => $composableBuilder(
      column: $table.manufacturer,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get model => $composableBuilder(
      column: $table.model, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get year => $composableBuilder(
      column: $table.year, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get engine => $composableBuilder(
      column: $table.engine, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get fuelType => $composableBuilder(
      column: $table.fuelType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get tankCapacityLitres => $composableBuilder(
      column: $table.tankCapacityLitres,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get referenceConsumption => $composableBuilder(
      column: $table.referenceConsumption,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get seatingCapacity => $composableBuilder(
      column: $table.seatingCapacity,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get payloadCapacityKg => $composableBuilder(
      column: $table.payloadCapacityKg,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isActive => $composableBuilder(
      column: $table.isActive, builder: (column) => ColumnOrderings(column));
}

class $$VehiclesTableAnnotationComposer
    extends Composer<_$AppDatabase, $VehiclesTable> {
  $$VehiclesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get manufacturer => $composableBuilder(
      column: $table.manufacturer, builder: (column) => column);

  GeneratedColumn<String> get model =>
      $composableBuilder(column: $table.model, builder: (column) => column);

  GeneratedColumn<int> get year =>
      $composableBuilder(column: $table.year, builder: (column) => column);

  GeneratedColumn<String> get engine =>
      $composableBuilder(column: $table.engine, builder: (column) => column);

  GeneratedColumn<String> get fuelType =>
      $composableBuilder(column: $table.fuelType, builder: (column) => column);

  GeneratedColumn<double> get tankCapacityLitres => $composableBuilder(
      column: $table.tankCapacityLitres, builder: (column) => column);

  GeneratedColumn<double> get referenceConsumption => $composableBuilder(
      column: $table.referenceConsumption, builder: (column) => column);

  GeneratedColumn<int> get seatingCapacity => $composableBuilder(
      column: $table.seatingCapacity, builder: (column) => column);

  GeneratedColumn<double> get payloadCapacityKg => $composableBuilder(
      column: $table.payloadCapacityKg, builder: (column) => column);

  GeneratedColumn<bool> get isActive =>
      $composableBuilder(column: $table.isActive, builder: (column) => column);

  Expression<T> fuelRecordsRefs<T extends Object>(
      Expression<T> Function($$FuelRecordsTableAnnotationComposer a) f) {
    final $$FuelRecordsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.fuelRecords,
        getReferencedColumn: (t) => t.vehicleId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$FuelRecordsTableAnnotationComposer(
              $db: $db,
              $table: $db.fuelRecords,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> tripsRefs<T extends Object>(
      Expression<T> Function($$TripsTableAnnotationComposer a) f) {
    final $$TripsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.trips,
        getReferencedColumn: (t) => t.vehicleId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TripsTableAnnotationComposer(
              $db: $db,
              $table: $db.trips,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> gpsPointsRefs<T extends Object>(
      Expression<T> Function($$GpsPointsTableAnnotationComposer a) f) {
    final $$GpsPointsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.gpsPoints,
        getReferencedColumn: (t) => t.vehicleId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$GpsPointsTableAnnotationComposer(
              $db: $db,
              $table: $db.gpsPoints,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> maintenanceRecordsRefs<T extends Object>(
      Expression<T> Function($$MaintenanceRecordsTableAnnotationComposer a) f) {
    final $$MaintenanceRecordsTableAnnotationComposer composer =
        $composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.id,
            referencedTable: $db.maintenanceRecords,
            getReferencedColumn: (t) => t.vehicleId,
            builder: (joinBuilder,
                    {$addJoinBuilderToRootComposer,
                    $removeJoinBuilderFromRootComposer}) =>
                $$MaintenanceRecordsTableAnnotationComposer(
                  $db: $db,
                  $table: $db.maintenanceRecords,
                  $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                  joinBuilder: joinBuilder,
                  $removeJoinBuilderFromRootComposer:
                      $removeJoinBuilderFromRootComposer,
                ));
    return f(composer);
  }
}

class $$VehiclesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $VehiclesTable,
    Vehicle,
    $$VehiclesTableFilterComposer,
    $$VehiclesTableOrderingComposer,
    $$VehiclesTableAnnotationComposer,
    $$VehiclesTableCreateCompanionBuilder,
    $$VehiclesTableUpdateCompanionBuilder,
    (Vehicle, $$VehiclesTableReferences),
    Vehicle,
    PrefetchHooks Function(
        {bool fuelRecordsRefs,
        bool tripsRefs,
        bool gpsPointsRefs,
        bool maintenanceRecordsRefs})> {
  $$VehiclesTableTableManager(_$AppDatabase db, $VehiclesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$VehiclesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$VehiclesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$VehiclesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<String> type = const Value.absent(),
            Value<String> manufacturer = const Value.absent(),
            Value<String> model = const Value.absent(),
            Value<int> year = const Value.absent(),
            Value<String> engine = const Value.absent(),
            Value<String> fuelType = const Value.absent(),
            Value<double> tankCapacityLitres = const Value.absent(),
            Value<double> referenceConsumption = const Value.absent(),
            Value<int?> seatingCapacity = const Value.absent(),
            Value<double?> payloadCapacityKg = const Value.absent(),
            Value<bool> isActive = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              VehiclesCompanion(
            id: id,
            name: name,
            type: type,
            manufacturer: manufacturer,
            model: model,
            year: year,
            engine: engine,
            fuelType: fuelType,
            tankCapacityLitres: tankCapacityLitres,
            referenceConsumption: referenceConsumption,
            seatingCapacity: seatingCapacity,
            payloadCapacityKg: payloadCapacityKg,
            isActive: isActive,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String name,
            required String type,
            required String manufacturer,
            required String model,
            required int year,
            required String engine,
            required String fuelType,
            required double tankCapacityLitres,
            required double referenceConsumption,
            Value<int?> seatingCapacity = const Value.absent(),
            Value<double?> payloadCapacityKg = const Value.absent(),
            Value<bool> isActive = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              VehiclesCompanion.insert(
            id: id,
            name: name,
            type: type,
            manufacturer: manufacturer,
            model: model,
            year: year,
            engine: engine,
            fuelType: fuelType,
            tankCapacityLitres: tankCapacityLitres,
            referenceConsumption: referenceConsumption,
            seatingCapacity: seatingCapacity,
            payloadCapacityKg: payloadCapacityKg,
            isActive: isActive,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) =>
                  (e.readTable(table), $$VehiclesTableReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: (
              {fuelRecordsRefs = false,
              tripsRefs = false,
              gpsPointsRefs = false,
              maintenanceRecordsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (fuelRecordsRefs) db.fuelRecords,
                if (tripsRefs) db.trips,
                if (gpsPointsRefs) db.gpsPoints,
                if (maintenanceRecordsRefs) db.maintenanceRecords
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (fuelRecordsRefs)
                    await $_getPrefetchedData(
                        currentTable: table,
                        referencedTable:
                            $$VehiclesTableReferences._fuelRecordsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$VehiclesTableReferences(db, table, p0)
                                .fuelRecordsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.vehicleId == item.id),
                        typedResults: items),
                  if (tripsRefs)
                    await $_getPrefetchedData(
                        currentTable: table,
                        referencedTable:
                            $$VehiclesTableReferences._tripsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$VehiclesTableReferences(db, table, p0).tripsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.vehicleId == item.id),
                        typedResults: items),
                  if (gpsPointsRefs)
                    await $_getPrefetchedData(
                        currentTable: table,
                        referencedTable:
                            $$VehiclesTableReferences._gpsPointsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$VehiclesTableReferences(db, table, p0)
                                .gpsPointsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.vehicleId == item.id),
                        typedResults: items),
                  if (maintenanceRecordsRefs)
                    await $_getPrefetchedData(
                        currentTable: table,
                        referencedTable: $$VehiclesTableReferences
                            ._maintenanceRecordsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$VehiclesTableReferences(db, table, p0)
                                .maintenanceRecordsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.vehicleId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$VehiclesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $VehiclesTable,
    Vehicle,
    $$VehiclesTableFilterComposer,
    $$VehiclesTableOrderingComposer,
    $$VehiclesTableAnnotationComposer,
    $$VehiclesTableCreateCompanionBuilder,
    $$VehiclesTableUpdateCompanionBuilder,
    (Vehicle, $$VehiclesTableReferences),
    Vehicle,
    PrefetchHooks Function(
        {bool fuelRecordsRefs,
        bool tripsRefs,
        bool gpsPointsRefs,
        bool maintenanceRecordsRefs})>;
typedef $$FuelRecordsTableCreateCompanionBuilder = FuelRecordsCompanion
    Function({
  required String id,
  required String vehicleId,
  required double litres,
  required double cost,
  required double odometer,
  required DateTime filledAt,
  Value<int> rowid,
});
typedef $$FuelRecordsTableUpdateCompanionBuilder = FuelRecordsCompanion
    Function({
  Value<String> id,
  Value<String> vehicleId,
  Value<double> litres,
  Value<double> cost,
  Value<double> odometer,
  Value<DateTime> filledAt,
  Value<int> rowid,
});

final class $$FuelRecordsTableReferences
    extends BaseReferences<_$AppDatabase, $FuelRecordsTable, FuelRecord> {
  $$FuelRecordsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $VehiclesTable _vehicleIdTable(_$AppDatabase db) =>
      db.vehicles.createAlias(
          $_aliasNameGenerator(db.fuelRecords.vehicleId, db.vehicles.id));

  $$VehiclesTableProcessedTableManager? get vehicleId {
    if ($_item.vehicleId == null) return null;
    final manager = $$VehiclesTableTableManager($_db, $_db.vehicles)
        .filter((f) => f.id($_item.vehicleId!));
    final item = $_typedResult.readTableOrNull(_vehicleIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$FuelRecordsTableFilterComposer
    extends Composer<_$AppDatabase, $FuelRecordsTable> {
  $$FuelRecordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get litres => $composableBuilder(
      column: $table.litres, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get cost => $composableBuilder(
      column: $table.cost, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get odometer => $composableBuilder(
      column: $table.odometer, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get filledAt => $composableBuilder(
      column: $table.filledAt, builder: (column) => ColumnFilters(column));

  $$VehiclesTableFilterComposer get vehicleId {
    final $$VehiclesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.vehicleId,
        referencedTable: $db.vehicles,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$VehiclesTableFilterComposer(
              $db: $db,
              $table: $db.vehicles,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$FuelRecordsTableOrderingComposer
    extends Composer<_$AppDatabase, $FuelRecordsTable> {
  $$FuelRecordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get litres => $composableBuilder(
      column: $table.litres, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get cost => $composableBuilder(
      column: $table.cost, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get odometer => $composableBuilder(
      column: $table.odometer, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get filledAt => $composableBuilder(
      column: $table.filledAt, builder: (column) => ColumnOrderings(column));

  $$VehiclesTableOrderingComposer get vehicleId {
    final $$VehiclesTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.vehicleId,
        referencedTable: $db.vehicles,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$VehiclesTableOrderingComposer(
              $db: $db,
              $table: $db.vehicles,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$FuelRecordsTableAnnotationComposer
    extends Composer<_$AppDatabase, $FuelRecordsTable> {
  $$FuelRecordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<double> get litres =>
      $composableBuilder(column: $table.litres, builder: (column) => column);

  GeneratedColumn<double> get cost =>
      $composableBuilder(column: $table.cost, builder: (column) => column);

  GeneratedColumn<double> get odometer =>
      $composableBuilder(column: $table.odometer, builder: (column) => column);

  GeneratedColumn<DateTime> get filledAt =>
      $composableBuilder(column: $table.filledAt, builder: (column) => column);

  $$VehiclesTableAnnotationComposer get vehicleId {
    final $$VehiclesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.vehicleId,
        referencedTable: $db.vehicles,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$VehiclesTableAnnotationComposer(
              $db: $db,
              $table: $db.vehicles,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$FuelRecordsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $FuelRecordsTable,
    FuelRecord,
    $$FuelRecordsTableFilterComposer,
    $$FuelRecordsTableOrderingComposer,
    $$FuelRecordsTableAnnotationComposer,
    $$FuelRecordsTableCreateCompanionBuilder,
    $$FuelRecordsTableUpdateCompanionBuilder,
    (FuelRecord, $$FuelRecordsTableReferences),
    FuelRecord,
    PrefetchHooks Function({bool vehicleId})> {
  $$FuelRecordsTableTableManager(_$AppDatabase db, $FuelRecordsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$FuelRecordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$FuelRecordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$FuelRecordsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> vehicleId = const Value.absent(),
            Value<double> litres = const Value.absent(),
            Value<double> cost = const Value.absent(),
            Value<double> odometer = const Value.absent(),
            Value<DateTime> filledAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              FuelRecordsCompanion(
            id: id,
            vehicleId: vehicleId,
            litres: litres,
            cost: cost,
            odometer: odometer,
            filledAt: filledAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String vehicleId,
            required double litres,
            required double cost,
            required double odometer,
            required DateTime filledAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              FuelRecordsCompanion.insert(
            id: id,
            vehicleId: vehicleId,
            litres: litres,
            cost: cost,
            odometer: odometer,
            filledAt: filledAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$FuelRecordsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({vehicleId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (vehicleId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.vehicleId,
                    referencedTable:
                        $$FuelRecordsTableReferences._vehicleIdTable(db),
                    referencedColumn:
                        $$FuelRecordsTableReferences._vehicleIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$FuelRecordsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $FuelRecordsTable,
    FuelRecord,
    $$FuelRecordsTableFilterComposer,
    $$FuelRecordsTableOrderingComposer,
    $$FuelRecordsTableAnnotationComposer,
    $$FuelRecordsTableCreateCompanionBuilder,
    $$FuelRecordsTableUpdateCompanionBuilder,
    (FuelRecord, $$FuelRecordsTableReferences),
    FuelRecord,
    PrefetchHooks Function({bool vehicleId})>;
typedef $$TripsTableCreateCompanionBuilder = TripsCompanion Function({
  required String id,
  required String vehicleId,
  required String startLocation,
  required String destination,
  required DateTime startedAt,
  required DateTime endedAt,
  required double distanceKm,
  Value<int?> startOdometerKm,
  Value<int?> endOdometerKm,
  Value<double?> fuelConsumedLiters,
  Value<double?> fuelPricePerLiter,
  Value<String> notes,
  Value<String?> clientId,
  Value<int> rowid,
});
typedef $$TripsTableUpdateCompanionBuilder = TripsCompanion Function({
  Value<String> id,
  Value<String> vehicleId,
  Value<String> startLocation,
  Value<String> destination,
  Value<DateTime> startedAt,
  Value<DateTime> endedAt,
  Value<double> distanceKm,
  Value<int?> startOdometerKm,
  Value<int?> endOdometerKm,
  Value<double?> fuelConsumedLiters,
  Value<double?> fuelPricePerLiter,
  Value<String> notes,
  Value<String?> clientId,
  Value<int> rowid,
});

final class $$TripsTableReferences
    extends BaseReferences<_$AppDatabase, $TripsTable, Trip> {
  $$TripsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $VehiclesTable _vehicleIdTable(_$AppDatabase db) => db.vehicles
      .createAlias($_aliasNameGenerator(db.trips.vehicleId, db.vehicles.id));

  $$VehiclesTableProcessedTableManager? get vehicleId {
    if ($_item.vehicleId == null) return null;
    final manager = $$VehiclesTableTableManager($_db, $_db.vehicles)
        .filter((f) => f.id($_item.vehicleId!));
    final item = $_typedResult.readTableOrNull(_vehicleIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static MultiTypedResultKey<$GpsPointsTable, List<GpsPointRecord>>
      _gpsPointsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
          db.gpsPoints,
          aliasName: $_aliasNameGenerator(db.trips.id, db.gpsPoints.tripId));

  $$GpsPointsTableProcessedTableManager get gpsPointsRefs {
    final manager = $$GpsPointsTableTableManager($_db, $_db.gpsPoints)
        .filter((f) => f.tripId.id($_item.id));

    final cache = $_typedResult.readTableOrNull(_gpsPointsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$TripsTableFilterComposer extends Composer<_$AppDatabase, $TripsTable> {
  $$TripsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get startLocation => $composableBuilder(
      column: $table.startLocation, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get destination => $composableBuilder(
      column: $table.destination, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
      column: $table.startedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get endedAt => $composableBuilder(
      column: $table.endedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get distanceKm => $composableBuilder(
      column: $table.distanceKm, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get startOdometerKm => $composableBuilder(
      column: $table.startOdometerKm,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get endOdometerKm => $composableBuilder(
      column: $table.endOdometerKm, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get fuelConsumedLiters => $composableBuilder(
      column: $table.fuelConsumedLiters,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get fuelPricePerLiter => $composableBuilder(
      column: $table.fuelPricePerLiter,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get clientId => $composableBuilder(
      column: $table.clientId, builder: (column) => ColumnFilters(column));

  $$VehiclesTableFilterComposer get vehicleId {
    final $$VehiclesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.vehicleId,
        referencedTable: $db.vehicles,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$VehiclesTableFilterComposer(
              $db: $db,
              $table: $db.vehicles,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<bool> gpsPointsRefs(
      Expression<bool> Function($$GpsPointsTableFilterComposer f) f) {
    final $$GpsPointsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.gpsPoints,
        getReferencedColumn: (t) => t.tripId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$GpsPointsTableFilterComposer(
              $db: $db,
              $table: $db.gpsPoints,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$TripsTableOrderingComposer
    extends Composer<_$AppDatabase, $TripsTable> {
  $$TripsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get startLocation => $composableBuilder(
      column: $table.startLocation,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get destination => $composableBuilder(
      column: $table.destination, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
      column: $table.startedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get endedAt => $composableBuilder(
      column: $table.endedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get distanceKm => $composableBuilder(
      column: $table.distanceKm, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get startOdometerKm => $composableBuilder(
      column: $table.startOdometerKm,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get endOdometerKm => $composableBuilder(
      column: $table.endOdometerKm,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get fuelConsumedLiters => $composableBuilder(
      column: $table.fuelConsumedLiters,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get fuelPricePerLiter => $composableBuilder(
      column: $table.fuelPricePerLiter,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get clientId => $composableBuilder(
      column: $table.clientId, builder: (column) => ColumnOrderings(column));

  $$VehiclesTableOrderingComposer get vehicleId {
    final $$VehiclesTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.vehicleId,
        referencedTable: $db.vehicles,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$VehiclesTableOrderingComposer(
              $db: $db,
              $table: $db.vehicles,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$TripsTableAnnotationComposer
    extends Composer<_$AppDatabase, $TripsTable> {
  $$TripsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get startLocation => $composableBuilder(
      column: $table.startLocation, builder: (column) => column);

  GeneratedColumn<String> get destination => $composableBuilder(
      column: $table.destination, builder: (column) => column);

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get endedAt =>
      $composableBuilder(column: $table.endedAt, builder: (column) => column);

  GeneratedColumn<double> get distanceKm => $composableBuilder(
      column: $table.distanceKm, builder: (column) => column);

  GeneratedColumn<int> get startOdometerKm => $composableBuilder(
      column: $table.startOdometerKm, builder: (column) => column);

  GeneratedColumn<int> get endOdometerKm => $composableBuilder(
      column: $table.endOdometerKm, builder: (column) => column);

  GeneratedColumn<double> get fuelConsumedLiters => $composableBuilder(
      column: $table.fuelConsumedLiters, builder: (column) => column);

  GeneratedColumn<double> get fuelPricePerLiter => $composableBuilder(
      column: $table.fuelPricePerLiter, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  GeneratedColumn<String> get clientId =>
      $composableBuilder(column: $table.clientId, builder: (column) => column);

  $$VehiclesTableAnnotationComposer get vehicleId {
    final $$VehiclesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.vehicleId,
        referencedTable: $db.vehicles,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$VehiclesTableAnnotationComposer(
              $db: $db,
              $table: $db.vehicles,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<T> gpsPointsRefs<T extends Object>(
      Expression<T> Function($$GpsPointsTableAnnotationComposer a) f) {
    final $$GpsPointsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.gpsPoints,
        getReferencedColumn: (t) => t.tripId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$GpsPointsTableAnnotationComposer(
              $db: $db,
              $table: $db.gpsPoints,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$TripsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $TripsTable,
    Trip,
    $$TripsTableFilterComposer,
    $$TripsTableOrderingComposer,
    $$TripsTableAnnotationComposer,
    $$TripsTableCreateCompanionBuilder,
    $$TripsTableUpdateCompanionBuilder,
    (Trip, $$TripsTableReferences),
    Trip,
    PrefetchHooks Function({bool vehicleId, bool gpsPointsRefs})> {
  $$TripsTableTableManager(_$AppDatabase db, $TripsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TripsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TripsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TripsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> vehicleId = const Value.absent(),
            Value<String> startLocation = const Value.absent(),
            Value<String> destination = const Value.absent(),
            Value<DateTime> startedAt = const Value.absent(),
            Value<DateTime> endedAt = const Value.absent(),
            Value<double> distanceKm = const Value.absent(),
            Value<int?> startOdometerKm = const Value.absent(),
            Value<int?> endOdometerKm = const Value.absent(),
            Value<double?> fuelConsumedLiters = const Value.absent(),
            Value<double?> fuelPricePerLiter = const Value.absent(),
            Value<String> notes = const Value.absent(),
            Value<String?> clientId = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              TripsCompanion(
            id: id,
            vehicleId: vehicleId,
            startLocation: startLocation,
            destination: destination,
            startedAt: startedAt,
            endedAt: endedAt,
            distanceKm: distanceKm,
            startOdometerKm: startOdometerKm,
            endOdometerKm: endOdometerKm,
            fuelConsumedLiters: fuelConsumedLiters,
            fuelPricePerLiter: fuelPricePerLiter,
            notes: notes,
            clientId: clientId,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String vehicleId,
            required String startLocation,
            required String destination,
            required DateTime startedAt,
            required DateTime endedAt,
            required double distanceKm,
            Value<int?> startOdometerKm = const Value.absent(),
            Value<int?> endOdometerKm = const Value.absent(),
            Value<double?> fuelConsumedLiters = const Value.absent(),
            Value<double?> fuelPricePerLiter = const Value.absent(),
            Value<String> notes = const Value.absent(),
            Value<String?> clientId = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              TripsCompanion.insert(
            id: id,
            vehicleId: vehicleId,
            startLocation: startLocation,
            destination: destination,
            startedAt: startedAt,
            endedAt: endedAt,
            distanceKm: distanceKm,
            startOdometerKm: startOdometerKm,
            endOdometerKm: endOdometerKm,
            fuelConsumedLiters: fuelConsumedLiters,
            fuelPricePerLiter: fuelPricePerLiter,
            notes: notes,
            clientId: clientId,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) =>
                  (e.readTable(table), $$TripsTableReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: ({vehicleId = false, gpsPointsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (gpsPointsRefs) db.gpsPoints],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (vehicleId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.vehicleId,
                    referencedTable: $$TripsTableReferences._vehicleIdTable(db),
                    referencedColumn:
                        $$TripsTableReferences._vehicleIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [
                  if (gpsPointsRefs)
                    await $_getPrefetchedData(
                        currentTable: table,
                        referencedTable:
                            $$TripsTableReferences._gpsPointsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$TripsTableReferences(db, table, p0).gpsPointsRefs,
                        referencedItemsForCurrentItem: (item,
                                referencedItems) =>
                            referencedItems.where((e) => e.tripId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$TripsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $TripsTable,
    Trip,
    $$TripsTableFilterComposer,
    $$TripsTableOrderingComposer,
    $$TripsTableAnnotationComposer,
    $$TripsTableCreateCompanionBuilder,
    $$TripsTableUpdateCompanionBuilder,
    (Trip, $$TripsTableReferences),
    Trip,
    PrefetchHooks Function({bool vehicleId, bool gpsPointsRefs})>;
typedef $$GpsPointsTableCreateCompanionBuilder = GpsPointsCompanion Function({
  required String id,
  required String tripId,
  required String vehicleId,
  required double latitude,
  required double longitude,
  Value<double?> altitude,
  Value<double?> speedKmh,
  Value<double?> heading,
  Value<int?> odometer,
  Value<double?> speedAccuracyKmh,
  Value<double?> horizontalAccuracy,
  required DateTime timestamp,
  required DateTime createdAt,
  Value<DateTime?> syncedAt,
  Value<int> rowid,
});
typedef $$GpsPointsTableUpdateCompanionBuilder = GpsPointsCompanion Function({
  Value<String> id,
  Value<String> tripId,
  Value<String> vehicleId,
  Value<double> latitude,
  Value<double> longitude,
  Value<double?> altitude,
  Value<double?> speedKmh,
  Value<double?> heading,
  Value<int?> odometer,
  Value<double?> speedAccuracyKmh,
  Value<double?> horizontalAccuracy,
  Value<DateTime> timestamp,
  Value<DateTime> createdAt,
  Value<DateTime?> syncedAt,
  Value<int> rowid,
});

final class $$GpsPointsTableReferences
    extends BaseReferences<_$AppDatabase, $GpsPointsTable, GpsPointRecord> {
  $$GpsPointsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $TripsTable _tripIdTable(_$AppDatabase db) => db.trips
      .createAlias($_aliasNameGenerator(db.gpsPoints.tripId, db.trips.id));

  $$TripsTableProcessedTableManager? get tripId {
    if ($_item.tripId == null) return null;
    final manager = $$TripsTableTableManager($_db, $_db.trips)
        .filter((f) => f.id($_item.tripId!));
    final item = $_typedResult.readTableOrNull(_tripIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static $VehiclesTable _vehicleIdTable(_$AppDatabase db) =>
      db.vehicles.createAlias(
          $_aliasNameGenerator(db.gpsPoints.vehicleId, db.vehicles.id));

  $$VehiclesTableProcessedTableManager? get vehicleId {
    if ($_item.vehicleId == null) return null;
    final manager = $$VehiclesTableTableManager($_db, $_db.vehicles)
        .filter((f) => f.id($_item.vehicleId!));
    final item = $_typedResult.readTableOrNull(_vehicleIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$GpsPointsTableFilterComposer
    extends Composer<_$AppDatabase, $GpsPointsTable> {
  $$GpsPointsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get latitude => $composableBuilder(
      column: $table.latitude, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get longitude => $composableBuilder(
      column: $table.longitude, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get altitude => $composableBuilder(
      column: $table.altitude, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get speedKmh => $composableBuilder(
      column: $table.speedKmh, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get heading => $composableBuilder(
      column: $table.heading, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get odometer => $composableBuilder(
      column: $table.odometer, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get speedAccuracyKmh => $composableBuilder(
      column: $table.speedAccuracyKmh,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get horizontalAccuracy => $composableBuilder(
      column: $table.horizontalAccuracy,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get timestamp => $composableBuilder(
      column: $table.timestamp, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get syncedAt => $composableBuilder(
      column: $table.syncedAt, builder: (column) => ColumnFilters(column));

  $$TripsTableFilterComposer get tripId {
    final $$TripsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.tripId,
        referencedTable: $db.trips,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TripsTableFilterComposer(
              $db: $db,
              $table: $db.trips,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$VehiclesTableFilterComposer get vehicleId {
    final $$VehiclesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.vehicleId,
        referencedTable: $db.vehicles,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$VehiclesTableFilterComposer(
              $db: $db,
              $table: $db.vehicles,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$GpsPointsTableOrderingComposer
    extends Composer<_$AppDatabase, $GpsPointsTable> {
  $$GpsPointsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get latitude => $composableBuilder(
      column: $table.latitude, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get longitude => $composableBuilder(
      column: $table.longitude, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get altitude => $composableBuilder(
      column: $table.altitude, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get speedKmh => $composableBuilder(
      column: $table.speedKmh, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get heading => $composableBuilder(
      column: $table.heading, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get odometer => $composableBuilder(
      column: $table.odometer, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get speedAccuracyKmh => $composableBuilder(
      column: $table.speedAccuracyKmh,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get horizontalAccuracy => $composableBuilder(
      column: $table.horizontalAccuracy,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get timestamp => $composableBuilder(
      column: $table.timestamp, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get syncedAt => $composableBuilder(
      column: $table.syncedAt, builder: (column) => ColumnOrderings(column));

  $$TripsTableOrderingComposer get tripId {
    final $$TripsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.tripId,
        referencedTable: $db.trips,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TripsTableOrderingComposer(
              $db: $db,
              $table: $db.trips,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$VehiclesTableOrderingComposer get vehicleId {
    final $$VehiclesTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.vehicleId,
        referencedTable: $db.vehicles,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$VehiclesTableOrderingComposer(
              $db: $db,
              $table: $db.vehicles,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$GpsPointsTableAnnotationComposer
    extends Composer<_$AppDatabase, $GpsPointsTable> {
  $$GpsPointsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<double> get latitude =>
      $composableBuilder(column: $table.latitude, builder: (column) => column);

  GeneratedColumn<double> get longitude =>
      $composableBuilder(column: $table.longitude, builder: (column) => column);

  GeneratedColumn<double> get altitude =>
      $composableBuilder(column: $table.altitude, builder: (column) => column);

  GeneratedColumn<double> get speedKmh =>
      $composableBuilder(column: $table.speedKmh, builder: (column) => column);

  GeneratedColumn<double> get heading =>
      $composableBuilder(column: $table.heading, builder: (column) => column);

  GeneratedColumn<int> get odometer =>
      $composableBuilder(column: $table.odometer, builder: (column) => column);

  GeneratedColumn<double> get speedAccuracyKmh => $composableBuilder(
      column: $table.speedAccuracyKmh, builder: (column) => column);

  GeneratedColumn<double> get horizontalAccuracy => $composableBuilder(
      column: $table.horizontalAccuracy, builder: (column) => column);

  GeneratedColumn<DateTime> get timestamp =>
      $composableBuilder(column: $table.timestamp, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get syncedAt =>
      $composableBuilder(column: $table.syncedAt, builder: (column) => column);

  $$TripsTableAnnotationComposer get tripId {
    final $$TripsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.tripId,
        referencedTable: $db.trips,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$TripsTableAnnotationComposer(
              $db: $db,
              $table: $db.trips,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$VehiclesTableAnnotationComposer get vehicleId {
    final $$VehiclesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.vehicleId,
        referencedTable: $db.vehicles,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$VehiclesTableAnnotationComposer(
              $db: $db,
              $table: $db.vehicles,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$GpsPointsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $GpsPointsTable,
    GpsPointRecord,
    $$GpsPointsTableFilterComposer,
    $$GpsPointsTableOrderingComposer,
    $$GpsPointsTableAnnotationComposer,
    $$GpsPointsTableCreateCompanionBuilder,
    $$GpsPointsTableUpdateCompanionBuilder,
    (GpsPointRecord, $$GpsPointsTableReferences),
    GpsPointRecord,
    PrefetchHooks Function({bool tripId, bool vehicleId})> {
  $$GpsPointsTableTableManager(_$AppDatabase db, $GpsPointsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$GpsPointsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$GpsPointsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$GpsPointsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> tripId = const Value.absent(),
            Value<String> vehicleId = const Value.absent(),
            Value<double> latitude = const Value.absent(),
            Value<double> longitude = const Value.absent(),
            Value<double?> altitude = const Value.absent(),
            Value<double?> speedKmh = const Value.absent(),
            Value<double?> heading = const Value.absent(),
            Value<int?> odometer = const Value.absent(),
            Value<double?> speedAccuracyKmh = const Value.absent(),
            Value<double?> horizontalAccuracy = const Value.absent(),
            Value<DateTime> timestamp = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime?> syncedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              GpsPointsCompanion(
            id: id,
            tripId: tripId,
            vehicleId: vehicleId,
            latitude: latitude,
            longitude: longitude,
            altitude: altitude,
            speedKmh: speedKmh,
            heading: heading,
            odometer: odometer,
            speedAccuracyKmh: speedAccuracyKmh,
            horizontalAccuracy: horizontalAccuracy,
            timestamp: timestamp,
            createdAt: createdAt,
            syncedAt: syncedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String tripId,
            required String vehicleId,
            required double latitude,
            required double longitude,
            Value<double?> altitude = const Value.absent(),
            Value<double?> speedKmh = const Value.absent(),
            Value<double?> heading = const Value.absent(),
            Value<int?> odometer = const Value.absent(),
            Value<double?> speedAccuracyKmh = const Value.absent(),
            Value<double?> horizontalAccuracy = const Value.absent(),
            required DateTime timestamp,
            required DateTime createdAt,
            Value<DateTime?> syncedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              GpsPointsCompanion.insert(
            id: id,
            tripId: tripId,
            vehicleId: vehicleId,
            latitude: latitude,
            longitude: longitude,
            altitude: altitude,
            speedKmh: speedKmh,
            heading: heading,
            odometer: odometer,
            speedAccuracyKmh: speedAccuracyKmh,
            horizontalAccuracy: horizontalAccuracy,
            timestamp: timestamp,
            createdAt: createdAt,
            syncedAt: syncedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$GpsPointsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({tripId = false, vehicleId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (tripId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.tripId,
                    referencedTable:
                        $$GpsPointsTableReferences._tripIdTable(db),
                    referencedColumn:
                        $$GpsPointsTableReferences._tripIdTable(db).id,
                  ) as T;
                }
                if (vehicleId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.vehicleId,
                    referencedTable:
                        $$GpsPointsTableReferences._vehicleIdTable(db),
                    referencedColumn:
                        $$GpsPointsTableReferences._vehicleIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$GpsPointsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $GpsPointsTable,
    GpsPointRecord,
    $$GpsPointsTableFilterComposer,
    $$GpsPointsTableOrderingComposer,
    $$GpsPointsTableAnnotationComposer,
    $$GpsPointsTableCreateCompanionBuilder,
    $$GpsPointsTableUpdateCompanionBuilder,
    (GpsPointRecord, $$GpsPointsTableReferences),
    GpsPointRecord,
    PrefetchHooks Function({bool tripId, bool vehicleId})>;
typedef $$MaintenanceRecordsTableCreateCompanionBuilder
    = MaintenanceRecordsCompanion Function({
  required String id,
  required String vehicleId,
  required String serviceType,
  required DateTime serviceDate,
  required int odometerKm,
  required double cost,
  required String partsReplaced,
  required String technician,
  required String serviceCenter,
  required String notes,
  Value<int> rowid,
});
typedef $$MaintenanceRecordsTableUpdateCompanionBuilder
    = MaintenanceRecordsCompanion Function({
  Value<String> id,
  Value<String> vehicleId,
  Value<String> serviceType,
  Value<DateTime> serviceDate,
  Value<int> odometerKm,
  Value<double> cost,
  Value<String> partsReplaced,
  Value<String> technician,
  Value<String> serviceCenter,
  Value<String> notes,
  Value<int> rowid,
});

final class $$MaintenanceRecordsTableReferences extends BaseReferences<
    _$AppDatabase, $MaintenanceRecordsTable, MaintenanceRecord> {
  $$MaintenanceRecordsTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $VehiclesTable _vehicleIdTable(_$AppDatabase db) =>
      db.vehicles.createAlias($_aliasNameGenerator(
          db.maintenanceRecords.vehicleId, db.vehicles.id));

  $$VehiclesTableProcessedTableManager? get vehicleId {
    if ($_item.vehicleId == null) return null;
    final manager = $$VehiclesTableTableManager($_db, $_db.vehicles)
        .filter((f) => f.id($_item.vehicleId!));
    final item = $_typedResult.readTableOrNull(_vehicleIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$MaintenanceRecordsTableFilterComposer
    extends Composer<_$AppDatabase, $MaintenanceRecordsTable> {
  $$MaintenanceRecordsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get serviceType => $composableBuilder(
      column: $table.serviceType, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get serviceDate => $composableBuilder(
      column: $table.serviceDate, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get odometerKm => $composableBuilder(
      column: $table.odometerKm, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get cost => $composableBuilder(
      column: $table.cost, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get partsReplaced => $composableBuilder(
      column: $table.partsReplaced, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get technician => $composableBuilder(
      column: $table.technician, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get serviceCenter => $composableBuilder(
      column: $table.serviceCenter, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnFilters(column));

  $$VehiclesTableFilterComposer get vehicleId {
    final $$VehiclesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.vehicleId,
        referencedTable: $db.vehicles,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$VehiclesTableFilterComposer(
              $db: $db,
              $table: $db.vehicles,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$MaintenanceRecordsTableOrderingComposer
    extends Composer<_$AppDatabase, $MaintenanceRecordsTable> {
  $$MaintenanceRecordsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get serviceType => $composableBuilder(
      column: $table.serviceType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get serviceDate => $composableBuilder(
      column: $table.serviceDate, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get odometerKm => $composableBuilder(
      column: $table.odometerKm, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get cost => $composableBuilder(
      column: $table.cost, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get partsReplaced => $composableBuilder(
      column: $table.partsReplaced,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get technician => $composableBuilder(
      column: $table.technician, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get serviceCenter => $composableBuilder(
      column: $table.serviceCenter,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get notes => $composableBuilder(
      column: $table.notes, builder: (column) => ColumnOrderings(column));

  $$VehiclesTableOrderingComposer get vehicleId {
    final $$VehiclesTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.vehicleId,
        referencedTable: $db.vehicles,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$VehiclesTableOrderingComposer(
              $db: $db,
              $table: $db.vehicles,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$MaintenanceRecordsTableAnnotationComposer
    extends Composer<_$AppDatabase, $MaintenanceRecordsTable> {
  $$MaintenanceRecordsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get serviceType => $composableBuilder(
      column: $table.serviceType, builder: (column) => column);

  GeneratedColumn<DateTime> get serviceDate => $composableBuilder(
      column: $table.serviceDate, builder: (column) => column);

  GeneratedColumn<int> get odometerKm => $composableBuilder(
      column: $table.odometerKm, builder: (column) => column);

  GeneratedColumn<double> get cost =>
      $composableBuilder(column: $table.cost, builder: (column) => column);

  GeneratedColumn<String> get partsReplaced => $composableBuilder(
      column: $table.partsReplaced, builder: (column) => column);

  GeneratedColumn<String> get technician => $composableBuilder(
      column: $table.technician, builder: (column) => column);

  GeneratedColumn<String> get serviceCenter => $composableBuilder(
      column: $table.serviceCenter, builder: (column) => column);

  GeneratedColumn<String> get notes =>
      $composableBuilder(column: $table.notes, builder: (column) => column);

  $$VehiclesTableAnnotationComposer get vehicleId {
    final $$VehiclesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.vehicleId,
        referencedTable: $db.vehicles,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$VehiclesTableAnnotationComposer(
              $db: $db,
              $table: $db.vehicles,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$MaintenanceRecordsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $MaintenanceRecordsTable,
    MaintenanceRecord,
    $$MaintenanceRecordsTableFilterComposer,
    $$MaintenanceRecordsTableOrderingComposer,
    $$MaintenanceRecordsTableAnnotationComposer,
    $$MaintenanceRecordsTableCreateCompanionBuilder,
    $$MaintenanceRecordsTableUpdateCompanionBuilder,
    (MaintenanceRecord, $$MaintenanceRecordsTableReferences),
    MaintenanceRecord,
    PrefetchHooks Function({bool vehicleId})> {
  $$MaintenanceRecordsTableTableManager(
      _$AppDatabase db, $MaintenanceRecordsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MaintenanceRecordsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MaintenanceRecordsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MaintenanceRecordsTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> vehicleId = const Value.absent(),
            Value<String> serviceType = const Value.absent(),
            Value<DateTime> serviceDate = const Value.absent(),
            Value<int> odometerKm = const Value.absent(),
            Value<double> cost = const Value.absent(),
            Value<String> partsReplaced = const Value.absent(),
            Value<String> technician = const Value.absent(),
            Value<String> serviceCenter = const Value.absent(),
            Value<String> notes = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MaintenanceRecordsCompanion(
            id: id,
            vehicleId: vehicleId,
            serviceType: serviceType,
            serviceDate: serviceDate,
            odometerKm: odometerKm,
            cost: cost,
            partsReplaced: partsReplaced,
            technician: technician,
            serviceCenter: serviceCenter,
            notes: notes,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String vehicleId,
            required String serviceType,
            required DateTime serviceDate,
            required int odometerKm,
            required double cost,
            required String partsReplaced,
            required String technician,
            required String serviceCenter,
            required String notes,
            Value<int> rowid = const Value.absent(),
          }) =>
              MaintenanceRecordsCompanion.insert(
            id: id,
            vehicleId: vehicleId,
            serviceType: serviceType,
            serviceDate: serviceDate,
            odometerKm: odometerKm,
            cost: cost,
            partsReplaced: partsReplaced,
            technician: technician,
            serviceCenter: serviceCenter,
            notes: notes,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$MaintenanceRecordsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({vehicleId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (vehicleId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.vehicleId,
                    referencedTable:
                        $$MaintenanceRecordsTableReferences._vehicleIdTable(db),
                    referencedColumn: $$MaintenanceRecordsTableReferences
                        ._vehicleIdTable(db)
                        .id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$MaintenanceRecordsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $MaintenanceRecordsTable,
    MaintenanceRecord,
    $$MaintenanceRecordsTableFilterComposer,
    $$MaintenanceRecordsTableOrderingComposer,
    $$MaintenanceRecordsTableAnnotationComposer,
    $$MaintenanceRecordsTableCreateCompanionBuilder,
    $$MaintenanceRecordsTableUpdateCompanionBuilder,
    (MaintenanceRecord, $$MaintenanceRecordsTableReferences),
    MaintenanceRecord,
    PrefetchHooks Function({bool vehicleId})>;
typedef $$SyncQueueTableCreateCompanionBuilder = SyncQueueCompanion Function({
  Value<int> id,
  required String targetTable,
  required String recordId,
  required String operation,
  required String payload,
  required DateTime createdAt,
});
typedef $$SyncQueueTableUpdateCompanionBuilder = SyncQueueCompanion Function({
  Value<int> id,
  Value<String> targetTable,
  Value<String> recordId,
  Value<String> operation,
  Value<String> payload,
  Value<DateTime> createdAt,
});

class $$SyncQueueTableFilterComposer
    extends Composer<_$AppDatabase, $SyncQueueTable> {
  $$SyncQueueTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get targetTable => $composableBuilder(
      column: $table.targetTable, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get recordId => $composableBuilder(
      column: $table.recordId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get operation => $composableBuilder(
      column: $table.operation, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get payload => $composableBuilder(
      column: $table.payload, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));
}

class $$SyncQueueTableOrderingComposer
    extends Composer<_$AppDatabase, $SyncQueueTable> {
  $$SyncQueueTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get targetTable => $composableBuilder(
      column: $table.targetTable, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get recordId => $composableBuilder(
      column: $table.recordId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get operation => $composableBuilder(
      column: $table.operation, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get payload => $composableBuilder(
      column: $table.payload, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$SyncQueueTableAnnotationComposer
    extends Composer<_$AppDatabase, $SyncQueueTable> {
  $$SyncQueueTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get targetTable => $composableBuilder(
      column: $table.targetTable, builder: (column) => column);

  GeneratedColumn<String> get recordId =>
      $composableBuilder(column: $table.recordId, builder: (column) => column);

  GeneratedColumn<String> get operation =>
      $composableBuilder(column: $table.operation, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$SyncQueueTableTableManager extends RootTableManager<
    _$AppDatabase,
    $SyncQueueTable,
    SyncQueueData,
    $$SyncQueueTableFilterComposer,
    $$SyncQueueTableOrderingComposer,
    $$SyncQueueTableAnnotationComposer,
    $$SyncQueueTableCreateCompanionBuilder,
    $$SyncQueueTableUpdateCompanionBuilder,
    (
      SyncQueueData,
      BaseReferences<_$AppDatabase, $SyncQueueTable, SyncQueueData>
    ),
    SyncQueueData,
    PrefetchHooks Function()> {
  $$SyncQueueTableTableManager(_$AppDatabase db, $SyncQueueTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$SyncQueueTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$SyncQueueTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$SyncQueueTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> targetTable = const Value.absent(),
            Value<String> recordId = const Value.absent(),
            Value<String> operation = const Value.absent(),
            Value<String> payload = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
          }) =>
              SyncQueueCompanion(
            id: id,
            targetTable: targetTable,
            recordId: recordId,
            operation: operation,
            payload: payload,
            createdAt: createdAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String targetTable,
            required String recordId,
            required String operation,
            required String payload,
            required DateTime createdAt,
          }) =>
              SyncQueueCompanion.insert(
            id: id,
            targetTable: targetTable,
            recordId: recordId,
            operation: operation,
            payload: payload,
            createdAt: createdAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$SyncQueueTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $SyncQueueTable,
    SyncQueueData,
    $$SyncQueueTableFilterComposer,
    $$SyncQueueTableOrderingComposer,
    $$SyncQueueTableAnnotationComposer,
    $$SyncQueueTableCreateCompanionBuilder,
    $$SyncQueueTableUpdateCompanionBuilder,
    (
      SyncQueueData,
      BaseReferences<_$AppDatabase, $SyncQueueTable, SyncQueueData>
    ),
    SyncQueueData,
    PrefetchHooks Function()>;
typedef $$MapCategoriesTableCreateCompanionBuilder = MapCategoriesCompanion
    Function({
  required String id,
  required String name,
  required String icon,
  required String color,
  Value<String> attributeSchema,
  Value<bool> isActive,
  Value<int> sortOrder,
  Value<int> rowid,
});
typedef $$MapCategoriesTableUpdateCompanionBuilder = MapCategoriesCompanion
    Function({
  Value<String> id,
  Value<String> name,
  Value<String> icon,
  Value<String> color,
  Value<String> attributeSchema,
  Value<bool> isActive,
  Value<int> sortOrder,
  Value<int> rowid,
});

final class $$MapCategoriesTableReferences
    extends BaseReferences<_$AppDatabase, $MapCategoriesTable, MapCategoryRow> {
  $$MapCategoriesTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$MapSpecializationsTable,
      List<MapSpecializationRow>> _mapSpecializationsRefsTable(
          _$AppDatabase db) =>
      MultiTypedResultKey.fromTable(db.mapSpecializations,
          aliasName: $_aliasNameGenerator(
              db.mapCategories.id, db.mapSpecializations.categoryId));

  $$MapSpecializationsTableProcessedTableManager get mapSpecializationsRefs {
    final manager =
        $$MapSpecializationsTableTableManager($_db, $_db.mapSpecializations)
            .filter((f) => f.categoryId.id($_item.id));

    final cache =
        $_typedResult.readTableOrNull(_mapSpecializationsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$MapPlacesTable, List<MapPlaceRow>>
      _mapPlacesRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.mapPlaces,
              aliasName: $_aliasNameGenerator(
                  db.mapCategories.id, db.mapPlaces.categoryId));

  $$MapPlacesTableProcessedTableManager get mapPlacesRefs {
    final manager = $$MapPlacesTableTableManager($_db, $_db.mapPlaces)
        .filter((f) => f.categoryId.id($_item.id));

    final cache = $_typedResult.readTableOrNull(_mapPlacesRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$MapCategoriesTableFilterComposer
    extends Composer<_$AppDatabase, $MapCategoriesTable> {
  $$MapCategoriesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get icon => $composableBuilder(
      column: $table.icon, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get color => $composableBuilder(
      column: $table.color, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get attributeSchema => $composableBuilder(
      column: $table.attributeSchema,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isActive => $composableBuilder(
      column: $table.isActive, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get sortOrder => $composableBuilder(
      column: $table.sortOrder, builder: (column) => ColumnFilters(column));

  Expression<bool> mapSpecializationsRefs(
      Expression<bool> Function($$MapSpecializationsTableFilterComposer f) f) {
    final $$MapSpecializationsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.mapSpecializations,
        getReferencedColumn: (t) => t.categoryId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapSpecializationsTableFilterComposer(
              $db: $db,
              $table: $db.mapSpecializations,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> mapPlacesRefs(
      Expression<bool> Function($$MapPlacesTableFilterComposer f) f) {
    final $$MapPlacesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.mapPlaces,
        getReferencedColumn: (t) => t.categoryId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapPlacesTableFilterComposer(
              $db: $db,
              $table: $db.mapPlaces,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$MapCategoriesTableOrderingComposer
    extends Composer<_$AppDatabase, $MapCategoriesTable> {
  $$MapCategoriesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get icon => $composableBuilder(
      column: $table.icon, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get color => $composableBuilder(
      column: $table.color, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get attributeSchema => $composableBuilder(
      column: $table.attributeSchema,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isActive => $composableBuilder(
      column: $table.isActive, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get sortOrder => $composableBuilder(
      column: $table.sortOrder, builder: (column) => ColumnOrderings(column));
}

class $$MapCategoriesTableAnnotationComposer
    extends Composer<_$AppDatabase, $MapCategoriesTable> {
  $$MapCategoriesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get icon =>
      $composableBuilder(column: $table.icon, builder: (column) => column);

  GeneratedColumn<String> get color =>
      $composableBuilder(column: $table.color, builder: (column) => column);

  GeneratedColumn<String> get attributeSchema => $composableBuilder(
      column: $table.attributeSchema, builder: (column) => column);

  GeneratedColumn<bool> get isActive =>
      $composableBuilder(column: $table.isActive, builder: (column) => column);

  GeneratedColumn<int> get sortOrder =>
      $composableBuilder(column: $table.sortOrder, builder: (column) => column);

  Expression<T> mapSpecializationsRefs<T extends Object>(
      Expression<T> Function($$MapSpecializationsTableAnnotationComposer a) f) {
    final $$MapSpecializationsTableAnnotationComposer composer =
        $composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.id,
            referencedTable: $db.mapSpecializations,
            getReferencedColumn: (t) => t.categoryId,
            builder: (joinBuilder,
                    {$addJoinBuilderToRootComposer,
                    $removeJoinBuilderFromRootComposer}) =>
                $$MapSpecializationsTableAnnotationComposer(
                  $db: $db,
                  $table: $db.mapSpecializations,
                  $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                  joinBuilder: joinBuilder,
                  $removeJoinBuilderFromRootComposer:
                      $removeJoinBuilderFromRootComposer,
                ));
    return f(composer);
  }

  Expression<T> mapPlacesRefs<T extends Object>(
      Expression<T> Function($$MapPlacesTableAnnotationComposer a) f) {
    final $$MapPlacesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.mapPlaces,
        getReferencedColumn: (t) => t.categoryId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapPlacesTableAnnotationComposer(
              $db: $db,
              $table: $db.mapPlaces,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$MapCategoriesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $MapCategoriesTable,
    MapCategoryRow,
    $$MapCategoriesTableFilterComposer,
    $$MapCategoriesTableOrderingComposer,
    $$MapCategoriesTableAnnotationComposer,
    $$MapCategoriesTableCreateCompanionBuilder,
    $$MapCategoriesTableUpdateCompanionBuilder,
    (MapCategoryRow, $$MapCategoriesTableReferences),
    MapCategoryRow,
    PrefetchHooks Function({bool mapSpecializationsRefs, bool mapPlacesRefs})> {
  $$MapCategoriesTableTableManager(_$AppDatabase db, $MapCategoriesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MapCategoriesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MapCategoriesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MapCategoriesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<String> icon = const Value.absent(),
            Value<String> color = const Value.absent(),
            Value<String> attributeSchema = const Value.absent(),
            Value<bool> isActive = const Value.absent(),
            Value<int> sortOrder = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MapCategoriesCompanion(
            id: id,
            name: name,
            icon: icon,
            color: color,
            attributeSchema: attributeSchema,
            isActive: isActive,
            sortOrder: sortOrder,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String name,
            required String icon,
            required String color,
            Value<String> attributeSchema = const Value.absent(),
            Value<bool> isActive = const Value.absent(),
            Value<int> sortOrder = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MapCategoriesCompanion.insert(
            id: id,
            name: name,
            icon: icon,
            color: color,
            attributeSchema: attributeSchema,
            isActive: isActive,
            sortOrder: sortOrder,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$MapCategoriesTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: (
              {mapSpecializationsRefs = false, mapPlacesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (mapSpecializationsRefs) db.mapSpecializations,
                if (mapPlacesRefs) db.mapPlaces
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (mapSpecializationsRefs)
                    await $_getPrefetchedData(
                        currentTable: table,
                        referencedTable: $$MapCategoriesTableReferences
                            ._mapSpecializationsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$MapCategoriesTableReferences(db, table, p0)
                                .mapSpecializationsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.categoryId == item.id),
                        typedResults: items),
                  if (mapPlacesRefs)
                    await $_getPrefetchedData(
                        currentTable: table,
                        referencedTable: $$MapCategoriesTableReferences
                            ._mapPlacesRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$MapCategoriesTableReferences(db, table, p0)
                                .mapPlacesRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.categoryId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$MapCategoriesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $MapCategoriesTable,
    MapCategoryRow,
    $$MapCategoriesTableFilterComposer,
    $$MapCategoriesTableOrderingComposer,
    $$MapCategoriesTableAnnotationComposer,
    $$MapCategoriesTableCreateCompanionBuilder,
    $$MapCategoriesTableUpdateCompanionBuilder,
    (MapCategoryRow, $$MapCategoriesTableReferences),
    MapCategoryRow,
    PrefetchHooks Function({bool mapSpecializationsRefs, bool mapPlacesRefs})>;
typedef $$MapSpecializationsTableCreateCompanionBuilder
    = MapSpecializationsCompanion Function({
  required String id,
  required String categoryId,
  required String name,
  Value<String> description,
  Value<bool> isActive,
  Value<int> rowid,
});
typedef $$MapSpecializationsTableUpdateCompanionBuilder
    = MapSpecializationsCompanion Function({
  Value<String> id,
  Value<String> categoryId,
  Value<String> name,
  Value<String> description,
  Value<bool> isActive,
  Value<int> rowid,
});

final class $$MapSpecializationsTableReferences extends BaseReferences<
    _$AppDatabase, $MapSpecializationsTable, MapSpecializationRow> {
  $$MapSpecializationsTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $MapCategoriesTable _categoryIdTable(_$AppDatabase db) =>
      db.mapCategories.createAlias($_aliasNameGenerator(
          db.mapSpecializations.categoryId, db.mapCategories.id));

  $$MapCategoriesTableProcessedTableManager? get categoryId {
    if ($_item.categoryId == null) return null;
    final manager = $$MapCategoriesTableTableManager($_db, $_db.mapCategories)
        .filter((f) => f.id($_item.categoryId!));
    final item = $_typedResult.readTableOrNull(_categoryIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static MultiTypedResultKey<$MapPlaceSpecializationsTable,
      List<MapPlaceSpecializationRow>> _mapPlaceSpecializationsRefsTable(
          _$AppDatabase db) =>
      MultiTypedResultKey.fromTable(db.mapPlaceSpecializations,
          aliasName: $_aliasNameGenerator(db.mapSpecializations.id,
              db.mapPlaceSpecializations.specializationId));

  $$MapPlaceSpecializationsTableProcessedTableManager
      get mapPlaceSpecializationsRefs {
    final manager = $$MapPlaceSpecializationsTableTableManager(
            $_db, $_db.mapPlaceSpecializations)
        .filter((f) => f.specializationId.id($_item.id));

    final cache =
        $_typedResult.readTableOrNull(_mapPlaceSpecializationsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$MapSpecializationsTableFilterComposer
    extends Composer<_$AppDatabase, $MapSpecializationsTable> {
  $$MapSpecializationsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get isActive => $composableBuilder(
      column: $table.isActive, builder: (column) => ColumnFilters(column));

  $$MapCategoriesTableFilterComposer get categoryId {
    final $$MapCategoriesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.categoryId,
        referencedTable: $db.mapCategories,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapCategoriesTableFilterComposer(
              $db: $db,
              $table: $db.mapCategories,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<bool> mapPlaceSpecializationsRefs(
      Expression<bool> Function($$MapPlaceSpecializationsTableFilterComposer f)
          f) {
    final $$MapPlaceSpecializationsTableFilterComposer composer =
        $composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.id,
            referencedTable: $db.mapPlaceSpecializations,
            getReferencedColumn: (t) => t.specializationId,
            builder: (joinBuilder,
                    {$addJoinBuilderToRootComposer,
                    $removeJoinBuilderFromRootComposer}) =>
                $$MapPlaceSpecializationsTableFilterComposer(
                  $db: $db,
                  $table: $db.mapPlaceSpecializations,
                  $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                  joinBuilder: joinBuilder,
                  $removeJoinBuilderFromRootComposer:
                      $removeJoinBuilderFromRootComposer,
                ));
    return f(composer);
  }
}

class $$MapSpecializationsTableOrderingComposer
    extends Composer<_$AppDatabase, $MapSpecializationsTable> {
  $$MapSpecializationsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get isActive => $composableBuilder(
      column: $table.isActive, builder: (column) => ColumnOrderings(column));

  $$MapCategoriesTableOrderingComposer get categoryId {
    final $$MapCategoriesTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.categoryId,
        referencedTable: $db.mapCategories,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapCategoriesTableOrderingComposer(
              $db: $db,
              $table: $db.mapCategories,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$MapSpecializationsTableAnnotationComposer
    extends Composer<_$AppDatabase, $MapSpecializationsTable> {
  $$MapSpecializationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => column);

  GeneratedColumn<bool> get isActive =>
      $composableBuilder(column: $table.isActive, builder: (column) => column);

  $$MapCategoriesTableAnnotationComposer get categoryId {
    final $$MapCategoriesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.categoryId,
        referencedTable: $db.mapCategories,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapCategoriesTableAnnotationComposer(
              $db: $db,
              $table: $db.mapCategories,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<T> mapPlaceSpecializationsRefs<T extends Object>(
      Expression<T> Function($$MapPlaceSpecializationsTableAnnotationComposer a)
          f) {
    final $$MapPlaceSpecializationsTableAnnotationComposer composer =
        $composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.id,
            referencedTable: $db.mapPlaceSpecializations,
            getReferencedColumn: (t) => t.specializationId,
            builder: (joinBuilder,
                    {$addJoinBuilderToRootComposer,
                    $removeJoinBuilderFromRootComposer}) =>
                $$MapPlaceSpecializationsTableAnnotationComposer(
                  $db: $db,
                  $table: $db.mapPlaceSpecializations,
                  $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                  joinBuilder: joinBuilder,
                  $removeJoinBuilderFromRootComposer:
                      $removeJoinBuilderFromRootComposer,
                ));
    return f(composer);
  }
}

class $$MapSpecializationsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $MapSpecializationsTable,
    MapSpecializationRow,
    $$MapSpecializationsTableFilterComposer,
    $$MapSpecializationsTableOrderingComposer,
    $$MapSpecializationsTableAnnotationComposer,
    $$MapSpecializationsTableCreateCompanionBuilder,
    $$MapSpecializationsTableUpdateCompanionBuilder,
    (MapSpecializationRow, $$MapSpecializationsTableReferences),
    MapSpecializationRow,
    PrefetchHooks Function(
        {bool categoryId, bool mapPlaceSpecializationsRefs})> {
  $$MapSpecializationsTableTableManager(
      _$AppDatabase db, $MapSpecializationsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MapSpecializationsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MapSpecializationsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MapSpecializationsTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> categoryId = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<String> description = const Value.absent(),
            Value<bool> isActive = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MapSpecializationsCompanion(
            id: id,
            categoryId: categoryId,
            name: name,
            description: description,
            isActive: isActive,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String categoryId,
            required String name,
            Value<String> description = const Value.absent(),
            Value<bool> isActive = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MapSpecializationsCompanion.insert(
            id: id,
            categoryId: categoryId,
            name: name,
            description: description,
            isActive: isActive,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$MapSpecializationsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: (
              {categoryId = false, mapPlaceSpecializationsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (mapPlaceSpecializationsRefs) db.mapPlaceSpecializations
              ],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (categoryId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.categoryId,
                    referencedTable: $$MapSpecializationsTableReferences
                        ._categoryIdTable(db),
                    referencedColumn: $$MapSpecializationsTableReferences
                        ._categoryIdTable(db)
                        .id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [
                  if (mapPlaceSpecializationsRefs)
                    await $_getPrefetchedData(
                        currentTable: table,
                        referencedTable: $$MapSpecializationsTableReferences
                            ._mapPlaceSpecializationsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$MapSpecializationsTableReferences(db, table, p0)
                                .mapPlaceSpecializationsRefs,
                        referencedItemsForCurrentItem:
                            (item, referencedItems) => referencedItems
                                .where((e) => e.specializationId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$MapSpecializationsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $MapSpecializationsTable,
    MapSpecializationRow,
    $$MapSpecializationsTableFilterComposer,
    $$MapSpecializationsTableOrderingComposer,
    $$MapSpecializationsTableAnnotationComposer,
    $$MapSpecializationsTableCreateCompanionBuilder,
    $$MapSpecializationsTableUpdateCompanionBuilder,
    (MapSpecializationRow, $$MapSpecializationsTableReferences),
    MapSpecializationRow,
    PrefetchHooks Function(
        {bool categoryId, bool mapPlaceSpecializationsRefs})>;
typedef $$MapPlacesTableCreateCompanionBuilder = MapPlacesCompanion Function({
  required String id,
  required String categoryId,
  required String name,
  Value<String> description,
  required double latitude,
  required double longitude,
  Value<String?> addressText,
  Value<String?> phone,
  Value<String?> whatsapp,
  Value<String?> email,
  Value<String> hours,
  Value<String> attributes,
  required String source,
  Value<String?> externalId,
  required String status,
  Value<bool> verified,
  Value<double> ratingAvg,
  Value<int> ratingCount,
  Value<String?> createdBy,
  required DateTime serverUpdatedAt,
  Value<DateTime?> deletedAt,
  Value<String?> geohash,
  Value<double?> distance,
  Value<int> rowid,
});
typedef $$MapPlacesTableUpdateCompanionBuilder = MapPlacesCompanion Function({
  Value<String> id,
  Value<String> categoryId,
  Value<String> name,
  Value<String> description,
  Value<double> latitude,
  Value<double> longitude,
  Value<String?> addressText,
  Value<String?> phone,
  Value<String?> whatsapp,
  Value<String?> email,
  Value<String> hours,
  Value<String> attributes,
  Value<String> source,
  Value<String?> externalId,
  Value<String> status,
  Value<bool> verified,
  Value<double> ratingAvg,
  Value<int> ratingCount,
  Value<String?> createdBy,
  Value<DateTime> serverUpdatedAt,
  Value<DateTime?> deletedAt,
  Value<String?> geohash,
  Value<double?> distance,
  Value<int> rowid,
});

final class $$MapPlacesTableReferences
    extends BaseReferences<_$AppDatabase, $MapPlacesTable, MapPlaceRow> {
  $$MapPlacesTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $MapCategoriesTable _categoryIdTable(_$AppDatabase db) =>
      db.mapCategories.createAlias(
          $_aliasNameGenerator(db.mapPlaces.categoryId, db.mapCategories.id));

  $$MapCategoriesTableProcessedTableManager? get categoryId {
    if ($_item.categoryId == null) return null;
    final manager = $$MapCategoriesTableTableManager($_db, $_db.mapCategories)
        .filter((f) => f.id($_item.categoryId!));
    final item = $_typedResult.readTableOrNull(_categoryIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static MultiTypedResultKey<$MapPlaceSpecializationsTable,
      List<MapPlaceSpecializationRow>> _mapPlaceSpecializationsRefsTable(
          _$AppDatabase db) =>
      MultiTypedResultKey.fromTable(db.mapPlaceSpecializations,
          aliasName: $_aliasNameGenerator(
              db.mapPlaces.id, db.mapPlaceSpecializations.placeId));

  $$MapPlaceSpecializationsTableProcessedTableManager
      get mapPlaceSpecializationsRefs {
    final manager = $$MapPlaceSpecializationsTableTableManager(
            $_db, $_db.mapPlaceSpecializations)
        .filter((f) => f.placeId.id($_item.id));

    final cache =
        $_typedResult.readTableOrNull(_mapPlaceSpecializationsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$MapReviewsTable, List<MapReviewRow>>
      _mapReviewsRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.mapReviews,
              aliasName:
                  $_aliasNameGenerator(db.mapPlaces.id, db.mapReviews.placeId));

  $$MapReviewsTableProcessedTableManager get mapReviewsRefs {
    final manager = $$MapReviewsTableTableManager($_db, $_db.mapReviews)
        .filter((f) => f.placeId.id($_item.id));

    final cache = $_typedResult.readTableOrNull(_mapReviewsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$MapFuelPriceReportsTable,
      List<MapFuelPriceReportRow>> _mapFuelPriceReportsRefsTable(
          _$AppDatabase db) =>
      MultiTypedResultKey.fromTable(db.mapFuelPriceReports,
          aliasName: $_aliasNameGenerator(
              db.mapPlaces.id, db.mapFuelPriceReports.placeId));

  $$MapFuelPriceReportsTableProcessedTableManager get mapFuelPriceReportsRefs {
    final manager =
        $$MapFuelPriceReportsTableTableManager($_db, $_db.mapFuelPriceReports)
            .filter((f) => f.placeId.id($_item.id));

    final cache =
        $_typedResult.readTableOrNull(_mapFuelPriceReportsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }

  static MultiTypedResultKey<$MapPlaceEditProposalsTable,
      List<MapPlaceEditProposalRow>> _mapPlaceEditProposalsRefsTable(
          _$AppDatabase db) =>
      MultiTypedResultKey.fromTable(db.mapPlaceEditProposals,
          aliasName: $_aliasNameGenerator(
              db.mapPlaces.id, db.mapPlaceEditProposals.placeId));

  $$MapPlaceEditProposalsTableProcessedTableManager
      get mapPlaceEditProposalsRefs {
    final manager = $$MapPlaceEditProposalsTableTableManager(
            $_db, $_db.mapPlaceEditProposals)
        .filter((f) => f.placeId.id($_item.id));

    final cache =
        $_typedResult.readTableOrNull(_mapPlaceEditProposalsRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$MapPlacesTableFilterComposer
    extends Composer<_$AppDatabase, $MapPlacesTable> {
  $$MapPlacesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get latitude => $composableBuilder(
      column: $table.latitude, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get longitude => $composableBuilder(
      column: $table.longitude, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get addressText => $composableBuilder(
      column: $table.addressText, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get phone => $composableBuilder(
      column: $table.phone, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get whatsapp => $composableBuilder(
      column: $table.whatsapp, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get email => $composableBuilder(
      column: $table.email, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get hours => $composableBuilder(
      column: $table.hours, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get attributes => $composableBuilder(
      column: $table.attributes, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get source => $composableBuilder(
      column: $table.source, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get externalId => $composableBuilder(
      column: $table.externalId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get verified => $composableBuilder(
      column: $table.verified, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get ratingAvg => $composableBuilder(
      column: $table.ratingAvg, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get ratingCount => $composableBuilder(
      column: $table.ratingCount, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get createdBy => $composableBuilder(
      column: $table.createdBy, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get serverUpdatedAt => $composableBuilder(
      column: $table.serverUpdatedAt,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get deletedAt => $composableBuilder(
      column: $table.deletedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get geohash => $composableBuilder(
      column: $table.geohash, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get distance => $composableBuilder(
      column: $table.distance, builder: (column) => ColumnFilters(column));

  $$MapCategoriesTableFilterComposer get categoryId {
    final $$MapCategoriesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.categoryId,
        referencedTable: $db.mapCategories,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapCategoriesTableFilterComposer(
              $db: $db,
              $table: $db.mapCategories,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<bool> mapPlaceSpecializationsRefs(
      Expression<bool> Function($$MapPlaceSpecializationsTableFilterComposer f)
          f) {
    final $$MapPlaceSpecializationsTableFilterComposer composer =
        $composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.id,
            referencedTable: $db.mapPlaceSpecializations,
            getReferencedColumn: (t) => t.placeId,
            builder: (joinBuilder,
                    {$addJoinBuilderToRootComposer,
                    $removeJoinBuilderFromRootComposer}) =>
                $$MapPlaceSpecializationsTableFilterComposer(
                  $db: $db,
                  $table: $db.mapPlaceSpecializations,
                  $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                  joinBuilder: joinBuilder,
                  $removeJoinBuilderFromRootComposer:
                      $removeJoinBuilderFromRootComposer,
                ));
    return f(composer);
  }

  Expression<bool> mapReviewsRefs(
      Expression<bool> Function($$MapReviewsTableFilterComposer f) f) {
    final $$MapReviewsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.mapReviews,
        getReferencedColumn: (t) => t.placeId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapReviewsTableFilterComposer(
              $db: $db,
              $table: $db.mapReviews,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> mapFuelPriceReportsRefs(
      Expression<bool> Function($$MapFuelPriceReportsTableFilterComposer f) f) {
    final $$MapFuelPriceReportsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.mapFuelPriceReports,
        getReferencedColumn: (t) => t.placeId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapFuelPriceReportsTableFilterComposer(
              $db: $db,
              $table: $db.mapFuelPriceReports,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<bool> mapPlaceEditProposalsRefs(
      Expression<bool> Function($$MapPlaceEditProposalsTableFilterComposer f)
          f) {
    final $$MapPlaceEditProposalsTableFilterComposer composer =
        $composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.id,
            referencedTable: $db.mapPlaceEditProposals,
            getReferencedColumn: (t) => t.placeId,
            builder: (joinBuilder,
                    {$addJoinBuilderToRootComposer,
                    $removeJoinBuilderFromRootComposer}) =>
                $$MapPlaceEditProposalsTableFilterComposer(
                  $db: $db,
                  $table: $db.mapPlaceEditProposals,
                  $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                  joinBuilder: joinBuilder,
                  $removeJoinBuilderFromRootComposer:
                      $removeJoinBuilderFromRootComposer,
                ));
    return f(composer);
  }
}

class $$MapPlacesTableOrderingComposer
    extends Composer<_$AppDatabase, $MapPlacesTable> {
  $$MapPlacesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get latitude => $composableBuilder(
      column: $table.latitude, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get longitude => $composableBuilder(
      column: $table.longitude, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get addressText => $composableBuilder(
      column: $table.addressText, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get phone => $composableBuilder(
      column: $table.phone, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get whatsapp => $composableBuilder(
      column: $table.whatsapp, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get email => $composableBuilder(
      column: $table.email, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get hours => $composableBuilder(
      column: $table.hours, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get attributes => $composableBuilder(
      column: $table.attributes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get source => $composableBuilder(
      column: $table.source, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get externalId => $composableBuilder(
      column: $table.externalId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get verified => $composableBuilder(
      column: $table.verified, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get ratingAvg => $composableBuilder(
      column: $table.ratingAvg, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get ratingCount => $composableBuilder(
      column: $table.ratingCount, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get createdBy => $composableBuilder(
      column: $table.createdBy, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get serverUpdatedAt => $composableBuilder(
      column: $table.serverUpdatedAt,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get deletedAt => $composableBuilder(
      column: $table.deletedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get geohash => $composableBuilder(
      column: $table.geohash, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get distance => $composableBuilder(
      column: $table.distance, builder: (column) => ColumnOrderings(column));

  $$MapCategoriesTableOrderingComposer get categoryId {
    final $$MapCategoriesTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.categoryId,
        referencedTable: $db.mapCategories,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapCategoriesTableOrderingComposer(
              $db: $db,
              $table: $db.mapCategories,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$MapPlacesTableAnnotationComposer
    extends Composer<_$AppDatabase, $MapPlacesTable> {
  $$MapPlacesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get description => $composableBuilder(
      column: $table.description, builder: (column) => column);

  GeneratedColumn<double> get latitude =>
      $composableBuilder(column: $table.latitude, builder: (column) => column);

  GeneratedColumn<double> get longitude =>
      $composableBuilder(column: $table.longitude, builder: (column) => column);

  GeneratedColumn<String> get addressText => $composableBuilder(
      column: $table.addressText, builder: (column) => column);

  GeneratedColumn<String> get phone =>
      $composableBuilder(column: $table.phone, builder: (column) => column);

  GeneratedColumn<String> get whatsapp =>
      $composableBuilder(column: $table.whatsapp, builder: (column) => column);

  GeneratedColumn<String> get email =>
      $composableBuilder(column: $table.email, builder: (column) => column);

  GeneratedColumn<String> get hours =>
      $composableBuilder(column: $table.hours, builder: (column) => column);

  GeneratedColumn<String> get attributes => $composableBuilder(
      column: $table.attributes, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<String> get externalId => $composableBuilder(
      column: $table.externalId, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<bool> get verified =>
      $composableBuilder(column: $table.verified, builder: (column) => column);

  GeneratedColumn<double> get ratingAvg =>
      $composableBuilder(column: $table.ratingAvg, builder: (column) => column);

  GeneratedColumn<int> get ratingCount => $composableBuilder(
      column: $table.ratingCount, builder: (column) => column);

  GeneratedColumn<String> get createdBy =>
      $composableBuilder(column: $table.createdBy, builder: (column) => column);

  GeneratedColumn<DateTime> get serverUpdatedAt => $composableBuilder(
      column: $table.serverUpdatedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get deletedAt =>
      $composableBuilder(column: $table.deletedAt, builder: (column) => column);

  GeneratedColumn<String> get geohash =>
      $composableBuilder(column: $table.geohash, builder: (column) => column);

  GeneratedColumn<double> get distance =>
      $composableBuilder(column: $table.distance, builder: (column) => column);

  $$MapCategoriesTableAnnotationComposer get categoryId {
    final $$MapCategoriesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.categoryId,
        referencedTable: $db.mapCategories,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapCategoriesTableAnnotationComposer(
              $db: $db,
              $table: $db.mapCategories,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<T> mapPlaceSpecializationsRefs<T extends Object>(
      Expression<T> Function($$MapPlaceSpecializationsTableAnnotationComposer a)
          f) {
    final $$MapPlaceSpecializationsTableAnnotationComposer composer =
        $composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.id,
            referencedTable: $db.mapPlaceSpecializations,
            getReferencedColumn: (t) => t.placeId,
            builder: (joinBuilder,
                    {$addJoinBuilderToRootComposer,
                    $removeJoinBuilderFromRootComposer}) =>
                $$MapPlaceSpecializationsTableAnnotationComposer(
                  $db: $db,
                  $table: $db.mapPlaceSpecializations,
                  $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                  joinBuilder: joinBuilder,
                  $removeJoinBuilderFromRootComposer:
                      $removeJoinBuilderFromRootComposer,
                ));
    return f(composer);
  }

  Expression<T> mapReviewsRefs<T extends Object>(
      Expression<T> Function($$MapReviewsTableAnnotationComposer a) f) {
    final $$MapReviewsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.mapReviews,
        getReferencedColumn: (t) => t.placeId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapReviewsTableAnnotationComposer(
              $db: $db,
              $table: $db.mapReviews,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }

  Expression<T> mapFuelPriceReportsRefs<T extends Object>(
      Expression<T> Function($$MapFuelPriceReportsTableAnnotationComposer a)
          f) {
    final $$MapFuelPriceReportsTableAnnotationComposer composer =
        $composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.id,
            referencedTable: $db.mapFuelPriceReports,
            getReferencedColumn: (t) => t.placeId,
            builder: (joinBuilder,
                    {$addJoinBuilderToRootComposer,
                    $removeJoinBuilderFromRootComposer}) =>
                $$MapFuelPriceReportsTableAnnotationComposer(
                  $db: $db,
                  $table: $db.mapFuelPriceReports,
                  $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                  joinBuilder: joinBuilder,
                  $removeJoinBuilderFromRootComposer:
                      $removeJoinBuilderFromRootComposer,
                ));
    return f(composer);
  }

  Expression<T> mapPlaceEditProposalsRefs<T extends Object>(
      Expression<T> Function($$MapPlaceEditProposalsTableAnnotationComposer a)
          f) {
    final $$MapPlaceEditProposalsTableAnnotationComposer composer =
        $composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.id,
            referencedTable: $db.mapPlaceEditProposals,
            getReferencedColumn: (t) => t.placeId,
            builder: (joinBuilder,
                    {$addJoinBuilderToRootComposer,
                    $removeJoinBuilderFromRootComposer}) =>
                $$MapPlaceEditProposalsTableAnnotationComposer(
                  $db: $db,
                  $table: $db.mapPlaceEditProposals,
                  $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                  joinBuilder: joinBuilder,
                  $removeJoinBuilderFromRootComposer:
                      $removeJoinBuilderFromRootComposer,
                ));
    return f(composer);
  }
}

class $$MapPlacesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $MapPlacesTable,
    MapPlaceRow,
    $$MapPlacesTableFilterComposer,
    $$MapPlacesTableOrderingComposer,
    $$MapPlacesTableAnnotationComposer,
    $$MapPlacesTableCreateCompanionBuilder,
    $$MapPlacesTableUpdateCompanionBuilder,
    (MapPlaceRow, $$MapPlacesTableReferences),
    MapPlaceRow,
    PrefetchHooks Function(
        {bool categoryId,
        bool mapPlaceSpecializationsRefs,
        bool mapReviewsRefs,
        bool mapFuelPriceReportsRefs,
        bool mapPlaceEditProposalsRefs})> {
  $$MapPlacesTableTableManager(_$AppDatabase db, $MapPlacesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MapPlacesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MapPlacesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MapPlacesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> categoryId = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<String> description = const Value.absent(),
            Value<double> latitude = const Value.absent(),
            Value<double> longitude = const Value.absent(),
            Value<String?> addressText = const Value.absent(),
            Value<String?> phone = const Value.absent(),
            Value<String?> whatsapp = const Value.absent(),
            Value<String?> email = const Value.absent(),
            Value<String> hours = const Value.absent(),
            Value<String> attributes = const Value.absent(),
            Value<String> source = const Value.absent(),
            Value<String?> externalId = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<bool> verified = const Value.absent(),
            Value<double> ratingAvg = const Value.absent(),
            Value<int> ratingCount = const Value.absent(),
            Value<String?> createdBy = const Value.absent(),
            Value<DateTime> serverUpdatedAt = const Value.absent(),
            Value<DateTime?> deletedAt = const Value.absent(),
            Value<String?> geohash = const Value.absent(),
            Value<double?> distance = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MapPlacesCompanion(
            id: id,
            categoryId: categoryId,
            name: name,
            description: description,
            latitude: latitude,
            longitude: longitude,
            addressText: addressText,
            phone: phone,
            whatsapp: whatsapp,
            email: email,
            hours: hours,
            attributes: attributes,
            source: source,
            externalId: externalId,
            status: status,
            verified: verified,
            ratingAvg: ratingAvg,
            ratingCount: ratingCount,
            createdBy: createdBy,
            serverUpdatedAt: serverUpdatedAt,
            deletedAt: deletedAt,
            geohash: geohash,
            distance: distance,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String categoryId,
            required String name,
            Value<String> description = const Value.absent(),
            required double latitude,
            required double longitude,
            Value<String?> addressText = const Value.absent(),
            Value<String?> phone = const Value.absent(),
            Value<String?> whatsapp = const Value.absent(),
            Value<String?> email = const Value.absent(),
            Value<String> hours = const Value.absent(),
            Value<String> attributes = const Value.absent(),
            required String source,
            Value<String?> externalId = const Value.absent(),
            required String status,
            Value<bool> verified = const Value.absent(),
            Value<double> ratingAvg = const Value.absent(),
            Value<int> ratingCount = const Value.absent(),
            Value<String?> createdBy = const Value.absent(),
            required DateTime serverUpdatedAt,
            Value<DateTime?> deletedAt = const Value.absent(),
            Value<String?> geohash = const Value.absent(),
            Value<double?> distance = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MapPlacesCompanion.insert(
            id: id,
            categoryId: categoryId,
            name: name,
            description: description,
            latitude: latitude,
            longitude: longitude,
            addressText: addressText,
            phone: phone,
            whatsapp: whatsapp,
            email: email,
            hours: hours,
            attributes: attributes,
            source: source,
            externalId: externalId,
            status: status,
            verified: verified,
            ratingAvg: ratingAvg,
            ratingCount: ratingCount,
            createdBy: createdBy,
            serverUpdatedAt: serverUpdatedAt,
            deletedAt: deletedAt,
            geohash: geohash,
            distance: distance,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$MapPlacesTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: (
              {categoryId = false,
              mapPlaceSpecializationsRefs = false,
              mapReviewsRefs = false,
              mapFuelPriceReportsRefs = false,
              mapPlaceEditProposalsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (mapPlaceSpecializationsRefs) db.mapPlaceSpecializations,
                if (mapReviewsRefs) db.mapReviews,
                if (mapFuelPriceReportsRefs) db.mapFuelPriceReports,
                if (mapPlaceEditProposalsRefs) db.mapPlaceEditProposals
              ],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (categoryId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.categoryId,
                    referencedTable:
                        $$MapPlacesTableReferences._categoryIdTable(db),
                    referencedColumn:
                        $$MapPlacesTableReferences._categoryIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [
                  if (mapPlaceSpecializationsRefs)
                    await $_getPrefetchedData(
                        currentTable: table,
                        referencedTable: $$MapPlacesTableReferences
                            ._mapPlaceSpecializationsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$MapPlacesTableReferences(db, table, p0)
                                .mapPlaceSpecializationsRefs,
                        referencedItemsForCurrentItem: (item,
                                referencedItems) =>
                            referencedItems.where((e) => e.placeId == item.id),
                        typedResults: items),
                  if (mapReviewsRefs)
                    await $_getPrefetchedData(
                        currentTable: table,
                        referencedTable:
                            $$MapPlacesTableReferences._mapReviewsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$MapPlacesTableReferences(db, table, p0)
                                .mapReviewsRefs,
                        referencedItemsForCurrentItem: (item,
                                referencedItems) =>
                            referencedItems.where((e) => e.placeId == item.id),
                        typedResults: items),
                  if (mapFuelPriceReportsRefs)
                    await $_getPrefetchedData(
                        currentTable: table,
                        referencedTable: $$MapPlacesTableReferences
                            ._mapFuelPriceReportsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$MapPlacesTableReferences(db, table, p0)
                                .mapFuelPriceReportsRefs,
                        referencedItemsForCurrentItem: (item,
                                referencedItems) =>
                            referencedItems.where((e) => e.placeId == item.id),
                        typedResults: items),
                  if (mapPlaceEditProposalsRefs)
                    await $_getPrefetchedData(
                        currentTable: table,
                        referencedTable: $$MapPlacesTableReferences
                            ._mapPlaceEditProposalsRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$MapPlacesTableReferences(db, table, p0)
                                .mapPlaceEditProposalsRefs,
                        referencedItemsForCurrentItem: (item,
                                referencedItems) =>
                            referencedItems.where((e) => e.placeId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$MapPlacesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $MapPlacesTable,
    MapPlaceRow,
    $$MapPlacesTableFilterComposer,
    $$MapPlacesTableOrderingComposer,
    $$MapPlacesTableAnnotationComposer,
    $$MapPlacesTableCreateCompanionBuilder,
    $$MapPlacesTableUpdateCompanionBuilder,
    (MapPlaceRow, $$MapPlacesTableReferences),
    MapPlaceRow,
    PrefetchHooks Function(
        {bool categoryId,
        bool mapPlaceSpecializationsRefs,
        bool mapReviewsRefs,
        bool mapFuelPriceReportsRefs,
        bool mapPlaceEditProposalsRefs})>;
typedef $$MapPlaceSpecializationsTableCreateCompanionBuilder
    = MapPlaceSpecializationsCompanion Function({
  required String placeId,
  required String specializationId,
  required String specializationCategoryId,
  Value<int> rowid,
});
typedef $$MapPlaceSpecializationsTableUpdateCompanionBuilder
    = MapPlaceSpecializationsCompanion Function({
  Value<String> placeId,
  Value<String> specializationId,
  Value<String> specializationCategoryId,
  Value<int> rowid,
});

final class $$MapPlaceSpecializationsTableReferences extends BaseReferences<
    _$AppDatabase, $MapPlaceSpecializationsTable, MapPlaceSpecializationRow> {
  $$MapPlaceSpecializationsTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $MapPlacesTable _placeIdTable(_$AppDatabase db) =>
      db.mapPlaces.createAlias($_aliasNameGenerator(
          db.mapPlaceSpecializations.placeId, db.mapPlaces.id));

  $$MapPlacesTableProcessedTableManager? get placeId {
    if ($_item.placeId == null) return null;
    final manager = $$MapPlacesTableTableManager($_db, $_db.mapPlaces)
        .filter((f) => f.id($_item.placeId!));
    final item = $_typedResult.readTableOrNull(_placeIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static $MapSpecializationsTable _specializationIdTable(_$AppDatabase db) =>
      db.mapSpecializations.createAlias($_aliasNameGenerator(
          db.mapPlaceSpecializations.specializationId,
          db.mapSpecializations.id));

  $$MapSpecializationsTableProcessedTableManager? get specializationId {
    if ($_item.specializationId == null) return null;
    final manager =
        $$MapSpecializationsTableTableManager($_db, $_db.mapSpecializations)
            .filter((f) => f.id($_item.specializationId!));
    final item = $_typedResult.readTableOrNull(_specializationIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$MapPlaceSpecializationsTableFilterComposer
    extends Composer<_$AppDatabase, $MapPlaceSpecializationsTable> {
  $$MapPlaceSpecializationsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$MapPlacesTableFilterComposer get placeId {
    final $$MapPlacesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.placeId,
        referencedTable: $db.mapPlaces,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapPlacesTableFilterComposer(
              $db: $db,
              $table: $db.mapPlaces,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$MapSpecializationsTableFilterComposer get specializationId {
    final $$MapSpecializationsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.specializationId,
        referencedTable: $db.mapSpecializations,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapSpecializationsTableFilterComposer(
              $db: $db,
              $table: $db.mapSpecializations,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$MapPlaceSpecializationsTableOrderingComposer
    extends Composer<_$AppDatabase, $MapPlaceSpecializationsTable> {
  $$MapPlaceSpecializationsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$MapPlacesTableOrderingComposer get placeId {
    final $$MapPlacesTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.placeId,
        referencedTable: $db.mapPlaces,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapPlacesTableOrderingComposer(
              $db: $db,
              $table: $db.mapPlaces,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$MapSpecializationsTableOrderingComposer get specializationId {
    final $$MapSpecializationsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.specializationId,
        referencedTable: $db.mapSpecializations,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapSpecializationsTableOrderingComposer(
              $db: $db,
              $table: $db.mapSpecializations,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$MapPlaceSpecializationsTableAnnotationComposer
    extends Composer<_$AppDatabase, $MapPlaceSpecializationsTable> {
  $$MapPlaceSpecializationsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  $$MapPlacesTableAnnotationComposer get placeId {
    final $$MapPlacesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.placeId,
        referencedTable: $db.mapPlaces,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapPlacesTableAnnotationComposer(
              $db: $db,
              $table: $db.mapPlaces,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  $$MapSpecializationsTableAnnotationComposer get specializationId {
    final $$MapSpecializationsTableAnnotationComposer composer =
        $composerBuilder(
            composer: this,
            getCurrentColumn: (t) => t.specializationId,
            referencedTable: $db.mapSpecializations,
            getReferencedColumn: (t) => t.id,
            builder: (joinBuilder,
                    {$addJoinBuilderToRootComposer,
                    $removeJoinBuilderFromRootComposer}) =>
                $$MapSpecializationsTableAnnotationComposer(
                  $db: $db,
                  $table: $db.mapSpecializations,
                  $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
                  joinBuilder: joinBuilder,
                  $removeJoinBuilderFromRootComposer:
                      $removeJoinBuilderFromRootComposer,
                ));
    return composer;
  }
}

class $$MapPlaceSpecializationsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $MapPlaceSpecializationsTable,
    MapPlaceSpecializationRow,
    $$MapPlaceSpecializationsTableFilterComposer,
    $$MapPlaceSpecializationsTableOrderingComposer,
    $$MapPlaceSpecializationsTableAnnotationComposer,
    $$MapPlaceSpecializationsTableCreateCompanionBuilder,
    $$MapPlaceSpecializationsTableUpdateCompanionBuilder,
    (MapPlaceSpecializationRow, $$MapPlaceSpecializationsTableReferences),
    MapPlaceSpecializationRow,
    PrefetchHooks Function({bool placeId, bool specializationId})> {
  $$MapPlaceSpecializationsTableTableManager(
      _$AppDatabase db, $MapPlaceSpecializationsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MapPlaceSpecializationsTableFilterComposer(
                  $db: db, $table: table),
          createOrderingComposer: () =>
              $$MapPlaceSpecializationsTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MapPlaceSpecializationsTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> placeId = const Value.absent(),
            Value<String> specializationId = const Value.absent(),
            Value<String> specializationCategoryId = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MapPlaceSpecializationsCompanion(
            placeId: placeId,
            specializationId: specializationId,
            specializationCategoryId: specializationCategoryId,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String placeId,
            required String specializationId,
            required String specializationCategoryId,
            Value<int> rowid = const Value.absent(),
          }) =>
              MapPlaceSpecializationsCompanion.insert(
            placeId: placeId,
            specializationId: specializationId,
            specializationCategoryId: specializationCategoryId,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$MapPlaceSpecializationsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({placeId = false, specializationId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (placeId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.placeId,
                    referencedTable: $$MapPlaceSpecializationsTableReferences
                        ._placeIdTable(db),
                    referencedColumn: $$MapPlaceSpecializationsTableReferences
                        ._placeIdTable(db)
                        .id,
                  ) as T;
                }
                if (specializationId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.specializationId,
                    referencedTable: $$MapPlaceSpecializationsTableReferences
                        ._specializationIdTable(db),
                    referencedColumn: $$MapPlaceSpecializationsTableReferences
                        ._specializationIdTable(db)
                        .id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$MapPlaceSpecializationsTableProcessedTableManager
    = ProcessedTableManager<
        _$AppDatabase,
        $MapPlaceSpecializationsTable,
        MapPlaceSpecializationRow,
        $$MapPlaceSpecializationsTableFilterComposer,
        $$MapPlaceSpecializationsTableOrderingComposer,
        $$MapPlaceSpecializationsTableAnnotationComposer,
        $$MapPlaceSpecializationsTableCreateCompanionBuilder,
        $$MapPlaceSpecializationsTableUpdateCompanionBuilder,
        (MapPlaceSpecializationRow, $$MapPlaceSpecializationsTableReferences),
        MapPlaceSpecializationRow,
        PrefetchHooks Function({bool placeId, bool specializationId})>;
typedef $$MapReviewsTableCreateCompanionBuilder = MapReviewsCompanion Function({
  required String id,
  required String placeId,
  required String userId,
  required int rating,
  Value<String> reviewText,
  Value<bool> visitedVerified,
  required String status,
  required String clientId,
  required DateTime createdAt,
  Value<DateTime?> editedAt,
  required DateTime serverUpdatedAt,
  Value<int> rowid,
});
typedef $$MapReviewsTableUpdateCompanionBuilder = MapReviewsCompanion Function({
  Value<String> id,
  Value<String> placeId,
  Value<String> userId,
  Value<int> rating,
  Value<String> reviewText,
  Value<bool> visitedVerified,
  Value<String> status,
  Value<String> clientId,
  Value<DateTime> createdAt,
  Value<DateTime?> editedAt,
  Value<DateTime> serverUpdatedAt,
  Value<int> rowid,
});

final class $$MapReviewsTableReferences
    extends BaseReferences<_$AppDatabase, $MapReviewsTable, MapReviewRow> {
  $$MapReviewsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $MapPlacesTable _placeIdTable(_$AppDatabase db) =>
      db.mapPlaces.createAlias(
          $_aliasNameGenerator(db.mapReviews.placeId, db.mapPlaces.id));

  $$MapPlacesTableProcessedTableManager? get placeId {
    if ($_item.placeId == null) return null;
    final manager = $$MapPlacesTableTableManager($_db, $_db.mapPlaces)
        .filter((f) => f.id($_item.placeId!));
    final item = $_typedResult.readTableOrNull(_placeIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }

  static MultiTypedResultKey<$MapReviewVotesTable, List<MapReviewVoteRow>>
      _mapReviewVotesRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.mapReviewVotes,
              aliasName: $_aliasNameGenerator(
                  db.mapReviews.id, db.mapReviewVotes.reviewId));

  $$MapReviewVotesTableProcessedTableManager get mapReviewVotesRefs {
    final manager = $$MapReviewVotesTableTableManager($_db, $_db.mapReviewVotes)
        .filter((f) => f.reviewId.id($_item.id));

    final cache = $_typedResult.readTableOrNull(_mapReviewVotesRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$MapReviewsTableFilterComposer
    extends Composer<_$AppDatabase, $MapReviewsTable> {
  $$MapReviewsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get rating => $composableBuilder(
      column: $table.rating, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get reviewText => $composableBuilder(
      column: $table.reviewText, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get visitedVerified => $composableBuilder(
      column: $table.visitedVerified,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get clientId => $composableBuilder(
      column: $table.clientId, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get editedAt => $composableBuilder(
      column: $table.editedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get serverUpdatedAt => $composableBuilder(
      column: $table.serverUpdatedAt,
      builder: (column) => ColumnFilters(column));

  $$MapPlacesTableFilterComposer get placeId {
    final $$MapPlacesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.placeId,
        referencedTable: $db.mapPlaces,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapPlacesTableFilterComposer(
              $db: $db,
              $table: $db.mapPlaces,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<bool> mapReviewVotesRefs(
      Expression<bool> Function($$MapReviewVotesTableFilterComposer f) f) {
    final $$MapReviewVotesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.mapReviewVotes,
        getReferencedColumn: (t) => t.reviewId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapReviewVotesTableFilterComposer(
              $db: $db,
              $table: $db.mapReviewVotes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$MapReviewsTableOrderingComposer
    extends Composer<_$AppDatabase, $MapReviewsTable> {
  $$MapReviewsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get rating => $composableBuilder(
      column: $table.rating, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get reviewText => $composableBuilder(
      column: $table.reviewText, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get visitedVerified => $composableBuilder(
      column: $table.visitedVerified,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get clientId => $composableBuilder(
      column: $table.clientId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get editedAt => $composableBuilder(
      column: $table.editedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get serverUpdatedAt => $composableBuilder(
      column: $table.serverUpdatedAt,
      builder: (column) => ColumnOrderings(column));

  $$MapPlacesTableOrderingComposer get placeId {
    final $$MapPlacesTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.placeId,
        referencedTable: $db.mapPlaces,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapPlacesTableOrderingComposer(
              $db: $db,
              $table: $db.mapPlaces,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$MapReviewsTableAnnotationComposer
    extends Composer<_$AppDatabase, $MapReviewsTable> {
  $$MapReviewsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<int> get rating =>
      $composableBuilder(column: $table.rating, builder: (column) => column);

  GeneratedColumn<String> get reviewText => $composableBuilder(
      column: $table.reviewText, builder: (column) => column);

  GeneratedColumn<bool> get visitedVerified => $composableBuilder(
      column: $table.visitedVerified, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get clientId =>
      $composableBuilder(column: $table.clientId, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get editedAt =>
      $composableBuilder(column: $table.editedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get serverUpdatedAt => $composableBuilder(
      column: $table.serverUpdatedAt, builder: (column) => column);

  $$MapPlacesTableAnnotationComposer get placeId {
    final $$MapPlacesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.placeId,
        referencedTable: $db.mapPlaces,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapPlacesTableAnnotationComposer(
              $db: $db,
              $table: $db.mapPlaces,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }

  Expression<T> mapReviewVotesRefs<T extends Object>(
      Expression<T> Function($$MapReviewVotesTableAnnotationComposer a) f) {
    final $$MapReviewVotesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.mapReviewVotes,
        getReferencedColumn: (t) => t.reviewId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapReviewVotesTableAnnotationComposer(
              $db: $db,
              $table: $db.mapReviewVotes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$MapReviewsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $MapReviewsTable,
    MapReviewRow,
    $$MapReviewsTableFilterComposer,
    $$MapReviewsTableOrderingComposer,
    $$MapReviewsTableAnnotationComposer,
    $$MapReviewsTableCreateCompanionBuilder,
    $$MapReviewsTableUpdateCompanionBuilder,
    (MapReviewRow, $$MapReviewsTableReferences),
    MapReviewRow,
    PrefetchHooks Function({bool placeId, bool mapReviewVotesRefs})> {
  $$MapReviewsTableTableManager(_$AppDatabase db, $MapReviewsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MapReviewsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MapReviewsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MapReviewsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> placeId = const Value.absent(),
            Value<String> userId = const Value.absent(),
            Value<int> rating = const Value.absent(),
            Value<String> reviewText = const Value.absent(),
            Value<bool> visitedVerified = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<String> clientId = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime?> editedAt = const Value.absent(),
            Value<DateTime> serverUpdatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MapReviewsCompanion(
            id: id,
            placeId: placeId,
            userId: userId,
            rating: rating,
            reviewText: reviewText,
            visitedVerified: visitedVerified,
            status: status,
            clientId: clientId,
            createdAt: createdAt,
            editedAt: editedAt,
            serverUpdatedAt: serverUpdatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String placeId,
            required String userId,
            required int rating,
            Value<String> reviewText = const Value.absent(),
            Value<bool> visitedVerified = const Value.absent(),
            required String status,
            required String clientId,
            required DateTime createdAt,
            Value<DateTime?> editedAt = const Value.absent(),
            required DateTime serverUpdatedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              MapReviewsCompanion.insert(
            id: id,
            placeId: placeId,
            userId: userId,
            rating: rating,
            reviewText: reviewText,
            visitedVerified: visitedVerified,
            status: status,
            clientId: clientId,
            createdAt: createdAt,
            editedAt: editedAt,
            serverUpdatedAt: serverUpdatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$MapReviewsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: (
              {placeId = false, mapReviewVotesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (mapReviewVotesRefs) db.mapReviewVotes
              ],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (placeId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.placeId,
                    referencedTable:
                        $$MapReviewsTableReferences._placeIdTable(db),
                    referencedColumn:
                        $$MapReviewsTableReferences._placeIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [
                  if (mapReviewVotesRefs)
                    await $_getPrefetchedData(
                        currentTable: table,
                        referencedTable: $$MapReviewsTableReferences
                            ._mapReviewVotesRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$MapReviewsTableReferences(db, table, p0)
                                .mapReviewVotesRefs,
                        referencedItemsForCurrentItem: (item,
                                referencedItems) =>
                            referencedItems.where((e) => e.reviewId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$MapReviewsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $MapReviewsTable,
    MapReviewRow,
    $$MapReviewsTableFilterComposer,
    $$MapReviewsTableOrderingComposer,
    $$MapReviewsTableAnnotationComposer,
    $$MapReviewsTableCreateCompanionBuilder,
    $$MapReviewsTableUpdateCompanionBuilder,
    (MapReviewRow, $$MapReviewsTableReferences),
    MapReviewRow,
    PrefetchHooks Function({bool placeId, bool mapReviewVotesRefs})>;
typedef $$MapReviewVotesTableCreateCompanionBuilder = MapReviewVotesCompanion
    Function({
  required String reviewId,
  required String userId,
  required bool helpful,
  Value<int> rowid,
});
typedef $$MapReviewVotesTableUpdateCompanionBuilder = MapReviewVotesCompanion
    Function({
  Value<String> reviewId,
  Value<String> userId,
  Value<bool> helpful,
  Value<int> rowid,
});

final class $$MapReviewVotesTableReferences extends BaseReferences<
    _$AppDatabase, $MapReviewVotesTable, MapReviewVoteRow> {
  $$MapReviewVotesTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $MapReviewsTable _reviewIdTable(_$AppDatabase db) =>
      db.mapReviews.createAlias(
          $_aliasNameGenerator(db.mapReviewVotes.reviewId, db.mapReviews.id));

  $$MapReviewsTableProcessedTableManager? get reviewId {
    if ($_item.reviewId == null) return null;
    final manager = $$MapReviewsTableTableManager($_db, $_db.mapReviews)
        .filter((f) => f.id($_item.reviewId!));
    final item = $_typedResult.readTableOrNull(_reviewIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$MapReviewVotesTableFilterComposer
    extends Composer<_$AppDatabase, $MapReviewVotesTable> {
  $$MapReviewVotesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnFilters(column));

  ColumnFilters<bool> get helpful => $composableBuilder(
      column: $table.helpful, builder: (column) => ColumnFilters(column));

  $$MapReviewsTableFilterComposer get reviewId {
    final $$MapReviewsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.reviewId,
        referencedTable: $db.mapReviews,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapReviewsTableFilterComposer(
              $db: $db,
              $table: $db.mapReviews,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$MapReviewVotesTableOrderingComposer
    extends Composer<_$AppDatabase, $MapReviewVotesTable> {
  $$MapReviewVotesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<bool> get helpful => $composableBuilder(
      column: $table.helpful, builder: (column) => ColumnOrderings(column));

  $$MapReviewsTableOrderingComposer get reviewId {
    final $$MapReviewsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.reviewId,
        referencedTable: $db.mapReviews,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapReviewsTableOrderingComposer(
              $db: $db,
              $table: $db.mapReviews,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$MapReviewVotesTableAnnotationComposer
    extends Composer<_$AppDatabase, $MapReviewVotesTable> {
  $$MapReviewVotesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<bool> get helpful =>
      $composableBuilder(column: $table.helpful, builder: (column) => column);

  $$MapReviewsTableAnnotationComposer get reviewId {
    final $$MapReviewsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.reviewId,
        referencedTable: $db.mapReviews,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapReviewsTableAnnotationComposer(
              $db: $db,
              $table: $db.mapReviews,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$MapReviewVotesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $MapReviewVotesTable,
    MapReviewVoteRow,
    $$MapReviewVotesTableFilterComposer,
    $$MapReviewVotesTableOrderingComposer,
    $$MapReviewVotesTableAnnotationComposer,
    $$MapReviewVotesTableCreateCompanionBuilder,
    $$MapReviewVotesTableUpdateCompanionBuilder,
    (MapReviewVoteRow, $$MapReviewVotesTableReferences),
    MapReviewVoteRow,
    PrefetchHooks Function({bool reviewId})> {
  $$MapReviewVotesTableTableManager(
      _$AppDatabase db, $MapReviewVotesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MapReviewVotesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MapReviewVotesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MapReviewVotesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> reviewId = const Value.absent(),
            Value<String> userId = const Value.absent(),
            Value<bool> helpful = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MapReviewVotesCompanion(
            reviewId: reviewId,
            userId: userId,
            helpful: helpful,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String reviewId,
            required String userId,
            required bool helpful,
            Value<int> rowid = const Value.absent(),
          }) =>
              MapReviewVotesCompanion.insert(
            reviewId: reviewId,
            userId: userId,
            helpful: helpful,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$MapReviewVotesTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({reviewId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (reviewId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.reviewId,
                    referencedTable:
                        $$MapReviewVotesTableReferences._reviewIdTable(db),
                    referencedColumn:
                        $$MapReviewVotesTableReferences._reviewIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$MapReviewVotesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $MapReviewVotesTable,
    MapReviewVoteRow,
    $$MapReviewVotesTableFilterComposer,
    $$MapReviewVotesTableOrderingComposer,
    $$MapReviewVotesTableAnnotationComposer,
    $$MapReviewVotesTableCreateCompanionBuilder,
    $$MapReviewVotesTableUpdateCompanionBuilder,
    (MapReviewVoteRow, $$MapReviewVotesTableReferences),
    MapReviewVoteRow,
    PrefetchHooks Function({bool reviewId})>;
typedef $$MapFuelPriceReportsTableCreateCompanionBuilder
    = MapFuelPriceReportsCompanion Function({
  required String id,
  required String placeId,
  required String fuelType,
  required double price,
  Value<String> currency,
  required String reportedBy,
  required DateTime reportedAt,
  required String clientId,
  required DateTime serverUpdatedAt,
  Value<int> rowid,
});
typedef $$MapFuelPriceReportsTableUpdateCompanionBuilder
    = MapFuelPriceReportsCompanion Function({
  Value<String> id,
  Value<String> placeId,
  Value<String> fuelType,
  Value<double> price,
  Value<String> currency,
  Value<String> reportedBy,
  Value<DateTime> reportedAt,
  Value<String> clientId,
  Value<DateTime> serverUpdatedAt,
  Value<int> rowid,
});

final class $$MapFuelPriceReportsTableReferences extends BaseReferences<
    _$AppDatabase, $MapFuelPriceReportsTable, MapFuelPriceReportRow> {
  $$MapFuelPriceReportsTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $MapPlacesTable _placeIdTable(_$AppDatabase db) =>
      db.mapPlaces.createAlias($_aliasNameGenerator(
          db.mapFuelPriceReports.placeId, db.mapPlaces.id));

  $$MapPlacesTableProcessedTableManager? get placeId {
    if ($_item.placeId == null) return null;
    final manager = $$MapPlacesTableTableManager($_db, $_db.mapPlaces)
        .filter((f) => f.id($_item.placeId!));
    final item = $_typedResult.readTableOrNull(_placeIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$MapFuelPriceReportsTableFilterComposer
    extends Composer<_$AppDatabase, $MapFuelPriceReportsTable> {
  $$MapFuelPriceReportsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get fuelType => $composableBuilder(
      column: $table.fuelType, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get price => $composableBuilder(
      column: $table.price, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get currency => $composableBuilder(
      column: $table.currency, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get reportedBy => $composableBuilder(
      column: $table.reportedBy, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get reportedAt => $composableBuilder(
      column: $table.reportedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get clientId => $composableBuilder(
      column: $table.clientId, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get serverUpdatedAt => $composableBuilder(
      column: $table.serverUpdatedAt,
      builder: (column) => ColumnFilters(column));

  $$MapPlacesTableFilterComposer get placeId {
    final $$MapPlacesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.placeId,
        referencedTable: $db.mapPlaces,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapPlacesTableFilterComposer(
              $db: $db,
              $table: $db.mapPlaces,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$MapFuelPriceReportsTableOrderingComposer
    extends Composer<_$AppDatabase, $MapFuelPriceReportsTable> {
  $$MapFuelPriceReportsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get fuelType => $composableBuilder(
      column: $table.fuelType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get price => $composableBuilder(
      column: $table.price, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get currency => $composableBuilder(
      column: $table.currency, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get reportedBy => $composableBuilder(
      column: $table.reportedBy, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get reportedAt => $composableBuilder(
      column: $table.reportedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get clientId => $composableBuilder(
      column: $table.clientId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get serverUpdatedAt => $composableBuilder(
      column: $table.serverUpdatedAt,
      builder: (column) => ColumnOrderings(column));

  $$MapPlacesTableOrderingComposer get placeId {
    final $$MapPlacesTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.placeId,
        referencedTable: $db.mapPlaces,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapPlacesTableOrderingComposer(
              $db: $db,
              $table: $db.mapPlaces,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$MapFuelPriceReportsTableAnnotationComposer
    extends Composer<_$AppDatabase, $MapFuelPriceReportsTable> {
  $$MapFuelPriceReportsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get fuelType =>
      $composableBuilder(column: $table.fuelType, builder: (column) => column);

  GeneratedColumn<double> get price =>
      $composableBuilder(column: $table.price, builder: (column) => column);

  GeneratedColumn<String> get currency =>
      $composableBuilder(column: $table.currency, builder: (column) => column);

  GeneratedColumn<String> get reportedBy => $composableBuilder(
      column: $table.reportedBy, builder: (column) => column);

  GeneratedColumn<DateTime> get reportedAt => $composableBuilder(
      column: $table.reportedAt, builder: (column) => column);

  GeneratedColumn<String> get clientId =>
      $composableBuilder(column: $table.clientId, builder: (column) => column);

  GeneratedColumn<DateTime> get serverUpdatedAt => $composableBuilder(
      column: $table.serverUpdatedAt, builder: (column) => column);

  $$MapPlacesTableAnnotationComposer get placeId {
    final $$MapPlacesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.placeId,
        referencedTable: $db.mapPlaces,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapPlacesTableAnnotationComposer(
              $db: $db,
              $table: $db.mapPlaces,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$MapFuelPriceReportsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $MapFuelPriceReportsTable,
    MapFuelPriceReportRow,
    $$MapFuelPriceReportsTableFilterComposer,
    $$MapFuelPriceReportsTableOrderingComposer,
    $$MapFuelPriceReportsTableAnnotationComposer,
    $$MapFuelPriceReportsTableCreateCompanionBuilder,
    $$MapFuelPriceReportsTableUpdateCompanionBuilder,
    (MapFuelPriceReportRow, $$MapFuelPriceReportsTableReferences),
    MapFuelPriceReportRow,
    PrefetchHooks Function({bool placeId})> {
  $$MapFuelPriceReportsTableTableManager(
      _$AppDatabase db, $MapFuelPriceReportsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MapFuelPriceReportsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MapFuelPriceReportsTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MapFuelPriceReportsTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> placeId = const Value.absent(),
            Value<String> fuelType = const Value.absent(),
            Value<double> price = const Value.absent(),
            Value<String> currency = const Value.absent(),
            Value<String> reportedBy = const Value.absent(),
            Value<DateTime> reportedAt = const Value.absent(),
            Value<String> clientId = const Value.absent(),
            Value<DateTime> serverUpdatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MapFuelPriceReportsCompanion(
            id: id,
            placeId: placeId,
            fuelType: fuelType,
            price: price,
            currency: currency,
            reportedBy: reportedBy,
            reportedAt: reportedAt,
            clientId: clientId,
            serverUpdatedAt: serverUpdatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String placeId,
            required String fuelType,
            required double price,
            Value<String> currency = const Value.absent(),
            required String reportedBy,
            required DateTime reportedAt,
            required String clientId,
            required DateTime serverUpdatedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              MapFuelPriceReportsCompanion.insert(
            id: id,
            placeId: placeId,
            fuelType: fuelType,
            price: price,
            currency: currency,
            reportedBy: reportedBy,
            reportedAt: reportedAt,
            clientId: clientId,
            serverUpdatedAt: serverUpdatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$MapFuelPriceReportsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({placeId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (placeId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.placeId,
                    referencedTable:
                        $$MapFuelPriceReportsTableReferences._placeIdTable(db),
                    referencedColumn: $$MapFuelPriceReportsTableReferences
                        ._placeIdTable(db)
                        .id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$MapFuelPriceReportsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $MapFuelPriceReportsTable,
    MapFuelPriceReportRow,
    $$MapFuelPriceReportsTableFilterComposer,
    $$MapFuelPriceReportsTableOrderingComposer,
    $$MapFuelPriceReportsTableAnnotationComposer,
    $$MapFuelPriceReportsTableCreateCompanionBuilder,
    $$MapFuelPriceReportsTableUpdateCompanionBuilder,
    (MapFuelPriceReportRow, $$MapFuelPriceReportsTableReferences),
    MapFuelPriceReportRow,
    PrefetchHooks Function({bool placeId})>;
typedef $$MapPlaceEditProposalsTableCreateCompanionBuilder
    = MapPlaceEditProposalsCompanion Function({
  required String id,
  required String placeId,
  required String proposedBy,
  required String changes,
  required String status,
  Value<String?> reviewedBy,
  Value<DateTime?> reviewedAt,
  Value<String?> reason,
  required String clientId,
  required DateTime serverUpdatedAt,
  Value<int> rowid,
});
typedef $$MapPlaceEditProposalsTableUpdateCompanionBuilder
    = MapPlaceEditProposalsCompanion Function({
  Value<String> id,
  Value<String> placeId,
  Value<String> proposedBy,
  Value<String> changes,
  Value<String> status,
  Value<String?> reviewedBy,
  Value<DateTime?> reviewedAt,
  Value<String?> reason,
  Value<String> clientId,
  Value<DateTime> serverUpdatedAt,
  Value<int> rowid,
});

final class $$MapPlaceEditProposalsTableReferences extends BaseReferences<
    _$AppDatabase, $MapPlaceEditProposalsTable, MapPlaceEditProposalRow> {
  $$MapPlaceEditProposalsTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $MapPlacesTable _placeIdTable(_$AppDatabase db) =>
      db.mapPlaces.createAlias($_aliasNameGenerator(
          db.mapPlaceEditProposals.placeId, db.mapPlaces.id));

  $$MapPlacesTableProcessedTableManager? get placeId {
    if ($_item.placeId == null) return null;
    final manager = $$MapPlacesTableTableManager($_db, $_db.mapPlaces)
        .filter((f) => f.id($_item.placeId!));
    final item = $_typedResult.readTableOrNull(_placeIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$MapPlaceEditProposalsTableFilterComposer
    extends Composer<_$AppDatabase, $MapPlaceEditProposalsTable> {
  $$MapPlaceEditProposalsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get proposedBy => $composableBuilder(
      column: $table.proposedBy, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get changes => $composableBuilder(
      column: $table.changes, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get reviewedBy => $composableBuilder(
      column: $table.reviewedBy, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get reviewedAt => $composableBuilder(
      column: $table.reviewedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get reason => $composableBuilder(
      column: $table.reason, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get clientId => $composableBuilder(
      column: $table.clientId, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get serverUpdatedAt => $composableBuilder(
      column: $table.serverUpdatedAt,
      builder: (column) => ColumnFilters(column));

  $$MapPlacesTableFilterComposer get placeId {
    final $$MapPlacesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.placeId,
        referencedTable: $db.mapPlaces,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapPlacesTableFilterComposer(
              $db: $db,
              $table: $db.mapPlaces,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$MapPlaceEditProposalsTableOrderingComposer
    extends Composer<_$AppDatabase, $MapPlaceEditProposalsTable> {
  $$MapPlaceEditProposalsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get proposedBy => $composableBuilder(
      column: $table.proposedBy, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get changes => $composableBuilder(
      column: $table.changes, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get reviewedBy => $composableBuilder(
      column: $table.reviewedBy, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get reviewedAt => $composableBuilder(
      column: $table.reviewedAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get reason => $composableBuilder(
      column: $table.reason, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get clientId => $composableBuilder(
      column: $table.clientId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get serverUpdatedAt => $composableBuilder(
      column: $table.serverUpdatedAt,
      builder: (column) => ColumnOrderings(column));

  $$MapPlacesTableOrderingComposer get placeId {
    final $$MapPlacesTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.placeId,
        referencedTable: $db.mapPlaces,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapPlacesTableOrderingComposer(
              $db: $db,
              $table: $db.mapPlaces,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$MapPlaceEditProposalsTableAnnotationComposer
    extends Composer<_$AppDatabase, $MapPlaceEditProposalsTable> {
  $$MapPlaceEditProposalsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get proposedBy => $composableBuilder(
      column: $table.proposedBy, builder: (column) => column);

  GeneratedColumn<String> get changes =>
      $composableBuilder(column: $table.changes, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get reviewedBy => $composableBuilder(
      column: $table.reviewedBy, builder: (column) => column);

  GeneratedColumn<DateTime> get reviewedAt => $composableBuilder(
      column: $table.reviewedAt, builder: (column) => column);

  GeneratedColumn<String> get reason =>
      $composableBuilder(column: $table.reason, builder: (column) => column);

  GeneratedColumn<String> get clientId =>
      $composableBuilder(column: $table.clientId, builder: (column) => column);

  GeneratedColumn<DateTime> get serverUpdatedAt => $composableBuilder(
      column: $table.serverUpdatedAt, builder: (column) => column);

  $$MapPlacesTableAnnotationComposer get placeId {
    final $$MapPlacesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.placeId,
        referencedTable: $db.mapPlaces,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapPlacesTableAnnotationComposer(
              $db: $db,
              $table: $db.mapPlaces,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$MapPlaceEditProposalsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $MapPlaceEditProposalsTable,
    MapPlaceEditProposalRow,
    $$MapPlaceEditProposalsTableFilterComposer,
    $$MapPlaceEditProposalsTableOrderingComposer,
    $$MapPlaceEditProposalsTableAnnotationComposer,
    $$MapPlaceEditProposalsTableCreateCompanionBuilder,
    $$MapPlaceEditProposalsTableUpdateCompanionBuilder,
    (MapPlaceEditProposalRow, $$MapPlaceEditProposalsTableReferences),
    MapPlaceEditProposalRow,
    PrefetchHooks Function({bool placeId})> {
  $$MapPlaceEditProposalsTableTableManager(
      _$AppDatabase db, $MapPlaceEditProposalsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MapPlaceEditProposalsTableFilterComposer(
                  $db: db, $table: table),
          createOrderingComposer: () =>
              $$MapPlaceEditProposalsTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MapPlaceEditProposalsTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> placeId = const Value.absent(),
            Value<String> proposedBy = const Value.absent(),
            Value<String> changes = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<String?> reviewedBy = const Value.absent(),
            Value<DateTime?> reviewedAt = const Value.absent(),
            Value<String?> reason = const Value.absent(),
            Value<String> clientId = const Value.absent(),
            Value<DateTime> serverUpdatedAt = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MapPlaceEditProposalsCompanion(
            id: id,
            placeId: placeId,
            proposedBy: proposedBy,
            changes: changes,
            status: status,
            reviewedBy: reviewedBy,
            reviewedAt: reviewedAt,
            reason: reason,
            clientId: clientId,
            serverUpdatedAt: serverUpdatedAt,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String placeId,
            required String proposedBy,
            required String changes,
            required String status,
            Value<String?> reviewedBy = const Value.absent(),
            Value<DateTime?> reviewedAt = const Value.absent(),
            Value<String?> reason = const Value.absent(),
            required String clientId,
            required DateTime serverUpdatedAt,
            Value<int> rowid = const Value.absent(),
          }) =>
              MapPlaceEditProposalsCompanion.insert(
            id: id,
            placeId: placeId,
            proposedBy: proposedBy,
            changes: changes,
            status: status,
            reviewedBy: reviewedBy,
            reviewedAt: reviewedAt,
            reason: reason,
            clientId: clientId,
            serverUpdatedAt: serverUpdatedAt,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$MapPlaceEditProposalsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({placeId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (placeId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.placeId,
                    referencedTable: $$MapPlaceEditProposalsTableReferences
                        ._placeIdTable(db),
                    referencedColumn: $$MapPlaceEditProposalsTableReferences
                        ._placeIdTable(db)
                        .id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$MapPlaceEditProposalsTableProcessedTableManager
    = ProcessedTableManager<
        _$AppDatabase,
        $MapPlaceEditProposalsTable,
        MapPlaceEditProposalRow,
        $$MapPlaceEditProposalsTableFilterComposer,
        $$MapPlaceEditProposalsTableOrderingComposer,
        $$MapPlaceEditProposalsTableAnnotationComposer,
        $$MapPlaceEditProposalsTableCreateCompanionBuilder,
        $$MapPlaceEditProposalsTableUpdateCompanionBuilder,
        (MapPlaceEditProposalRow, $$MapPlaceEditProposalsTableReferences),
        MapPlaceEditProposalRow,
        PrefetchHooks Function({bool placeId})>;
typedef $$MapReportsTableCreateCompanionBuilder = MapReportsCompanion Function({
  required String id,
  required String type,
  required double latitude,
  required double longitude,
  Value<int> radiusM,
  Value<String> note,
  Value<int> severity,
  Value<String?> createdBy,
  required String source,
  required DateTime createdAt,
  required DateTime expiresAt,
  Value<int> confirmations,
  Value<int> dismissals,
  required String status,
  required DateTime serverUpdatedAt,
  Value<String?> geohash,
  Value<int> rowid,
});
typedef $$MapReportsTableUpdateCompanionBuilder = MapReportsCompanion Function({
  Value<String> id,
  Value<String> type,
  Value<double> latitude,
  Value<double> longitude,
  Value<int> radiusM,
  Value<String> note,
  Value<int> severity,
  Value<String?> createdBy,
  Value<String> source,
  Value<DateTime> createdAt,
  Value<DateTime> expiresAt,
  Value<int> confirmations,
  Value<int> dismissals,
  Value<String> status,
  Value<DateTime> serverUpdatedAt,
  Value<String?> geohash,
  Value<int> rowid,
});

final class $$MapReportsTableReferences
    extends BaseReferences<_$AppDatabase, $MapReportsTable, MapReportRow> {
  $$MapReportsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$MapReportVotesTable, List<MapReportVoteRow>>
      _mapReportVotesRefsTable(_$AppDatabase db) =>
          MultiTypedResultKey.fromTable(db.mapReportVotes,
              aliasName: $_aliasNameGenerator(
                  db.mapReports.id, db.mapReportVotes.reportId));

  $$MapReportVotesTableProcessedTableManager get mapReportVotesRefs {
    final manager = $$MapReportVotesTableTableManager($_db, $_db.mapReportVotes)
        .filter((f) => f.reportId.id($_item.id));

    final cache = $_typedResult.readTableOrNull(_mapReportVotesRefsTable($_db));
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: cache));
  }
}

class $$MapReportsTableFilterComposer
    extends Composer<_$AppDatabase, $MapReportsTable> {
  $$MapReportsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get type => $composableBuilder(
      column: $table.type, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get latitude => $composableBuilder(
      column: $table.latitude, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get longitude => $composableBuilder(
      column: $table.longitude, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get radiusM => $composableBuilder(
      column: $table.radiusM, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get note => $composableBuilder(
      column: $table.note, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get severity => $composableBuilder(
      column: $table.severity, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get createdBy => $composableBuilder(
      column: $table.createdBy, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get source => $composableBuilder(
      column: $table.source, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get expiresAt => $composableBuilder(
      column: $table.expiresAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get confirmations => $composableBuilder(
      column: $table.confirmations, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get dismissals => $composableBuilder(
      column: $table.dismissals, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get serverUpdatedAt => $composableBuilder(
      column: $table.serverUpdatedAt,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get geohash => $composableBuilder(
      column: $table.geohash, builder: (column) => ColumnFilters(column));

  Expression<bool> mapReportVotesRefs(
      Expression<bool> Function($$MapReportVotesTableFilterComposer f) f) {
    final $$MapReportVotesTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.mapReportVotes,
        getReferencedColumn: (t) => t.reportId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapReportVotesTableFilterComposer(
              $db: $db,
              $table: $db.mapReportVotes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$MapReportsTableOrderingComposer
    extends Composer<_$AppDatabase, $MapReportsTable> {
  $$MapReportsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get type => $composableBuilder(
      column: $table.type, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get latitude => $composableBuilder(
      column: $table.latitude, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get longitude => $composableBuilder(
      column: $table.longitude, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get radiusM => $composableBuilder(
      column: $table.radiusM, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get note => $composableBuilder(
      column: $table.note, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get severity => $composableBuilder(
      column: $table.severity, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get createdBy => $composableBuilder(
      column: $table.createdBy, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get source => $composableBuilder(
      column: $table.source, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get expiresAt => $composableBuilder(
      column: $table.expiresAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get confirmations => $composableBuilder(
      column: $table.confirmations,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get dismissals => $composableBuilder(
      column: $table.dismissals, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get serverUpdatedAt => $composableBuilder(
      column: $table.serverUpdatedAt,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get geohash => $composableBuilder(
      column: $table.geohash, builder: (column) => ColumnOrderings(column));
}

class $$MapReportsTableAnnotationComposer
    extends Composer<_$AppDatabase, $MapReportsTable> {
  $$MapReportsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<double> get latitude =>
      $composableBuilder(column: $table.latitude, builder: (column) => column);

  GeneratedColumn<double> get longitude =>
      $composableBuilder(column: $table.longitude, builder: (column) => column);

  GeneratedColumn<int> get radiusM =>
      $composableBuilder(column: $table.radiusM, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<int> get severity =>
      $composableBuilder(column: $table.severity, builder: (column) => column);

  GeneratedColumn<String> get createdBy =>
      $composableBuilder(column: $table.createdBy, builder: (column) => column);

  GeneratedColumn<String> get source =>
      $composableBuilder(column: $table.source, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get expiresAt =>
      $composableBuilder(column: $table.expiresAt, builder: (column) => column);

  GeneratedColumn<int> get confirmations => $composableBuilder(
      column: $table.confirmations, builder: (column) => column);

  GeneratedColumn<int> get dismissals => $composableBuilder(
      column: $table.dismissals, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<DateTime> get serverUpdatedAt => $composableBuilder(
      column: $table.serverUpdatedAt, builder: (column) => column);

  GeneratedColumn<String> get geohash =>
      $composableBuilder(column: $table.geohash, builder: (column) => column);

  Expression<T> mapReportVotesRefs<T extends Object>(
      Expression<T> Function($$MapReportVotesTableAnnotationComposer a) f) {
    final $$MapReportVotesTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.id,
        referencedTable: $db.mapReportVotes,
        getReferencedColumn: (t) => t.reportId,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapReportVotesTableAnnotationComposer(
              $db: $db,
              $table: $db.mapReportVotes,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return f(composer);
  }
}

class $$MapReportsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $MapReportsTable,
    MapReportRow,
    $$MapReportsTableFilterComposer,
    $$MapReportsTableOrderingComposer,
    $$MapReportsTableAnnotationComposer,
    $$MapReportsTableCreateCompanionBuilder,
    $$MapReportsTableUpdateCompanionBuilder,
    (MapReportRow, $$MapReportsTableReferences),
    MapReportRow,
    PrefetchHooks Function({bool mapReportVotesRefs})> {
  $$MapReportsTableTableManager(_$AppDatabase db, $MapReportsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MapReportsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MapReportsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MapReportsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> type = const Value.absent(),
            Value<double> latitude = const Value.absent(),
            Value<double> longitude = const Value.absent(),
            Value<int> radiusM = const Value.absent(),
            Value<String> note = const Value.absent(),
            Value<int> severity = const Value.absent(),
            Value<String?> createdBy = const Value.absent(),
            Value<String> source = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime> expiresAt = const Value.absent(),
            Value<int> confirmations = const Value.absent(),
            Value<int> dismissals = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<DateTime> serverUpdatedAt = const Value.absent(),
            Value<String?> geohash = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MapReportsCompanion(
            id: id,
            type: type,
            latitude: latitude,
            longitude: longitude,
            radiusM: radiusM,
            note: note,
            severity: severity,
            createdBy: createdBy,
            source: source,
            createdAt: createdAt,
            expiresAt: expiresAt,
            confirmations: confirmations,
            dismissals: dismissals,
            status: status,
            serverUpdatedAt: serverUpdatedAt,
            geohash: geohash,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String type,
            required double latitude,
            required double longitude,
            Value<int> radiusM = const Value.absent(),
            Value<String> note = const Value.absent(),
            Value<int> severity = const Value.absent(),
            Value<String?> createdBy = const Value.absent(),
            required String source,
            required DateTime createdAt,
            required DateTime expiresAt,
            Value<int> confirmations = const Value.absent(),
            Value<int> dismissals = const Value.absent(),
            required String status,
            required DateTime serverUpdatedAt,
            Value<String?> geohash = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MapReportsCompanion.insert(
            id: id,
            type: type,
            latitude: latitude,
            longitude: longitude,
            radiusM: radiusM,
            note: note,
            severity: severity,
            createdBy: createdBy,
            source: source,
            createdAt: createdAt,
            expiresAt: expiresAt,
            confirmations: confirmations,
            dismissals: dismissals,
            status: status,
            serverUpdatedAt: serverUpdatedAt,
            geohash: geohash,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$MapReportsTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({mapReportVotesRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [
                if (mapReportVotesRefs) db.mapReportVotes
              ],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (mapReportVotesRefs)
                    await $_getPrefetchedData(
                        currentTable: table,
                        referencedTable: $$MapReportsTableReferences
                            ._mapReportVotesRefsTable(db),
                        managerFromTypedResult: (p0) =>
                            $$MapReportsTableReferences(db, table, p0)
                                .mapReportVotesRefs,
                        referencedItemsForCurrentItem: (item,
                                referencedItems) =>
                            referencedItems.where((e) => e.reportId == item.id),
                        typedResults: items)
                ];
              },
            );
          },
        ));
}

typedef $$MapReportsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $MapReportsTable,
    MapReportRow,
    $$MapReportsTableFilterComposer,
    $$MapReportsTableOrderingComposer,
    $$MapReportsTableAnnotationComposer,
    $$MapReportsTableCreateCompanionBuilder,
    $$MapReportsTableUpdateCompanionBuilder,
    (MapReportRow, $$MapReportsTableReferences),
    MapReportRow,
    PrefetchHooks Function({bool mapReportVotesRefs})>;
typedef $$MapReportVotesTableCreateCompanionBuilder = MapReportVotesCompanion
    Function({
  required String reportId,
  required String userId,
  required String value,
  Value<int> rowid,
});
typedef $$MapReportVotesTableUpdateCompanionBuilder = MapReportVotesCompanion
    Function({
  Value<String> reportId,
  Value<String> userId,
  Value<String> value,
  Value<int> rowid,
});

final class $$MapReportVotesTableReferences extends BaseReferences<
    _$AppDatabase, $MapReportVotesTable, MapReportVoteRow> {
  $$MapReportVotesTableReferences(
      super.$_db, super.$_table, super.$_typedResult);

  static $MapReportsTable _reportIdTable(_$AppDatabase db) =>
      db.mapReports.createAlias(
          $_aliasNameGenerator(db.mapReportVotes.reportId, db.mapReports.id));

  $$MapReportsTableProcessedTableManager? get reportId {
    if ($_item.reportId == null) return null;
    final manager = $$MapReportsTableTableManager($_db, $_db.mapReports)
        .filter((f) => f.id($_item.reportId!));
    final item = $_typedResult.readTableOrNull(_reportIdTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
        manager.$state.copyWith(prefetchedData: [item]));
  }
}

class $$MapReportVotesTableFilterComposer
    extends Composer<_$AppDatabase, $MapReportVotesTable> {
  $$MapReportVotesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get value => $composableBuilder(
      column: $table.value, builder: (column) => ColumnFilters(column));

  $$MapReportsTableFilterComposer get reportId {
    final $$MapReportsTableFilterComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.reportId,
        referencedTable: $db.mapReports,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapReportsTableFilterComposer(
              $db: $db,
              $table: $db.mapReports,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$MapReportVotesTableOrderingComposer
    extends Composer<_$AppDatabase, $MapReportVotesTable> {
  $$MapReportVotesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get value => $composableBuilder(
      column: $table.value, builder: (column) => ColumnOrderings(column));

  $$MapReportsTableOrderingComposer get reportId {
    final $$MapReportsTableOrderingComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.reportId,
        referencedTable: $db.mapReports,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapReportsTableOrderingComposer(
              $db: $db,
              $table: $db.mapReports,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$MapReportVotesTableAnnotationComposer
    extends Composer<_$AppDatabase, $MapReportVotesTable> {
  $$MapReportVotesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<String> get value =>
      $composableBuilder(column: $table.value, builder: (column) => column);

  $$MapReportsTableAnnotationComposer get reportId {
    final $$MapReportsTableAnnotationComposer composer = $composerBuilder(
        composer: this,
        getCurrentColumn: (t) => t.reportId,
        referencedTable: $db.mapReports,
        getReferencedColumn: (t) => t.id,
        builder: (joinBuilder,
                {$addJoinBuilderToRootComposer,
                $removeJoinBuilderFromRootComposer}) =>
            $$MapReportsTableAnnotationComposer(
              $db: $db,
              $table: $db.mapReports,
              $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
              joinBuilder: joinBuilder,
              $removeJoinBuilderFromRootComposer:
                  $removeJoinBuilderFromRootComposer,
            ));
    return composer;
  }
}

class $$MapReportVotesTableTableManager extends RootTableManager<
    _$AppDatabase,
    $MapReportVotesTable,
    MapReportVoteRow,
    $$MapReportVotesTableFilterComposer,
    $$MapReportVotesTableOrderingComposer,
    $$MapReportVotesTableAnnotationComposer,
    $$MapReportVotesTableCreateCompanionBuilder,
    $$MapReportVotesTableUpdateCompanionBuilder,
    (MapReportVoteRow, $$MapReportVotesTableReferences),
    MapReportVoteRow,
    PrefetchHooks Function({bool reportId})> {
  $$MapReportVotesTableTableManager(
      _$AppDatabase db, $MapReportVotesTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MapReportVotesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MapReportVotesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MapReportVotesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> reportId = const Value.absent(),
            Value<String> userId = const Value.absent(),
            Value<String> value = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MapReportVotesCompanion(
            reportId: reportId,
            userId: userId,
            value: value,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String reportId,
            required String userId,
            required String value,
            Value<int> rowid = const Value.absent(),
          }) =>
              MapReportVotesCompanion.insert(
            reportId: reportId,
            userId: userId,
            value: value,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (
                    e.readTable(table),
                    $$MapReportVotesTableReferences(db, table, e)
                  ))
              .toList(),
          prefetchHooksCallback: ({reportId = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins: <
                  T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic>>(state) {
                if (reportId) {
                  state = state.withJoin(
                    currentTable: table,
                    currentColumn: table.reportId,
                    referencedTable:
                        $$MapReportVotesTableReferences._reportIdTable(db),
                    referencedColumn:
                        $$MapReportVotesTableReferences._reportIdTable(db).id,
                  ) as T;
                }

                return state;
              },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ));
}

typedef $$MapReportVotesTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $MapReportVotesTable,
    MapReportVoteRow,
    $$MapReportVotesTableFilterComposer,
    $$MapReportVotesTableOrderingComposer,
    $$MapReportVotesTableAnnotationComposer,
    $$MapReportVotesTableCreateCompanionBuilder,
    $$MapReportVotesTableUpdateCompanionBuilder,
    (MapReportVoteRow, $$MapReportVotesTableReferences),
    MapReportVoteRow,
    PrefetchHooks Function({bool reportId})>;
typedef $$MapFlagsTableCreateCompanionBuilder = MapFlagsCompanion Function({
  required String id,
  required String targetType,
  required String targetId,
  required String reason,
  Value<String> note,
  required String flaggedBy,
  required DateTime createdAt,
  required String status,
  Value<String?> handledBy,
  Value<DateTime?> handledAt,
  Value<String?> resolutionNote,
  Value<int> rowid,
});
typedef $$MapFlagsTableUpdateCompanionBuilder = MapFlagsCompanion Function({
  Value<String> id,
  Value<String> targetType,
  Value<String> targetId,
  Value<String> reason,
  Value<String> note,
  Value<String> flaggedBy,
  Value<DateTime> createdAt,
  Value<String> status,
  Value<String?> handledBy,
  Value<DateTime?> handledAt,
  Value<String?> resolutionNote,
  Value<int> rowid,
});

class $$MapFlagsTableFilterComposer
    extends Composer<_$AppDatabase, $MapFlagsTable> {
  $$MapFlagsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get targetType => $composableBuilder(
      column: $table.targetType, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get targetId => $composableBuilder(
      column: $table.targetId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get reason => $composableBuilder(
      column: $table.reason, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get note => $composableBuilder(
      column: $table.note, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get flaggedBy => $composableBuilder(
      column: $table.flaggedBy, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get handledBy => $composableBuilder(
      column: $table.handledBy, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get handledAt => $composableBuilder(
      column: $table.handledAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get resolutionNote => $composableBuilder(
      column: $table.resolutionNote,
      builder: (column) => ColumnFilters(column));
}

class $$MapFlagsTableOrderingComposer
    extends Composer<_$AppDatabase, $MapFlagsTable> {
  $$MapFlagsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get targetType => $composableBuilder(
      column: $table.targetType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get targetId => $composableBuilder(
      column: $table.targetId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get reason => $composableBuilder(
      column: $table.reason, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get note => $composableBuilder(
      column: $table.note, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get flaggedBy => $composableBuilder(
      column: $table.flaggedBy, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get handledBy => $composableBuilder(
      column: $table.handledBy, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get handledAt => $composableBuilder(
      column: $table.handledAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get resolutionNote => $composableBuilder(
      column: $table.resolutionNote,
      builder: (column) => ColumnOrderings(column));
}

class $$MapFlagsTableAnnotationComposer
    extends Composer<_$AppDatabase, $MapFlagsTable> {
  $$MapFlagsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get targetType => $composableBuilder(
      column: $table.targetType, builder: (column) => column);

  GeneratedColumn<String> get targetId =>
      $composableBuilder(column: $table.targetId, builder: (column) => column);

  GeneratedColumn<String> get reason =>
      $composableBuilder(column: $table.reason, builder: (column) => column);

  GeneratedColumn<String> get note =>
      $composableBuilder(column: $table.note, builder: (column) => column);

  GeneratedColumn<String> get flaggedBy =>
      $composableBuilder(column: $table.flaggedBy, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get handledBy =>
      $composableBuilder(column: $table.handledBy, builder: (column) => column);

  GeneratedColumn<DateTime> get handledAt =>
      $composableBuilder(column: $table.handledAt, builder: (column) => column);

  GeneratedColumn<String> get resolutionNote => $composableBuilder(
      column: $table.resolutionNote, builder: (column) => column);
}

class $$MapFlagsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $MapFlagsTable,
    MapFlagRow,
    $$MapFlagsTableFilterComposer,
    $$MapFlagsTableOrderingComposer,
    $$MapFlagsTableAnnotationComposer,
    $$MapFlagsTableCreateCompanionBuilder,
    $$MapFlagsTableUpdateCompanionBuilder,
    (MapFlagRow, BaseReferences<_$AppDatabase, $MapFlagsTable, MapFlagRow>),
    MapFlagRow,
    PrefetchHooks Function()> {
  $$MapFlagsTableTableManager(_$AppDatabase db, $MapFlagsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MapFlagsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MapFlagsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MapFlagsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> targetType = const Value.absent(),
            Value<String> targetId = const Value.absent(),
            Value<String> reason = const Value.absent(),
            Value<String> note = const Value.absent(),
            Value<String> flaggedBy = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<String?> handledBy = const Value.absent(),
            Value<DateTime?> handledAt = const Value.absent(),
            Value<String?> resolutionNote = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MapFlagsCompanion(
            id: id,
            targetType: targetType,
            targetId: targetId,
            reason: reason,
            note: note,
            flaggedBy: flaggedBy,
            createdAt: createdAt,
            status: status,
            handledBy: handledBy,
            handledAt: handledAt,
            resolutionNote: resolutionNote,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String targetType,
            required String targetId,
            required String reason,
            Value<String> note = const Value.absent(),
            required String flaggedBy,
            required DateTime createdAt,
            required String status,
            Value<String?> handledBy = const Value.absent(),
            Value<DateTime?> handledAt = const Value.absent(),
            Value<String?> resolutionNote = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MapFlagsCompanion.insert(
            id: id,
            targetType: targetType,
            targetId: targetId,
            reason: reason,
            note: note,
            flaggedBy: flaggedBy,
            createdAt: createdAt,
            status: status,
            handledBy: handledBy,
            handledAt: handledAt,
            resolutionNote: resolutionNote,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$MapFlagsTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $MapFlagsTable,
    MapFlagRow,
    $$MapFlagsTableFilterComposer,
    $$MapFlagsTableOrderingComposer,
    $$MapFlagsTableAnnotationComposer,
    $$MapFlagsTableCreateCompanionBuilder,
    $$MapFlagsTableUpdateCompanionBuilder,
    (MapFlagRow, BaseReferences<_$AppDatabase, $MapFlagsTable, MapFlagRow>),
    MapFlagRow,
    PrefetchHooks Function()>;
typedef $$MapModerationActionsTableCreateCompanionBuilder
    = MapModerationActionsCompanion Function({
  Value<int> id,
  required String actor,
  required String action,
  required String targetType,
  required String targetId,
  Value<String> before,
  Value<String> after,
  Value<String?> reason,
  required DateTime createdAt,
});
typedef $$MapModerationActionsTableUpdateCompanionBuilder
    = MapModerationActionsCompanion Function({
  Value<int> id,
  Value<String> actor,
  Value<String> action,
  Value<String> targetType,
  Value<String> targetId,
  Value<String> before,
  Value<String> after,
  Value<String?> reason,
  Value<DateTime> createdAt,
});

class $$MapModerationActionsTableFilterComposer
    extends Composer<_$AppDatabase, $MapModerationActionsTable> {
  $$MapModerationActionsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get actor => $composableBuilder(
      column: $table.actor, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get action => $composableBuilder(
      column: $table.action, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get targetType => $composableBuilder(
      column: $table.targetType, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get targetId => $composableBuilder(
      column: $table.targetId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get before => $composableBuilder(
      column: $table.before, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get after => $composableBuilder(
      column: $table.after, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get reason => $composableBuilder(
      column: $table.reason, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));
}

class $$MapModerationActionsTableOrderingComposer
    extends Composer<_$AppDatabase, $MapModerationActionsTable> {
  $$MapModerationActionsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get actor => $composableBuilder(
      column: $table.actor, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get action => $composableBuilder(
      column: $table.action, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get targetType => $composableBuilder(
      column: $table.targetType, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get targetId => $composableBuilder(
      column: $table.targetId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get before => $composableBuilder(
      column: $table.before, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get after => $composableBuilder(
      column: $table.after, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get reason => $composableBuilder(
      column: $table.reason, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));
}

class $$MapModerationActionsTableAnnotationComposer
    extends Composer<_$AppDatabase, $MapModerationActionsTable> {
  $$MapModerationActionsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get actor =>
      $composableBuilder(column: $table.actor, builder: (column) => column);

  GeneratedColumn<String> get action =>
      $composableBuilder(column: $table.action, builder: (column) => column);

  GeneratedColumn<String> get targetType => $composableBuilder(
      column: $table.targetType, builder: (column) => column);

  GeneratedColumn<String> get targetId =>
      $composableBuilder(column: $table.targetId, builder: (column) => column);

  GeneratedColumn<String> get before =>
      $composableBuilder(column: $table.before, builder: (column) => column);

  GeneratedColumn<String> get after =>
      $composableBuilder(column: $table.after, builder: (column) => column);

  GeneratedColumn<String> get reason =>
      $composableBuilder(column: $table.reason, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);
}

class $$MapModerationActionsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $MapModerationActionsTable,
    MapModerationActionRow,
    $$MapModerationActionsTableFilterComposer,
    $$MapModerationActionsTableOrderingComposer,
    $$MapModerationActionsTableAnnotationComposer,
    $$MapModerationActionsTableCreateCompanionBuilder,
    $$MapModerationActionsTableUpdateCompanionBuilder,
    (
      MapModerationActionRow,
      BaseReferences<_$AppDatabase, $MapModerationActionsTable,
          MapModerationActionRow>
    ),
    MapModerationActionRow,
    PrefetchHooks Function()> {
  $$MapModerationActionsTableTableManager(
      _$AppDatabase db, $MapModerationActionsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MapModerationActionsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MapModerationActionsTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MapModerationActionsTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> actor = const Value.absent(),
            Value<String> action = const Value.absent(),
            Value<String> targetType = const Value.absent(),
            Value<String> targetId = const Value.absent(),
            Value<String> before = const Value.absent(),
            Value<String> after = const Value.absent(),
            Value<String?> reason = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
          }) =>
              MapModerationActionsCompanion(
            id: id,
            actor: actor,
            action: action,
            targetType: targetType,
            targetId: targetId,
            before: before,
            after: after,
            reason: reason,
            createdAt: createdAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String actor,
            required String action,
            required String targetType,
            required String targetId,
            Value<String> before = const Value.absent(),
            Value<String> after = const Value.absent(),
            Value<String?> reason = const Value.absent(),
            required DateTime createdAt,
          }) =>
              MapModerationActionsCompanion.insert(
            id: id,
            actor: actor,
            action: action,
            targetType: targetType,
            targetId: targetId,
            before: before,
            after: after,
            reason: reason,
            createdAt: createdAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$MapModerationActionsTableProcessedTableManager
    = ProcessedTableManager<
        _$AppDatabase,
        $MapModerationActionsTable,
        MapModerationActionRow,
        $$MapModerationActionsTableFilterComposer,
        $$MapModerationActionsTableOrderingComposer,
        $$MapModerationActionsTableAnnotationComposer,
        $$MapModerationActionsTableCreateCompanionBuilder,
        $$MapModerationActionsTableUpdateCompanionBuilder,
        (
          MapModerationActionRow,
          BaseReferences<_$AppDatabase, $MapModerationActionsTable,
              MapModerationActionRow>
        ),
        MapModerationActionRow,
        PrefetchHooks Function()>;
typedef $$MapUserTrustTableCreateCompanionBuilder = MapUserTrustCompanion
    Function({
  required String userId,
  Value<int> level,
  Value<int> approvedCount,
  Value<int> rejectedCount,
  Value<int> upheldFlagsCount,
  Value<DateTime?> suspendedUntil,
  Value<int> rowid,
});
typedef $$MapUserTrustTableUpdateCompanionBuilder = MapUserTrustCompanion
    Function({
  Value<String> userId,
  Value<int> level,
  Value<int> approvedCount,
  Value<int> rejectedCount,
  Value<int> upheldFlagsCount,
  Value<DateTime?> suspendedUntil,
  Value<int> rowid,
});

class $$MapUserTrustTableFilterComposer
    extends Composer<_$AppDatabase, $MapUserTrustTable> {
  $$MapUserTrustTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get level => $composableBuilder(
      column: $table.level, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get approvedCount => $composableBuilder(
      column: $table.approvedCount, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get rejectedCount => $composableBuilder(
      column: $table.rejectedCount, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get upheldFlagsCount => $composableBuilder(
      column: $table.upheldFlagsCount,
      builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get suspendedUntil => $composableBuilder(
      column: $table.suspendedUntil,
      builder: (column) => ColumnFilters(column));
}

class $$MapUserTrustTableOrderingComposer
    extends Composer<_$AppDatabase, $MapUserTrustTable> {
  $$MapUserTrustTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get userId => $composableBuilder(
      column: $table.userId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get level => $composableBuilder(
      column: $table.level, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get approvedCount => $composableBuilder(
      column: $table.approvedCount,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get rejectedCount => $composableBuilder(
      column: $table.rejectedCount,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get upheldFlagsCount => $composableBuilder(
      column: $table.upheldFlagsCount,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get suspendedUntil => $composableBuilder(
      column: $table.suspendedUntil,
      builder: (column) => ColumnOrderings(column));
}

class $$MapUserTrustTableAnnotationComposer
    extends Composer<_$AppDatabase, $MapUserTrustTable> {
  $$MapUserTrustTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get userId =>
      $composableBuilder(column: $table.userId, builder: (column) => column);

  GeneratedColumn<int> get level =>
      $composableBuilder(column: $table.level, builder: (column) => column);

  GeneratedColumn<int> get approvedCount => $composableBuilder(
      column: $table.approvedCount, builder: (column) => column);

  GeneratedColumn<int> get rejectedCount => $composableBuilder(
      column: $table.rejectedCount, builder: (column) => column);

  GeneratedColumn<int> get upheldFlagsCount => $composableBuilder(
      column: $table.upheldFlagsCount, builder: (column) => column);

  GeneratedColumn<DateTime> get suspendedUntil => $composableBuilder(
      column: $table.suspendedUntil, builder: (column) => column);
}

class $$MapUserTrustTableTableManager extends RootTableManager<
    _$AppDatabase,
    $MapUserTrustTable,
    MapUserTrustRow,
    $$MapUserTrustTableFilterComposer,
    $$MapUserTrustTableOrderingComposer,
    $$MapUserTrustTableAnnotationComposer,
    $$MapUserTrustTableCreateCompanionBuilder,
    $$MapUserTrustTableUpdateCompanionBuilder,
    (
      MapUserTrustRow,
      BaseReferences<_$AppDatabase, $MapUserTrustTable, MapUserTrustRow>
    ),
    MapUserTrustRow,
    PrefetchHooks Function()> {
  $$MapUserTrustTableTableManager(_$AppDatabase db, $MapUserTrustTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MapUserTrustTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MapUserTrustTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MapUserTrustTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> userId = const Value.absent(),
            Value<int> level = const Value.absent(),
            Value<int> approvedCount = const Value.absent(),
            Value<int> rejectedCount = const Value.absent(),
            Value<int> upheldFlagsCount = const Value.absent(),
            Value<DateTime?> suspendedUntil = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MapUserTrustCompanion(
            userId: userId,
            level: level,
            approvedCount: approvedCount,
            rejectedCount: rejectedCount,
            upheldFlagsCount: upheldFlagsCount,
            suspendedUntil: suspendedUntil,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String userId,
            Value<int> level = const Value.absent(),
            Value<int> approvedCount = const Value.absent(),
            Value<int> rejectedCount = const Value.absent(),
            Value<int> upheldFlagsCount = const Value.absent(),
            Value<DateTime?> suspendedUntil = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MapUserTrustCompanion.insert(
            userId: userId,
            level: level,
            approvedCount: approvedCount,
            rejectedCount: rejectedCount,
            upheldFlagsCount: upheldFlagsCount,
            suspendedUntil: suspendedUntil,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$MapUserTrustTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $MapUserTrustTable,
    MapUserTrustRow,
    $$MapUserTrustTableFilterComposer,
    $$MapUserTrustTableOrderingComposer,
    $$MapUserTrustTableAnnotationComposer,
    $$MapUserTrustTableCreateCompanionBuilder,
    $$MapUserTrustTableUpdateCompanionBuilder,
    (
      MapUserTrustRow,
      BaseReferences<_$AppDatabase, $MapUserTrustTable, MapUserTrustRow>
    ),
    MapUserTrustRow,
    PrefetchHooks Function()>;
typedef $$MapReportTypeConfigsTableCreateCompanionBuilder
    = MapReportTypeConfigsCompanion Function({
  required String typeKey,
  required String name,
  required int defaultTtlHours,
  Value<int> rowid,
});
typedef $$MapReportTypeConfigsTableUpdateCompanionBuilder
    = MapReportTypeConfigsCompanion Function({
  Value<String> typeKey,
  Value<String> name,
  Value<int> defaultTtlHours,
  Value<int> rowid,
});

class $$MapReportTypeConfigsTableFilterComposer
    extends Composer<_$AppDatabase, $MapReportTypeConfigsTable> {
  $$MapReportTypeConfigsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get typeKey => $composableBuilder(
      column: $table.typeKey, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get defaultTtlHours => $composableBuilder(
      column: $table.defaultTtlHours,
      builder: (column) => ColumnFilters(column));
}

class $$MapReportTypeConfigsTableOrderingComposer
    extends Composer<_$AppDatabase, $MapReportTypeConfigsTable> {
  $$MapReportTypeConfigsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get typeKey => $composableBuilder(
      column: $table.typeKey, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get defaultTtlHours => $composableBuilder(
      column: $table.defaultTtlHours,
      builder: (column) => ColumnOrderings(column));
}

class $$MapReportTypeConfigsTableAnnotationComposer
    extends Composer<_$AppDatabase, $MapReportTypeConfigsTable> {
  $$MapReportTypeConfigsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get typeKey =>
      $composableBuilder(column: $table.typeKey, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get defaultTtlHours => $composableBuilder(
      column: $table.defaultTtlHours, builder: (column) => column);
}

class $$MapReportTypeConfigsTableTableManager extends RootTableManager<
    _$AppDatabase,
    $MapReportTypeConfigsTable,
    MapReportTypeConfigRow,
    $$MapReportTypeConfigsTableFilterComposer,
    $$MapReportTypeConfigsTableOrderingComposer,
    $$MapReportTypeConfigsTableAnnotationComposer,
    $$MapReportTypeConfigsTableCreateCompanionBuilder,
    $$MapReportTypeConfigsTableUpdateCompanionBuilder,
    (
      MapReportTypeConfigRow,
      BaseReferences<_$AppDatabase, $MapReportTypeConfigsTable,
          MapReportTypeConfigRow>
    ),
    MapReportTypeConfigRow,
    PrefetchHooks Function()> {
  $$MapReportTypeConfigsTableTableManager(
      _$AppDatabase db, $MapReportTypeConfigsTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MapReportTypeConfigsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MapReportTypeConfigsTableOrderingComposer(
                  $db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MapReportTypeConfigsTableAnnotationComposer(
                  $db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> typeKey = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<int> defaultTtlHours = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MapReportTypeConfigsCompanion(
            typeKey: typeKey,
            name: name,
            defaultTtlHours: defaultTtlHours,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String typeKey,
            required String name,
            required int defaultTtlHours,
            Value<int> rowid = const Value.absent(),
          }) =>
              MapReportTypeConfigsCompanion.insert(
            typeKey: typeKey,
            name: name,
            defaultTtlHours: defaultTtlHours,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$MapReportTypeConfigsTableProcessedTableManager
    = ProcessedTableManager<
        _$AppDatabase,
        $MapReportTypeConfigsTable,
        MapReportTypeConfigRow,
        $$MapReportTypeConfigsTableFilterComposer,
        $$MapReportTypeConfigsTableOrderingComposer,
        $$MapReportTypeConfigsTableAnnotationComposer,
        $$MapReportTypeConfigsTableCreateCompanionBuilder,
        $$MapReportTypeConfigsTableUpdateCompanionBuilder,
        (
          MapReportTypeConfigRow,
          BaseReferences<_$AppDatabase, $MapReportTypeConfigsTable,
              MapReportTypeConfigRow>
        ),
        MapReportTypeConfigRow,
        PrefetchHooks Function()>;
typedef $$MapPacksTableCreateCompanionBuilder = MapPacksCompanion Function({
  required String id,
  required String name,
  required String cells,
  required int cellCount,
  required DateTime downloadedAt,
  Value<DateTime?> lastSyncedAt,
  Value<double?> sizeBytes,
  Value<int> rowid,
});
typedef $$MapPacksTableUpdateCompanionBuilder = MapPacksCompanion Function({
  Value<String> id,
  Value<String> name,
  Value<String> cells,
  Value<int> cellCount,
  Value<DateTime> downloadedAt,
  Value<DateTime?> lastSyncedAt,
  Value<double?> sizeBytes,
  Value<int> rowid,
});

class $$MapPacksTableFilterComposer
    extends Composer<_$AppDatabase, $MapPacksTable> {
  $$MapPacksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get cells => $composableBuilder(
      column: $table.cells, builder: (column) => ColumnFilters(column));

  ColumnFilters<int> get cellCount => $composableBuilder(
      column: $table.cellCount, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get downloadedAt => $composableBuilder(
      column: $table.downloadedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get lastSyncedAt => $composableBuilder(
      column: $table.lastSyncedAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<double> get sizeBytes => $composableBuilder(
      column: $table.sizeBytes, builder: (column) => ColumnFilters(column));
}

class $$MapPacksTableOrderingComposer
    extends Composer<_$AppDatabase, $MapPacksTable> {
  $$MapPacksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get name => $composableBuilder(
      column: $table.name, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get cells => $composableBuilder(
      column: $table.cells, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<int> get cellCount => $composableBuilder(
      column: $table.cellCount, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get downloadedAt => $composableBuilder(
      column: $table.downloadedAt,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get lastSyncedAt => $composableBuilder(
      column: $table.lastSyncedAt,
      builder: (column) => ColumnOrderings(column));

  ColumnOrderings<double> get sizeBytes => $composableBuilder(
      column: $table.sizeBytes, builder: (column) => ColumnOrderings(column));
}

class $$MapPacksTableAnnotationComposer
    extends Composer<_$AppDatabase, $MapPacksTable> {
  $$MapPacksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get cells =>
      $composableBuilder(column: $table.cells, builder: (column) => column);

  GeneratedColumn<int> get cellCount =>
      $composableBuilder(column: $table.cellCount, builder: (column) => column);

  GeneratedColumn<DateTime> get downloadedAt => $composableBuilder(
      column: $table.downloadedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get lastSyncedAt => $composableBuilder(
      column: $table.lastSyncedAt, builder: (column) => column);

  GeneratedColumn<double> get sizeBytes =>
      $composableBuilder(column: $table.sizeBytes, builder: (column) => column);
}

class $$MapPacksTableTableManager extends RootTableManager<
    _$AppDatabase,
    $MapPacksTable,
    MapPackRow,
    $$MapPacksTableFilterComposer,
    $$MapPacksTableOrderingComposer,
    $$MapPacksTableAnnotationComposer,
    $$MapPacksTableCreateCompanionBuilder,
    $$MapPacksTableUpdateCompanionBuilder,
    (MapPackRow, BaseReferences<_$AppDatabase, $MapPacksTable, MapPackRow>),
    MapPackRow,
    PrefetchHooks Function()> {
  $$MapPacksTableTableManager(_$AppDatabase db, $MapPacksTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MapPacksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MapPacksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MapPacksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<String> id = const Value.absent(),
            Value<String> name = const Value.absent(),
            Value<String> cells = const Value.absent(),
            Value<int> cellCount = const Value.absent(),
            Value<DateTime> downloadedAt = const Value.absent(),
            Value<DateTime?> lastSyncedAt = const Value.absent(),
            Value<double?> sizeBytes = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MapPacksCompanion(
            id: id,
            name: name,
            cells: cells,
            cellCount: cellCount,
            downloadedAt: downloadedAt,
            lastSyncedAt: lastSyncedAt,
            sizeBytes: sizeBytes,
            rowid: rowid,
          ),
          createCompanionCallback: ({
            required String id,
            required String name,
            required String cells,
            required int cellCount,
            required DateTime downloadedAt,
            Value<DateTime?> lastSyncedAt = const Value.absent(),
            Value<double?> sizeBytes = const Value.absent(),
            Value<int> rowid = const Value.absent(),
          }) =>
              MapPacksCompanion.insert(
            id: id,
            name: name,
            cells: cells,
            cellCount: cellCount,
            downloadedAt: downloadedAt,
            lastSyncedAt: lastSyncedAt,
            sizeBytes: sizeBytes,
            rowid: rowid,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$MapPacksTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $MapPacksTable,
    MapPackRow,
    $$MapPacksTableFilterComposer,
    $$MapPacksTableOrderingComposer,
    $$MapPacksTableAnnotationComposer,
    $$MapPacksTableCreateCompanionBuilder,
    $$MapPacksTableUpdateCompanionBuilder,
    (MapPackRow, BaseReferences<_$AppDatabase, $MapPacksTable, MapPackRow>),
    MapPackRow,
    PrefetchHooks Function()>;
typedef $$MapOutboxTableCreateCompanionBuilder = MapOutboxCompanion Function({
  Value<int> id,
  required String type,
  required String payload,
  required String clientId,
  Value<String> status,
  Value<String?> rejectCode,
  required DateTime createdAt,
  Value<DateTime?> syncedAt,
});
typedef $$MapOutboxTableUpdateCompanionBuilder = MapOutboxCompanion Function({
  Value<int> id,
  Value<String> type,
  Value<String> payload,
  Value<String> clientId,
  Value<String> status,
  Value<String?> rejectCode,
  Value<DateTime> createdAt,
  Value<DateTime?> syncedAt,
});

class $$MapOutboxTableFilterComposer
    extends Composer<_$AppDatabase, $MapOutboxTable> {
  $$MapOutboxTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get type => $composableBuilder(
      column: $table.type, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get payload => $composableBuilder(
      column: $table.payload, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get clientId => $composableBuilder(
      column: $table.clientId, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnFilters(column));

  ColumnFilters<String> get rejectCode => $composableBuilder(
      column: $table.rejectCode, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnFilters(column));

  ColumnFilters<DateTime> get syncedAt => $composableBuilder(
      column: $table.syncedAt, builder: (column) => ColumnFilters(column));
}

class $$MapOutboxTableOrderingComposer
    extends Composer<_$AppDatabase, $MapOutboxTable> {
  $$MapOutboxTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
      column: $table.id, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get type => $composableBuilder(
      column: $table.type, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get payload => $composableBuilder(
      column: $table.payload, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get clientId => $composableBuilder(
      column: $table.clientId, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get status => $composableBuilder(
      column: $table.status, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<String> get rejectCode => $composableBuilder(
      column: $table.rejectCode, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
      column: $table.createdAt, builder: (column) => ColumnOrderings(column));

  ColumnOrderings<DateTime> get syncedAt => $composableBuilder(
      column: $table.syncedAt, builder: (column) => ColumnOrderings(column));
}

class $$MapOutboxTableAnnotationComposer
    extends Composer<_$AppDatabase, $MapOutboxTable> {
  $$MapOutboxTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get type =>
      $composableBuilder(column: $table.type, builder: (column) => column);

  GeneratedColumn<String> get payload =>
      $composableBuilder(column: $table.payload, builder: (column) => column);

  GeneratedColumn<String> get clientId =>
      $composableBuilder(column: $table.clientId, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<String> get rejectCode => $composableBuilder(
      column: $table.rejectCode, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<DateTime> get syncedAt =>
      $composableBuilder(column: $table.syncedAt, builder: (column) => column);
}

class $$MapOutboxTableTableManager extends RootTableManager<
    _$AppDatabase,
    $MapOutboxTable,
    MapOutboxRow,
    $$MapOutboxTableFilterComposer,
    $$MapOutboxTableOrderingComposer,
    $$MapOutboxTableAnnotationComposer,
    $$MapOutboxTableCreateCompanionBuilder,
    $$MapOutboxTableUpdateCompanionBuilder,
    (
      MapOutboxRow,
      BaseReferences<_$AppDatabase, $MapOutboxTable, MapOutboxRow>
    ),
    MapOutboxRow,
    PrefetchHooks Function()> {
  $$MapOutboxTableTableManager(_$AppDatabase db, $MapOutboxTable table)
      : super(TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MapOutboxTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MapOutboxTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MapOutboxTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback: ({
            Value<int> id = const Value.absent(),
            Value<String> type = const Value.absent(),
            Value<String> payload = const Value.absent(),
            Value<String> clientId = const Value.absent(),
            Value<String> status = const Value.absent(),
            Value<String?> rejectCode = const Value.absent(),
            Value<DateTime> createdAt = const Value.absent(),
            Value<DateTime?> syncedAt = const Value.absent(),
          }) =>
              MapOutboxCompanion(
            id: id,
            type: type,
            payload: payload,
            clientId: clientId,
            status: status,
            rejectCode: rejectCode,
            createdAt: createdAt,
            syncedAt: syncedAt,
          ),
          createCompanionCallback: ({
            Value<int> id = const Value.absent(),
            required String type,
            required String payload,
            required String clientId,
            Value<String> status = const Value.absent(),
            Value<String?> rejectCode = const Value.absent(),
            required DateTime createdAt,
            Value<DateTime?> syncedAt = const Value.absent(),
          }) =>
              MapOutboxCompanion.insert(
            id: id,
            type: type,
            payload: payload,
            clientId: clientId,
            status: status,
            rejectCode: rejectCode,
            createdAt: createdAt,
            syncedAt: syncedAt,
          ),
          withReferenceMapper: (p0) => p0
              .map((e) => (e.readTable(table), BaseReferences(db, table, e)))
              .toList(),
          prefetchHooksCallback: null,
        ));
}

typedef $$MapOutboxTableProcessedTableManager = ProcessedTableManager<
    _$AppDatabase,
    $MapOutboxTable,
    MapOutboxRow,
    $$MapOutboxTableFilterComposer,
    $$MapOutboxTableOrderingComposer,
    $$MapOutboxTableAnnotationComposer,
    $$MapOutboxTableCreateCompanionBuilder,
    $$MapOutboxTableUpdateCompanionBuilder,
    (
      MapOutboxRow,
      BaseReferences<_$AppDatabase, $MapOutboxTable, MapOutboxRow>
    ),
    MapOutboxRow,
    PrefetchHooks Function()>;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$VehiclesTableTableManager get vehicles =>
      $$VehiclesTableTableManager(_db, _db.vehicles);
  $$FuelRecordsTableTableManager get fuelRecords =>
      $$FuelRecordsTableTableManager(_db, _db.fuelRecords);
  $$TripsTableTableManager get trips =>
      $$TripsTableTableManager(_db, _db.trips);
  $$GpsPointsTableTableManager get gpsPoints =>
      $$GpsPointsTableTableManager(_db, _db.gpsPoints);
  $$MaintenanceRecordsTableTableManager get maintenanceRecords =>
      $$MaintenanceRecordsTableTableManager(_db, _db.maintenanceRecords);
  $$SyncQueueTableTableManager get syncQueue =>
      $$SyncQueueTableTableManager(_db, _db.syncQueue);
  $$MapCategoriesTableTableManager get mapCategories =>
      $$MapCategoriesTableTableManager(_db, _db.mapCategories);
  $$MapSpecializationsTableTableManager get mapSpecializations =>
      $$MapSpecializationsTableTableManager(_db, _db.mapSpecializations);
  $$MapPlacesTableTableManager get mapPlaces =>
      $$MapPlacesTableTableManager(_db, _db.mapPlaces);
  $$MapPlaceSpecializationsTableTableManager get mapPlaceSpecializations =>
      $$MapPlaceSpecializationsTableTableManager(
          _db, _db.mapPlaceSpecializations);
  $$MapReviewsTableTableManager get mapReviews =>
      $$MapReviewsTableTableManager(_db, _db.mapReviews);
  $$MapReviewVotesTableTableManager get mapReviewVotes =>
      $$MapReviewVotesTableTableManager(_db, _db.mapReviewVotes);
  $$MapFuelPriceReportsTableTableManager get mapFuelPriceReports =>
      $$MapFuelPriceReportsTableTableManager(_db, _db.mapFuelPriceReports);
  $$MapPlaceEditProposalsTableTableManager get mapPlaceEditProposals =>
      $$MapPlaceEditProposalsTableTableManager(_db, _db.mapPlaceEditProposals);
  $$MapReportsTableTableManager get mapReports =>
      $$MapReportsTableTableManager(_db, _db.mapReports);
  $$MapReportVotesTableTableManager get mapReportVotes =>
      $$MapReportVotesTableTableManager(_db, _db.mapReportVotes);
  $$MapFlagsTableTableManager get mapFlags =>
      $$MapFlagsTableTableManager(_db, _db.mapFlags);
  $$MapModerationActionsTableTableManager get mapModerationActions =>
      $$MapModerationActionsTableTableManager(_db, _db.mapModerationActions);
  $$MapUserTrustTableTableManager get mapUserTrust =>
      $$MapUserTrustTableTableManager(_db, _db.mapUserTrust);
  $$MapReportTypeConfigsTableTableManager get mapReportTypeConfigs =>
      $$MapReportTypeConfigsTableTableManager(_db, _db.mapReportTypeConfigs);
  $$MapPacksTableTableManager get mapPacks =>
      $$MapPacksTableTableManager(_db, _db.mapPacks);
  $$MapOutboxTableTableManager get mapOutbox =>
      $$MapOutboxTableTableManager(_db, _db.mapOutbox);
}
