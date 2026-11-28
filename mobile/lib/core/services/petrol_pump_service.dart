
import 'package:dio/dio.dart';

import 'petrol_pump_database.dart';

class PetrolPumpService {
  PetrolPumpService({
    Dio? dio,
    PetrolPumpDatabase? database,
  })  : _dio = dio ?? Dio(),
        _database = database ?? PetrolPumpDatabase.instance;

  final Dio _dio;
  final PetrolPumpDatabase _database;

  static const String _overpassUrl =
      'https://overpass-api.de/api/interpreter';

  Future<int> fetchAndSaveNearbyPumps({
    required double latitude,
    required double longitude,
    int radiusInMeters = 10000,
  }) async {
    final query = '''
[out:json][timeout:30];
(
  node["amenity"="fuel"](around:$radiusInMeters,$latitude,$longitude);
  way["amenity"="fuel"](around:$radiusInMeters,$latitude,$longitude);
  relation["amenity"="fuel"](around:$radiusInMeters,$latitude,$longitude);
);
out center;
''';

    final response = await _dio.post(
      _overpassUrl,
      data: {'data': query},
      options: Options(
        contentType: Headers.formUrlEncodedContentType,
        headers: {
          'User-Agent':
          'SignalShieldCargo/1.0 (https://github.com/MuhammadSulemanSharif577/SignalShield-Cargo.git)',
          'Accept': 'application/json',
        },
        sendTimeout: const Duration(seconds: 20),
        receiveTimeout: const Duration(seconds: 40),
      ),
    );

    final elements = response.data['elements'] as List<dynamic>;
    final now = DateTime.now().toUtc().toIso8601String();

    final pumps = <Map<String, dynamic>>[];

    for (final element in elements) {
      final tags = Map<String, dynamic>.from(
        element['tags'] ?? {},
      );

      final center = element['center'];

      final lat = element['lat'] ?? center?['lat'];
      final lon = element['lon'] ?? center?['lon'];

      if (lat == null || lon == null) continue;

      final name = tags['name'] ??
          tags['brand'] ??
          tags['operator'] ??
          'Fuel Station';

      final addressParts = [
        tags['addr:housenumber'],
        tags['addr:street'],
        tags['addr:suburb'],
        tags['addr:city'] ?? tags['addr:town'],
      ].where(
            (part) => part != null && part.toString().isNotEmpty,
      );

      final address = addressParts.join(', ');

      bool hasFuel(String key) =>
          tags['fuel:$key']?.toString().toLowerCase() == 'yes';

      final type = element['type'].toString();
      final osmId = element['id'] as int;

      pumps.add({
        'id': '$type/$osmId',
        'name': name.toString(),
        'brand': tags['brand']?.toString(),
        'latitude': (lat as num).toDouble(),
        'longitude': (lon as num).toDouble(),
        'address': address.isEmpty ? null : address,
        'phone': tags['phone']?.toString(),
        'updated_at': now,
        'osm_type': type,
        'osm_id': osmId,
        'fuel_cng': hasFuel('cng') ? 1 : 0,
        'fuel_petrol': hasFuel('petrol') ? 1 : 0,
        'fuel_diesel': hasFuel('diesel') ? 1 : 0,
        'original_geometry': type,
      });
    }

    await _database.savePetrolPumps(pumps);

    return pumps.length;
  }

  Future<List<Map<String, dynamic>>> getSavedPumps() {
    return _database.getAllPetrolPumps();
  }
}
