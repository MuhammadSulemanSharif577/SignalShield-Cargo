
import 'package:geolocator/geolocator.dart';

class LocationService {
  /// Checks GPS availability and location permissions.
  Future<void> _checkLocationPermission() async {
    final serviceEnabled =
    await Geolocator.isLocationServiceEnabled();

    if (!serviceEnabled) {
      throw Exception(
        'Location services are disabled. Please enable GPS.',
      );
    }

    LocationPermission permission =
    await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      throw Exception('Location permission was denied.');
    }

    if (permission == LocationPermission.deniedForever) {
      throw Exception(
        'Location permission is permanently denied. '
            'Please enable it in app settings.',
      );
    }
  }

  /// Gets the driver's current GPS position.
  Future<Position> getCurrentLocation() async {
    await _checkLocationPermission();

    return await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
      ),
    );
  }

  /// Continuously receives GPS position updates.
  Stream<Position> getPositionStream() async* {
    await _checkLocationPermission();

    const locationSettings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 5,
    );

    yield* Geolocator.getPositionStream(
      locationSettings: locationSettings,
    );
  }
}
