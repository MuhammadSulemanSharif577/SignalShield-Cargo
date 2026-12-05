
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
      version: 1,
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
          CREATE INDEX idx_raw_epochs_session
          ON raw_gnss_epochs(session_id)
        ''');

        batch.execute('''
          CREATE INDEX idx_raw_measurements_epoch
          ON raw_gnss_measurements(epoch_id)
        ''');

        await batch.commit(noResult: true);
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
          'clock_time_nanos': _asInt(clock['time_nanos']),
          'full_bias_nanos': _asInt(clock['full_bias_nanos']),
          'bias_nanos': _asDouble(clock['bias_nanos']),
          'drift_nanos_per_second':
          _asDouble(clock['drift_nanos_per_second']),
          'hardware_clock_discontinuity_count':
          _asInt(clock['hardware_clock_discontinuity_count']),
          'measurement_count': event.measurementCount,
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
