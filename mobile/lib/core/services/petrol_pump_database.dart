
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';

class PetrolPumpDatabase {
  PetrolPumpDatabase._();

  static final PetrolPumpDatabase instance = PetrolPumpDatabase._();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;

    _database = await _initializeDatabase();
    return _database!;
  }

  Future<Database> _initializeDatabase() async {
    final directory = await getDatabasesPath();
    final path = '$directory/petrol_pumps.db';

    final db = await openDatabase(
      path,
      version: 2,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE petrol_pumps (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            brand TEXT,
            latitude REAL NOT NULL,
            longitude REAL NOT NULL,
            address TEXT,
            phone TEXT,
            updated_at TEXT NOT NULL,
            osm_type TEXT,
            osm_id INTEGER,
            fuel_cng INTEGER,
            fuel_petrol INTEGER,
            fuel_diesel INTEGER,
            original_geometry TEXT
          )
        ''');

        await db.execute('''
          CREATE TABLE app_metadata (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(
            'ALTER TABLE petrol_pumps ADD COLUMN osm_type TEXT',
          );
          await db.execute(
            'ALTER TABLE petrol_pumps ADD COLUMN osm_id INTEGER',
          );
          await db.execute(
            'ALTER TABLE petrol_pumps ADD COLUMN fuel_cng INTEGER',
          );
          await db.execute(
            'ALTER TABLE petrol_pumps ADD COLUMN fuel_petrol INTEGER',
          );
          await db.execute(
            'ALTER TABLE petrol_pumps ADD COLUMN fuel_diesel INTEGER',
          );
          await db.execute(
            'ALTER TABLE petrol_pumps ADD COLUMN original_geometry TEXT',
          );

          await db.execute('''
            CREATE TABLE app_metadata (
              key TEXT PRIMARY KEY,
              value TEXT NOT NULL
            )
          ''');
        }
      },
    );

    await _importNationwideDataset(db);

    return db;
  }

  Future<void> _importNationwideDataset(Database db) async {
    final existing = await db.query(
      'app_metadata',
      where: 'key = ?',
      whereArgs: ['nationwide_fuel_dataset_imported'],
      limit: 1,
    );

    if (existing.isNotEmpty) return;

    print('SignalShield: Importing nationwide fuel stations...');

    final jsonString = await rootBundle.loadString(
      'assets/offline_maps/pakistan_fuel_stations.geojson',
    );

    final data = jsonDecode(jsonString) as Map<String, dynamic>;
    final features = data['features'] as List<dynamic>;

    final now = DateTime.now().toUtc().toIso8601String();

    await db.transaction((txn) async {
      final batch = txn.batch();

      for (final item in features) {
        final feature = Map<String, dynamic>.from(item as Map);
        final properties = Map<String, dynamic>.from(
          feature['properties'] as Map,
        );

        final geometry = Map<String, dynamic>.from(
          feature['geometry'] as Map,
        );

        final coordinates = geometry['coordinates'] as List<dynamic>;

        final osmType = properties['osm_type'].toString();
        final osmId = properties['osm_id'] as int;

        batch.insert(
          'petrol_pumps',
          {
            'id': '$osmType/$osmId',
            'name': properties['name'] ?? 'Fuel Station',
            'brand': properties['brand'],
            'latitude': (coordinates[1] as num).toDouble(),
            'longitude': (coordinates[0] as num).toDouble(),
            'address': properties['address'],
            'phone': null,
            'updated_at': now,
            'osm_type': osmType,
            'osm_id': osmId,
            'fuel_cng': properties['fuel_cng'] == true ? 1 : 0,
            'fuel_petrol': properties['fuel_petrol'] == true ? 1 : 0,
            'fuel_diesel': properties['fuel_diesel'] == true ? 1 : 0,
            'original_geometry': properties['original_geometry'],
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }

      batch.insert(
        'app_metadata',
        {
          'key': 'nationwide_fuel_dataset_imported',
          'value': now,
        },
      );

      await batch.commit(noResult: true);
    });

    print('SignalShield: Nationwide fuel station import completed.');
  }

  Future<void> savePetrolPumps(
      List<Map<String, dynamic>> pumps,
      ) async {
    final db = await database;
    final batch = db.batch();

    for (final pump in pumps) {
      batch.insert(
        'petrol_pumps',
        pump,
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }

    await batch.commit(noResult: true);
  }

  Future<List<Map<String, dynamic>>> getAllPetrolPumps() async {
    final db = await database;
    return db.query('petrol_pumps');
  }

  Future<void> clearPetrolPumps() async {
    final db = await database;
    await db.delete('petrol_pumps');
  }
}
