
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

import '../models/gnss_measurement.dart';

class GnssRawDatabase {
  GnssRawDatabase._();

  static final GnssRawDatabase instance = GnssRawDatabase._();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;

    _database = await _initializeDatabase();
    return _database!;
  }


  Future<Database> _initializeDatabase() async {
    final databasePath = await getDatabasesPath();
    final path = join(databasePath, 'gnss_raw_measurements.db');

    return openDatabase(
      path,
      version: 3,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
      onCreate: (db, version) async {
        final batch = db.batch();

        batch.execute('''
        CREATE TABLE raw_collection_sessions (
          session_id TEXT PRIMARY KEY,
          start_time TEXT NOT NULL,
          end_time TEXT,
          status TEXT NOT NULL DEFAULT 'active'
        )
      ''');

        batch.execute('''
        CREATE TABLE raw_gnss_epochs (
          epoch_id INTEGER PRIMARY KEY AUTOINCREMENT,
          session_id TEXT NOT NULL,
          timestamp TEXT NOT NULL,
          clock_time_nanos INTEGER,
          full_bias_nanos INTEGER,
          bias_nanos REAL,
          drift_nanos_per_second REAL,
          hardware_clock_discontinuity_count INTEGER,
          measurement_count INTEGER NOT NULL,
          event_elapsed_realtime_nanos INTEGER,
          location_elapsed_realtime_nanos INTEGER,
          location_timestamp_ms INTEGER,
          location_latitude REAL,
          location_longitude REAL,
          location_altitude REAL,
          location_horizontal_accuracy_m REAL,
          location_speed_mps REAL,
          location_speed_accuracy_mps REAL,
          location_satellite_count INTEGER,
          location_time_difference_nanos INTEGER,
          FOREIGN KEY (session_id)
            REFERENCES raw_collection_sessions(session_id)
            ON DELETE CASCADE
        )
      ''');

        batch.execute('''
        CREATE TABLE raw_gnss_measurements (
          measurement_id INTEGER PRIMARY KEY AUTOINCREMENT,
          epoch_id INTEGER NOT NULL,
          svid INTEGER NOT NULL,
          constellation_type INTEGER NOT NULL,
          time_offset_nanos REAL NOT NULL,
          state INTEGER NOT NULL,
          cn0_db_hz REAL NOT NULL,
          pseudorange_rate_mps REAL NOT NULL,
          pseudorange_rate_uncertainty_mps REAL NOT NULL,
          accumulated_delta_range_state INTEGER NOT NULL,
          accumulated_delta_range_m REAL NOT NULL,
          accumulated_delta_range_uncertainty_m REAL NOT NULL,
          carrier_frequency_hz REAL,
          received_sv_time_nanos INTEGER NOT NULL,
          received_sv_time_uncertainty_nanos INTEGER NOT NULL,
          multipath_indicator INTEGER NOT NULL,
          FOREIGN KEY (epoch_id)
            REFERENCES raw_gnss_epochs(epoch_id)
            ON DELETE CASCADE
        )
      ''');

        batch.execute('''
        CREATE TABLE raw_gnss_upload_acknowledgements (
          epoch_id INTEGER PRIMARY KEY,
          acknowledged_at TEXT NOT NULL,
          FOREIGN KEY (epoch_id)
            REFERENCES raw_gnss_epochs(epoch_id)
            ON DELETE CASCADE
        )
      ''');

        batch.execute('''
        CREATE INDEX idx_raw_epochs_session
        ON raw_gnss_epochs(session_id)
      ''');

        batch.execute('''
        CREATE INDEX idx_raw_measurements_epoch
        ON raw_gnss_measurements(epoch_id)
      ''');

        await batch.commit(noResult: true);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('''
          ALTER TABLE raw_gnss_epochs
          ADD COLUMN event_elapsed_realtime_nanos INTEGER
        ''');

          await db.execute('''
          ALTER TABLE raw_gnss_epochs
          ADD COLUMN location_elapsed_realtime_nanos INTEGER
        ''');

          await db.execute('''
          ALTER TABLE raw_gnss_epochs
          ADD COLUMN location_timestamp_ms INTEGER
        ''');

          await db.execute('''
          ALTER TABLE raw_gnss_epochs
          ADD COLUMN location_latitude REAL
        ''');

          await db.execute('''
          ALTER TABLE raw_gnss_epochs
          ADD COLUMN location_longitude REAL
        ''');

          await db.execute('''
          ALTER TABLE raw_gnss_epochs
          ADD COLUMN location_altitude REAL
        ''');

          await db.execute('''
          ALTER TABLE raw_gnss_epochs
          ADD COLUMN location_horizontal_accuracy_m REAL
        ''');

          await db.execute('''
          ALTER TABLE raw_gnss_epochs
          ADD COLUMN location_speed_mps REAL
        ''');

          await db.execute('''
          ALTER TABLE raw_gnss_epochs
          ADD COLUMN location_speed_accuracy_mps REAL
        ''');

          await db.execute('''
          ALTER TABLE raw_gnss_epochs
          ADD COLUMN location_satellite_count INTEGER
        ''');

          await db.execute('''
          ALTER TABLE raw_gnss_epochs
          ADD COLUMN location_time_difference_nanos INTEGER
        ''');
        }

        if (oldVersion < 3) {
          await db.execute('''
          CREATE TABLE raw_gnss_upload_acknowledgements (
            epoch_id INTEGER PRIMARY KEY,
            acknowledged_at TEXT NOT NULL,
            FOREIGN KEY (epoch_id)
              REFERENCES raw_gnss_epochs(epoch_id)
              ON DELETE CASCADE
          )
        ''');
        }
      },
    );
  }


  // Creates a new raw GNSS collection session.
  Future<String> createSession() async {
    final db = await database;

    final sessionId =
        'raw_gnss_${DateTime.now().microsecondsSinceEpoch}';

    await db.insert('raw_collection_sessions', {
      'session_id': sessionId,
      'start_time': DateTime.now().toUtc().toIso8601String(),
      'status': 'active',
    });

    return sessionId;
  }

  // Saves one complete receiver event and its satellite measurements.
  Future<void> insertEvent({
    required String sessionId,
    required GnssMeasurementEvent event,
    Map<String, dynamic>? location,
    int? locationElapsedRealtimeNanos,
    int? locationTimeDifferenceNanos,
  }) async {
    final db = await database;

    final timestamp = DateTime.now().toUtc().toIso8601String();
    final clock = event.clock;

    await db.transaction((transaction) async {
      final epochId = await transaction.insert(
        'raw_gnss_epochs',
        {
          'session_id': sessionId,
          'timestamp': timestamp,

          'event_elapsed_realtime_nanos':
          event.elapsedRealtimeNanos,

          'clock_time_nanos': _asInt(clock['time_nanos']),
          'full_bias_nanos': _asInt(clock['full_bias_nanos']),
          'bias_nanos': _asDouble(clock['bias_nanos']),
          'drift_nanos_per_second':
          _asDouble(clock['drift_nanos_per_second']),
          'hardware_clock_discontinuity_count':
          _asInt(clock['hardware_clock_discontinuity_count']),

          'measurement_count': event.measurementCount,

          // Associated phone location.
          'location_elapsed_realtime_nanos':
          locationElapsedRealtimeNanos,

          'location_timestamp_ms':
          _asInt(location?['timestamp_ms']),

          'location_latitude':
          _asDouble(location?['latitude']),

          'location_longitude':
          _asDouble(location?['longitude']),

          'location_altitude':
          _asDouble(location?['altitude']),

          'location_horizontal_accuracy_m':
          _asDouble(location?['horizontal_accuracy_m']),

          'location_speed_mps':
          _asDouble(location?['speed_mps']),

          'location_speed_accuracy_mps':
          _asDouble(location?['speed_accuracy_mps']),

          'location_satellite_count':
          _asInt(location?['satellite_count']),

          'location_time_difference_nanos':
          locationTimeDifferenceNanos,
        },
      );

      for (final measurement in event.measurements) {
        await transaction.insert(
          'raw_gnss_measurements',
          {
            'epoch_id': epochId,
            'svid': measurement.svid,
            'constellation_type': measurement.constellationType,
            'time_offset_nanos': measurement.timeOffsetNanos,
            'state': measurement.state,
            'cn0_db_hz': measurement.cn0DbHz,
            'pseudorange_rate_mps': measurement.pseudorangeRateMps,
            'pseudorange_rate_uncertainty_mps':
            measurement.pseudorangeRateUncertaintyMps,
            'accumulated_delta_range_state':
            measurement.accumulatedDeltaRangeState,
            'accumulated_delta_range_m':
            measurement.accumulatedDeltaRangeMeters,
            'accumulated_delta_range_uncertainty_m':
            measurement.accumulatedDeltaRangeUncertaintyMeters,
            'carrier_frequency_hz': measurement.carrierFrequencyHz,
            'received_sv_time_nanos': measurement.receivedSvTimeNanos,
            'received_sv_time_uncertainty_nanos':
            measurement.receivedSvTimeUncertaintyNanos,
            'multipath_indicator': measurement.multipathIndicator,
          },
        );
      }
    });
  }

  // Ends a collection session.
  Future<void> endSession(String sessionId) async {
    final db = await database;

    await db.update(
      'raw_collection_sessions',
      {
        'end_time': DateTime.now().toUtc().toIso8601String(),
        'status': 'completed',
      },
      where: 'session_id = ?',
      whereArgs: [sessionId],
    );
  }

  // Retrieves all collection sessions.
  // Retrieves all collection sessions with their saved record counts.
  Future<List<Map<String, dynamic>>> getSessions() async {
    final db = await database;

    return db.rawQuery('''
    SELECT
      s.session_id,
      s.start_time,
      s.end_time,
      s.status,
      COUNT(DISTINCT e.epoch_id) AS total_epochs,
      COUNT(m.measurement_id) AS total_measurements
    FROM raw_collection_sessions s
    LEFT JOIN raw_gnss_epochs e
      ON s.session_id = e.session_id
    LEFT JOIN raw_gnss_measurements m
      ON e.epoch_id = m.epoch_id
    GROUP BY
      s.session_id,
      s.start_time,
      s.end_time,
      s.status
    ORDER BY s.start_time DESC
  ''');
  }



  // Retrieves all epoch and satellite measurement records for CSV export.
  Future<List<Map<String, dynamic>>> getSessionExportRows(
      String sessionId,
      ) async {
    final db = await database;

    return db.rawQuery(
      '''
      SELECT
        e.session_id,
        e.epoch_id,
        e.timestamp,
        e.clock_time_nanos,
        e.full_bias_nanos,
        e.bias_nanos,
        e.drift_nanos_per_second,
        e.hardware_clock_discontinuity_count,
        e.measurement_count,
        m.svid,
        m.constellation_type,
        m.time_offset_nanos,
        m.state,
        m.cn0_db_hz,
        m.pseudorange_rate_mps,
        m.pseudorange_rate_uncertainty_mps,
        m.accumulated_delta_range_state,
        m.accumulated_delta_range_m,
        m.accumulated_delta_range_uncertainty_m,
        m.carrier_frequency_hz,
        m.received_sv_time_nanos,
        m.received_sv_time_uncertainty_nanos,
        m.multipath_indicator
      FROM raw_gnss_epochs e
      LEFT JOIN raw_gnss_measurements m
        ON e.epoch_id = m.epoch_id
      WHERE e.session_id = ?
      ORDER BY e.timestamp ASC, e.epoch_id ASC, m.measurement_id ASC
      ''',
      [sessionId],
    );
  }





  // Retrieves the start time of a local collection session.
  Future<String?> getSessionStartTime(String sessionId) async {
    final db = await database;

    final result = await db.query(
      'raw_collection_sessions',
      columns: ['start_time'],
      where: 'session_id = ?',
      whereArgs: [sessionId],
      limit: 1,
    );

    if (result.isEmpty) return null;

    return result.first['start_time'] as String?;
  }

  // Retrieves up to [limit] epochs that have not been acknowledged
  // by the backend, including their satellite measurements.
  Future<List<Map<String, dynamic>>> getPendingEpochBatch({
    required String sessionId,
    int limit = 50,
  }) async {
    final db = await database;

    final epochs = await db.rawQuery(
      '''
      SELECT e.*
      FROM raw_gnss_epochs e
      WHERE e.session_id = ?
        AND NOT EXISTS (
          SELECT 1
          FROM raw_gnss_upload_acknowledgements a
          WHERE a.epoch_id = e.epoch_id
        )
      ORDER BY e.epoch_id ASC
      LIMIT ?
      ''',
      [sessionId, limit],
    );

    if (epochs.isEmpty) return [];

    final result = <Map<String, dynamic>>[];

    for (final epoch in epochs) {
      final epochId = (epoch['epoch_id'] as num).toInt();

      final measurements = await db.query(
        'raw_gnss_measurements',
        where: 'epoch_id = ?',
        whereArgs: [epochId],
        orderBy: 'measurement_id ASC',
      );

      result.add({
        'clientEpochId': epochId,
        'timestamp': epoch['timestamp'],
        'clockTimeNanos': epoch['clock_time_nanos'],
        'fullBiasNanos': epoch['full_bias_nanos'],
        'biasNanos': epoch['bias_nanos'],
        'driftNanosPerSecond':
        epoch['drift_nanos_per_second'],
        'hardwareClockDiscontinuityCount':
        epoch['hardware_clock_discontinuity_count'],
        'eventElapsedRealtimeNanos':
        epoch['event_elapsed_realtime_nanos'],
        'locationElapsedRealtimeNanos':
        epoch['location_elapsed_realtime_nanos'],
        'locationTimestampMs':
        epoch['location_timestamp_ms'],
        'locationLatitude': epoch['location_latitude'],
        'locationLongitude': epoch['location_longitude'],
        'locationAltitude': epoch['location_altitude'],
        'locationHorizontalAccuracyM':
        epoch['location_horizontal_accuracy_m'],
        'locationSpeedMps': epoch['location_speed_mps'],
        'locationSpeedAccuracyMps':
        epoch['location_speed_accuracy_mps'],
        'locationSatelliteCount':
        epoch['location_satellite_count'],
        'locationTimeDifferenceNanos':
        epoch['location_time_difference_nanos'],
        'measurements': measurements.map((measurement) {
          return {
            'svid': measurement['svid'],
            'constellationType':
            measurement['constellation_type'],
            'timeOffsetNanos': measurement['time_offset_nanos'],
            'state': measurement['state'],
            'cn0DbHz': measurement['cn0_db_hz'],
            'pseudorangeRateMps':
            measurement['pseudorange_rate_mps'],
            'pseudorangeRateUncertaintyMps':
            measurement['pseudorange_rate_uncertainty_mps'],
            'accumulatedDeltaRangeState':
            measurement['accumulated_delta_range_state'],
            'accumulatedDeltaRangeM':
            measurement['accumulated_delta_range_m'],
            'accumulatedDeltaRangeUncertaintyM':
            measurement['accumulated_delta_range_uncertainty_m'],
            'carrierFrequencyHz':
            measurement['carrier_frequency_hz'],
            'receivedSvTimeNanos':
            measurement['received_sv_time_nanos'],
            'receivedSvTimeUncertaintyNanos':
            measurement['received_sv_time_uncertainty_nanos'],
            'multipathIndicator':
            measurement['multipath_indicator'],
          };
        }).toList(),
      });
    }

    return result;
  }

  // Marks backend-confirmed epochs as acknowledged.
  // Existing GNSS records are never deleted.
  Future<void> acknowledgeUploadedEpochs(
      List<int> epochIds,
      ) async {
    if (epochIds.isEmpty) return;

    final db = await database;
    final acknowledgedAt =
    DateTime.now().toUtc().toIso8601String();

    await db.transaction((transaction) async {
      final batch = transaction.batch();

      for (final epochId in epochIds) {
        batch.insert(
          'raw_gnss_upload_acknowledgements',
          {
            'epoch_id': epochId,
            'acknowledged_at': acknowledgedAt,
          },
          conflictAlgorithm: ConflictAlgorithm.ignore,
        );
      }

      await batch.commit(noResult: true);
    });
  }



  // Retrieves the number of epochs and satellite measurements.
  Future<Map<String, int>> getSessionSummary(
      String sessionId,
      ) async {
    final db = await database;

    final epochResult = await db.rawQuery(
      '''
      SELECT COUNT(*) AS total
      FROM raw_gnss_epochs
      WHERE session_id = ?
      ''',
      [sessionId],
    );

    final measurementResult = await db.rawQuery(
      '''
      SELECT COUNT(*) AS total
      FROM raw_gnss_measurements
      WHERE epoch_id IN (
        SELECT epoch_id
        FROM raw_gnss_epochs
        WHERE session_id = ?
      )
      ''',
      [sessionId],
    );

    return {
      'epochs': (epochResult.first['total'] as num).toInt(),
      'measurements':
      (measurementResult.first['total'] as num).toInt(),
    };
  }

  static int? _asInt(dynamic value) {
    return value is num ? value.toInt() : null;
  }

  static double? _asDouble(dynamic value) {
    return value is num ? value.toDouble() : null;
  }
}
