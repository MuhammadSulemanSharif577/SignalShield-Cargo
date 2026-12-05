
import 'dart:io';

import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import 'gnss_raw_database.dart';

class GnssCsvExportService {
  GnssCsvExportService({
    GnssRawDatabase? database,
  }) : _database = database ?? GnssRawDatabase.instance;

  final GnssRawDatabase _database;

  static const List<String> _headers = [
    'session_id',
    'epoch_id',
    'timestamp_utc',
    'clock_time_nanos',
    'full_bias_nanos',
    'bias_nanos',
    'drift_nanos_per_second',
    'hardware_clock_discontinuity_count',
    'epoch_measurement_count',
    'svid',
    'constellation_type',
    'time_offset_nanos',
    'state',
    'cn0_db_hz',
    'pseudorange_rate_mps',
    'pseudorange_rate_uncertainty_mps',
    'accumulated_delta_range_state',
    'accumulated_delta_range_m',
    'accumulated_delta_range_uncertainty_m',
    'carrier_frequency_hz',
    'received_sv_time_nanos',
    'received_sv_time_uncertainty_nanos',
    'multipath_indicator',
  ];

  String _escapeCsvValue(dynamic value) {
    if (value == null) return '';

    final text = value.toString();
    final escaped = text.replaceAll('"', '""');

    return '"$escaped"';
  }

  Future<File> generateCsv(String sessionId) async {
    final rows = await _database.getSessionExportRows(sessionId);

    if (rows.isEmpty) {
      throw Exception('No GNSS records found for this session.');
    }

    final buffer = StringBuffer();

    buffer.writeln(
      _headers.map(_escapeCsvValue).join(','),
    );

    for (final row in rows) {
      final values = [
        row['session_id'],
        row['epoch_id'],
        row['timestamp'],
        row['clock_time_nanos'],
        row['full_bias_nanos'],
        row['bias_nanos'],
        row['drift_nanos_per_second'],
        row['hardware_clock_discontinuity_count'],
        row['measurement_count'],
        row['svid'],
        row['constellation_type'],
        row['time_offset_nanos'],
        row['state'],
        row['cn0_db_hz'],
        row['pseudorange_rate_mps'],
        row['pseudorange_rate_uncertainty_mps'],
        row['accumulated_delta_range_state'],
        row['accumulated_delta_range_m'],
        row['accumulated_delta_range_uncertainty_m'],
        row['carrier_frequency_hz'],
        row['received_sv_time_nanos'],
        row['received_sv_time_uncertainty_nanos'],
        row['multipath_indicator'],
      ];

      buffer.writeln(
        values.map(_escapeCsvValue).join(','),
      );
    }

    final directory = await getTemporaryDirectory();

    final safeSessionId = sessionId.replaceAll(
      RegExp(r'[^a-zA-Z0-9_-]'),
      '_',
    );

    final filePath = path.join(
      directory.path,
      '${safeSessionId}_raw_gnss.csv',
    );

    final file = File(filePath);

    // UTF-8 BOM improves compatibility with spreadsheet applications.
    await file.writeAsBytes(
      [0xEF, 0xBB, 0xBF, ...buffer.toString().codeUnits],
      flush: true,
    );

    return file;
  }

  Future<void> shareCsv(String sessionId) async {
    final file = await generateCsv(sessionId);

    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile(
            file.path,
            mimeType: 'text/csv',
          ),
        ],
        subject: 'Raw GNSS Dataset - $sessionId',
        text: 'Raw GNSS measurements collected by SignalShield Cargo.',
      ),
    );
  }
}
