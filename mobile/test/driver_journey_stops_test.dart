import 'package:dio/dio.dart';
import 'package:driver_app/features/authentication/services/auth_service.dart';
import 'package:driver_app/features/liveTracking/driver_journeys.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'auth_test_support.dart';

Map<String, dynamic> assignment() => {
  'id': 'j1', 'driverId': 'd1', 'route': 'Depot to warehouse',
  'status': 'scheduled', 'plannedAt': '2026-12-07T09:00:00Z',
  'pickup': {'name': 'Depot', 'address': 'North road', 'lat': 34.15, 'lng': 73.22, 'instructions': 'Gate 2'},
  'delivery': {'name': 'Warehouse', 'address': 'South road', 'lat': 33.99, 'lng': 72.93, 'instructions': 'Bay 4'},
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('directions use exact coordinates and legacy records have no stops', () {
    final journey = DriverJourney.fromJson(assignment());
    expect(journey.pickup?.instructions, 'Gate 2');
    expect(journey.delivery?.directions.queryParameters['destination'], '33.99,72.93');
    expect(DriverJourney.fromJson({...assignment(), 'pickup': null}).hasStops, isFalse);
    expect(() => DriverJourneyStop.fromJson({
      'name': 'Depot', 'address': 'North road', 'lat': 91, 'lng': 73.22, 'instructions': '',
    }), throwsFormatException);
  });

  test('offline fallback is driver scoped and never used after a permission error', () async {
    FlutterSecureStorage.setMockInitialValues({'access_token': 'driver-token'});
    final dio = Dio(BaseOptions(baseUrl: 'https://example.com/api/v1'));
    addTearDown(dio.close);
    var response = 'online';
    dio.httpClientAdapter = TestAdapter((request) {
      if (response == 'offline') {
        throw DioException(requestOptions: request, type: DioExceptionType.connectionError);
      }
      if (response == 'forbidden') {
        return (status: 403, body: {'message': 'Forbidden'});
      }
      return (status: 200, body: [assignment()]);
    });
    final service = DriverJourneyService(AuthService(dio: dio));
    expect((await service.assignments('d1')).offline, isFalse);
    response = 'offline';
    final cached = await service.assignments('d1');
    expect(cached.offline, isTrue);
    expect(cached.journeys.single.delivery?.instructions, 'Bay 4');
    await expectLater(service.assignments('d2'), throwsA(isA<AuthApiException>()));
    response = 'forbidden';
    await expectLater(service.assignments('d1'), throwsA(isA<AuthApiException>()));
  });
}
