
import 'dart:async';
import 'dart:convert';
import 'dart:io';

class RouteResult {
  final List<List<double>> coordinates;
  final double distanceMeters;
  final double durationSeconds;

  const RouteResult({
    required this.coordinates,
    required this.distanceMeters,
    required this.durationSeconds,
  });

  double get distanceKilometers => distanceMeters / 1000;
}

class RouteService {
  static const String _baseUrl = 'router.project-osrm.org';

  Future<RouteResult> getDrivingRoute({
    required double startLatitude,
    required double startLongitude,
    required double destinationLatitude,
    required double destinationLongitude,
  }) async {
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15);

    try {
      final path =
          '/route/v1/driving/'
          '$startLongitude,$startLatitude;'
          '$destinationLongitude,$destinationLatitude';

      final uri = Uri.https(
        _baseUrl,
        path,
        {
          'overview': 'full',
          'geometries': 'geojson',
          'steps': 'false',
        },
      );

      final request = await client.getUrl(uri).timeout(
        const Duration(seconds: 20),
      );

      request.headers.set(
        HttpHeaders.acceptHeader,
        'application/json',
      );

      final response = await request.close().timeout(
        const Duration(seconds: 20),
      );

      final responseBody =
      await utf8.decoder.bind(response).join();

      if (response.statusCode != 200) {
        throw Exception(
          'Routing server returned HTTP ${response.statusCode}',
        );
      }

      final data =
      jsonDecode(responseBody) as Map<String, dynamic>;

      if (data['code'] != 'Ok') {
        throw Exception(
          'No driving route found: ${data['code']}',
        );
      }

      final routes = data['routes'] as List<dynamic>;

      if (routes.isEmpty) {
        throw Exception('No route was found.');
      }

      final route = routes.first as Map<String, dynamic>;

      final geometry =
      route['geometry'] as Map<String, dynamic>;

      final rawCoordinates =
      geometry['coordinates'] as List<dynamic>;

      final coordinates = rawCoordinates.map((point) {
        final pair = point as List<dynamic>;

        return [
          (pair[0] as num).toDouble(),
          (pair[1] as num).toDouble(),
        ];
      }).toList();

      return RouteResult(
        coordinates: coordinates,
        distanceMeters:
        (route['distance'] as num).toDouble(),
        durationSeconds:
        (route['duration'] as num).toDouble(),
      );
    } on SocketException {
      throw Exception(
        'No internet connection. Unable to calculate online route.',
      );
    } on TimeoutException {
      throw Exception(
        'Routing request timed out. Please try again.',
      );
    } finally {
      client.close(force: true);
    }
  }
}
