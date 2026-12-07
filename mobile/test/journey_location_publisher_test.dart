import 'package:dio/dio.dart';
import 'package:driver_app/features/authentication/services/auth_service.dart';
import 'package:driver_app/features/liveTracking/journey_location_publisher.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';

import 'auth_test_support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Dio dio;
  setUp(() {
    FlutterSecureStorage.setMockInitialValues({'access_token': 'driver-token'});
    dio = Dio(BaseOptions(baseUrl: 'https://example.com/api/v1'));
  });
  tearDown(() => dio.close());

  test('publishes a UTC fix with the assigned journey and throttles repeats', () async {
    final adapter = TestAdapter((request) {
      expect(request.headers['Authorization'], 'Bearer driver-token');
      if (request.method == 'GET') {
        expect(request.uri.path, '/api/v1/tracking/me/journey');
        return (status: 200, body: {'currentJourney': {'id': 'j1'}});
      }
      expect(request.uri.path, '/api/v1/tracking/me/locations');
      expect(request.data, {
        'journeyId': 'j1', 'lat': 6.2, 'lng': 79.5,
        'recordedAt': '2026-12-07T09:00:00.000Z',
        'accuracyMeters': 0.0, 'speedMps': null,
      });
      return (status: 200, body: {'updated': true});
    });
    dio.httpClientAdapter = adapter;
    final auth = AuthService(dio: dio);
    final id = await JourneyLocationPublisher.currentJourneyId(auth);
    final publisher = JourneyLocationPublisher(auth, id!);
    final position = Position(
      latitude: 6.2, longitude: 79.5, timestamp: DateTime.utc(2026, 12, 7, 9),
      accuracy: 0, altitude: 0, altitudeAccuracy: 0, heading: 0,
      headingAccuracy: 0, speed: -1, speedAccuracy: 0,
    );
    expect(await publisher.publish(position), isTrue);
    expect(await publisher.publish(position), isFalse);
    expect(adapter.requests, hasLength(2));
  });

  test('a driver without an active journey has nothing to publish', () async {
    dio.httpClientAdapter = TestAdapter(
      (_) => (status: 200, body: {'currentJourney': null}),
    );
    expect(await JourneyLocationPublisher.currentJourneyId(AuthService(dio: dio)), isNull);
  });
}
