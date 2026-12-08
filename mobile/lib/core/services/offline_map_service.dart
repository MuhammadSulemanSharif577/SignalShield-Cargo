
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

    // A previous build may have cached an LFS pointer instead of the archive.
    if (!await _isPmtiles(file)) {
      await _restoreBundledMap(file);
    }
    return file;
  }

  static bool _hasHeader(List<int> bytes) =>
      bytes.length >= 8 && String.fromCharCodes(bytes.take(7)) == 'PMTiles' && bytes[7] == 3;

  Future<bool> _isPmtiles(File file) async {
    if (!await file.exists() || await file.length() <= 127) return false;
    final handle = await file.open();
    try {
      return _hasHeader(await handle.read(8));
    } finally {
      await handle.close();
    }
  }

  Future<void> _restoreBundledMap(File destination) async {
    final byteData = await rootBundle.load(_assetPath);

    final bytes = byteData.buffer.asUint8List(
      byteData.offsetInBytes,
      byteData.lengthInBytes,
    );

    if (bytes.length <= 127 || !_hasHeader(bytes)) {
      throw StateError('The Pakistan map bundle is invalid. On the development computer, fetch the Git LFS map asset and rebuild the app.');
    }
    final staging = await destination.parent.createTemp('map-');
    try {
      final archive = await File('${staging.path}/pakistan.pmtiles').writeAsBytes(bytes, flush: true);
      await archive.rename(destination.path);
    } finally {
      await staging.delete(recursive: true);
    }
  }
}
