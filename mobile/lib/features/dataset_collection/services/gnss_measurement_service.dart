
import 'package:flutter/services.dart';

import '../models/gnss_measurement.dart';

class GnssMeasurementService {
  static const EventChannel _channel = EventChannel(
    'signalshield/gnss_measurements',
  );

  // One shared native EventChannel subscription.
  static final Stream<GnssMeasurementEvent> _eventStream =
  _channel.receiveBroadcastStream().map((event) {
    final eventMap = Map<String, dynamic>.from(event as Map);
    return GnssMeasurementEvent.fromMap(eventMap);
  }).asBroadcastStream();

  // Access to all native GNSS events.
  Stream<GnssMeasurementEvent> get events => _eventStream;

  // Preserve the existing measurement consumer's interface.
  Stream<GnssMeasurementEvent> get measurements {
    return _eventStream.where(
          (event) =>
      event.eventType == 'measurements' ||
          event.eventType == 'status',
    );
  }

  Stream<GnssMeasurementEvent> get locations {
    return _eventStream.where(
          (event) => event.eventType == 'location',
    );
  }

  Stream<GnssMeasurementEvent> get satelliteStatuses {
    return _eventStream.where(
          (event) => event.eventType == 'satellite_status',
    );
  }
}
