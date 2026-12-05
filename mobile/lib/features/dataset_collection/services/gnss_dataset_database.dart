
import 'package:sqflite/sqflite.dart';

import '../models/gnss_sample.dart';

class GnssDatasetDatabase {
  GnssDatasetDatabase._();

  static final GnssDatasetDatabase instance =
  GnssDatasetDatabase._();

  static Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;

    final directory = await getDatabasesPath();
    final path = '$directory/gnss_dataset.db';

    _database = await openDatabase(
      path,
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE collection_sessions (
            session_id TEXT PRIMARY KEY,
            started_at_utc TEXT NOT NULL,
            ended_at_utc TEXT,
            source TEXT NOT NULL,
            label TEXT NOT NULL,
            notes TEXT,
            sample_count INTEGER NOT NULL DEFAULT 0
          )
        ''');

        await db.execute('''
          CREATE TABLE gnss_samples (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            session_id TEXT NOT NULL,
            timestamp_utc TEXT NOT NULL,
            latitude REAL NOT NULL,
            longitude REAL NOT NULL,
            altitude REAL NOT NULL,
            horizontal_accuracy REAL NOT NULL,
            altitude_accuracy REAL,
            speed REAL NOT NULL,
            speed_accuracy REAL,
            heading REAL NOT NULL,
            heading_accuracy REAL,
            is_mocked INTEGER NOT NULL DEFAULT 0,
            FOREIGN KEY (session_id)
              REFERENCES collection_sessions(session_id)
              ON DELETE CASCADE
          )
        ''');

        await db.execute('''
          CREATE INDEX idx_gnss_samples_session_time
          ON gnss_samples(session_id, timestamp_utc)
        ''');
      },
    );

    return _database!;
  }


  Future<Map<String, dynamic>> getCollectionSummary() async {
    final db = await database;

    final sessions = await db.query(
      'collection_sessions',
      orderBy: 'started_at_utc DESC',
    );

    final totalSamples = await db.rawQuery(
      'SELECT COUNT(*) AS total FROM gnss_samples',
    );

    return {
      'sessions': sessions,
      'total_samples': totalSamples.first['total'],
    };
  }

  Future<void> createSession({
    required String sessionId,
    required DateTime startedAt,
    required String source,
    required String label,
    String? notes,
  }) async {
    final db = await database;

    await db.insert('collection_sessions', {
      'session_id': sessionId,
      'started_at_utc': startedAt.toUtc().toIso8601String(),
      'ended_at_utc': null,
      'source': source,
      'label': label,
      'notes': notes,
      'sample_count': 0,
    });
  }

  Future<void> insertSample(GnssSample sample) async {
    final db = await database;

    await db.transaction((txn) async {
      await txn.insert(
        'gnss_samples',
        sample.toMap()..remove('id'),
      );

      await txn.rawUpdate(
        '''
        UPDATE collection_sessions
        SET sample_count = sample_count + 1
        WHERE session_id = ?
        ''',
        [sample.sessionId],
      );
    });
  }

  Future<void> endSession({
    required String sessionId,
    required DateTime endedAt,
  }) async {
    final db = await database;

    await db.update(
      'collection_sessions',
      {
        'ended_at_utc': endedAt.toUtc().toIso8601String(),
      },
      where: 'session_id = ?',
      whereArgs: [sessionId],
    );
  }

  Future<List<Map<String, dynamic>>> getSessions() async {
    final db = await database;

    return db.query(
      'collection_sessions',
      orderBy: 'started_at_utc DESC',
    );
  }

  Future<List<GnssSample>> getSamplesForSession(
      String sessionId,
      ) async {
    final db = await database;

    final rows = await db.query(
      'gnss_samples',
      where: 'session_id = ?',
      whereArgs: [sessionId],
      orderBy: 'timestamp_utc ASC',
    );

    return rows.map(GnssSample.fromMap).toList();
  }
}
