import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/network/api_config.dart';
import '../authentication/services/auth_service.dart';
import '../authentication/viewmodels/auth_viewmodel.dart';

class DriverJourneyStop {
  const DriverJourneyStop(this.name, this.address, this.lat, this.lng, this.instructions);

  final String name;
  final String address;
  final double lat;
  final double lng;
  final String instructions;

  static DriverJourneyStop? fromJson(Object? value) {
    if (value == null) return null;
    if (value case {
      'name': final String name,
      'address': final String address,
      'lat': final num lat,
      'lng': final num lng,
      'instructions': final String instructions,
    } when name.trim().isNotEmpty && address.trim().isNotEmpty &&
        lat.isFinite && lng.isFinite && lat.abs() <= 90 && lng.abs() <= 180) {
      return DriverJourneyStop(name, address, lat.toDouble(), lng.toDouble(), instructions);
    }
    throw const FormatException('Invalid journey stop.');
  }

  Uri get directions => Uri.https('www.google.com', '/maps/dir/', {
    'api': '1', 'destination': '$lat,$lng', 'travelmode': 'driving',
  });
}

class DriverJourney {
  const DriverJourney({
    required this.id,
    required this.route,
    required this.status,
    required this.plannedAt,
    required this.vehicle,
    this.pickup,
    this.delivery,
  });

  final String id;
  final String route;
  final String status;
  final DateTime plannedAt;
  final String vehicle;
  final DriverJourneyStop? pickup;
  final DriverJourneyStop? delivery;

  bool get isOngoing => status == 'active' || status == 'delayed';
  bool get isScheduled => status == 'scheduled';
  bool get hasStops => pickup != null && delivery != null;

  factory DriverJourney.fromJson(Object? value) {
    if (value case {
      'id': final String id,
      'route': final String route,
      'status': final String status,
      'plannedAt': final String planned,
    }) {
      final date = DateTime.tryParse(planned);
      if (date != null && id.isNotEmpty) {
        return DriverJourney(
          id: id,
          route: route,
          status: status,
          plannedAt: date,
          vehicle: value['vehicleRegistration'] as String? ?? 'Vehicle assigned',
          pickup: DriverJourneyStop.fromJson(value['pickup']),
          delivery: DriverJourneyStop.fromJson(value['delivery']),
        );
      }
    }
    throw const FormatException('Invalid journey response.');
  }
}

enum DriverJourneyAction { start, complete }

typedef DriverAssignments = ({List<DriverJourney> journeys, bool offline});

class DriverJourneyService {
  DriverJourneyService(this._auth, {FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  final AuthService _auth;
  final FlutterSecureStorage _storage;

  String _cacheKey(String driverId) => 'journey_assignments_v1:$driverId';

  Future<DriverAssignments> assignments(String driverId) async {
    final key = _cacheKey(driverId);
    try {
      final data = await _auth.getJsonList(ApiConfig.journeyAssignmentsEndpoint);
      if (data.any((item) => item is! Map || item['driverId'] != driverId)) {
        throw const FormatException('The assignment does not belong to this driver.');
      }
      final journeys = data.map(DriverJourney.fromJson).toList(growable: false);
      try {
        await _storage.write(key: key, value: jsonEncode(data));
      } catch (_) {
        // Online assignments still work if Android storage is unavailable.
      }
      return (journeys: journeys, offline: false);
    } on AuthApiException catch (error) {
      // Never use a cache after an authorization or server rejection.
      if (error.statusCode != null) {
        if (error.statusCode == 401 || error.statusCode == 403) {
          try {
            await _storage.delete(key: key);
          } catch (_) {
            // Preserve the authorization error.
          }
        }
        rethrow;
      }
      try {
        final cached = await _storage.read(key: key);
        if (cached != null) {
          final data = jsonDecode(cached);
          if (data is List<dynamic>) {
            return (journeys: data.map(DriverJourney.fromJson).toList(growable: false), offline: true);
          }
        }
      } catch (_) {
        // Report the original network error if the cache cannot be read.
      }
      rethrow;
    }
  }

  Future<DriverJourney> transition(String id, DriverJourneyAction action, {String? driverId}) async {
    final response = await _auth.postJson(
      '${ApiConfig.journeyAssignmentsEndpoint}/${Uri.encodeComponent(id)}/status',
      {'action': action.name},
    );
    final journey = DriverJourney.fromJson(response);
    if (journey.id != id ||
        (action == DriverJourneyAction.start ? !journey.isOngoing : journey.status != 'completed')) {
      throw const FormatException('The server did not confirm the journey action.');
    }
    if (driverId != null) {
      try {
        await _storage.delete(key: _cacheKey(driverId));
      } catch (_) {
        // The server already accepted the transition.
      }
    }
    return journey;
  }
}

final driverJourneyServiceProvider = Provider(
  (ref) => DriverJourneyService(ref.watch(authServiceProvider)),
);

final driverAssignmentsProvider = FutureProvider.autoDispose((ref) async {
  final driverId = ref.watch(authViewModelProvider.select((auth) => auth.valueOrNull?.driverId));
  if (driverId == null) return (journeys: <DriverJourney>[], offline: false);
  return ref.watch(driverJourneyServiceProvider).assignments(driverId);
});
