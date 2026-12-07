import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_config.dart';
import '../authentication/services/auth_service.dart';
import '../authentication/viewmodels/auth_viewmodel.dart';

class DriverJourney {
  const DriverJourney({
    required this.id,
    required this.route,
    required this.status,
    required this.plannedAt,
    required this.vehicle,
  });

  final String id;
  final String route;
  final String status;
  final DateTime plannedAt;
  final String vehicle;

  bool get isOngoing => status == 'active' || status == 'delayed';
  bool get isScheduled => status == 'scheduled';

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
        );
      }
    }
    throw const FormatException('Invalid journey response.');
  }
}

enum DriverJourneyAction { start, complete }

class DriverJourneyService {
  DriverJourneyService(this._auth);

  final AuthService _auth;

  Future<List<DriverJourney>> assignments() async {
    final data = await _auth.getJsonList(ApiConfig.journeyAssignmentsEndpoint);
    return data.map(DriverJourney.fromJson).toList(growable: false);
  }

  Future<DriverJourney> transition(String id, DriverJourneyAction action) async {
    final response = await _auth.postJson(
      '${ApiConfig.journeyAssignmentsEndpoint}/${Uri.encodeComponent(id)}/status',
      {'action': action.name},
    );
    final journey = DriverJourney.fromJson(response);
    if (journey.id != id ||
        (action == DriverJourneyAction.start ? !journey.isOngoing : journey.status != 'completed')) {
      throw const FormatException('The server did not confirm the journey action.');
    }
    return journey;
  }
}

final driverJourneyServiceProvider = Provider(
  (ref) => DriverJourneyService(ref.watch(authServiceProvider)),
);

final driverAssignmentsProvider = FutureProvider.autoDispose((ref) async {
  final driverId = ref.watch(authViewModelProvider.select((auth) => auth.valueOrNull?.driverId));
  if (driverId == null) return <DriverJourney>[];
  return ref.watch(driverJourneyServiceProvider).assignments();
});
