
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

class OfflineMapService {
  static const String _assetPath =
      'assets/offline_maps/pakistan.pmtiles';

  Future<File> getPakistanMapFile() async {
    final directory = await getExternalStorageDirectory();

    if (directory == null) {
      throw Exception(
        'Android external storage is unavailable.',
      );
    }

    final mapDirectory = Directory(
      '${directory.path}/offline_maps',
    );

    await mapDirectory.create(recursive: true);

    final file = File(
      '${mapDirectory.path}/pakistan.pmtiles',
    );

    // Restore the bundled map if the stored file is missing.
    if (!await file.exists()) {
      await _restoreBundledMap(file);
    }

    // Verify that the restored file is usable.
    if (!await file.exists() || await file.length() == 0) {
      throw Exception(
        'Pakistan PMTiles file could not be restored.',
      );
    }

    return file;
  }

  Future<void> _restoreBundledMap(File destination) async {
    final byteData = await rootBundle.load(_assetPath);

    final bytes = byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );

    await destination.writeAsBytes(
      bytes,
      flush: true,
    );
  }
}
