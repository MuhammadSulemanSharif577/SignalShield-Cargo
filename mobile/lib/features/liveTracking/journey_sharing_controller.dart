import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';

import '../../core/services/location_service.dart';
import '../authentication/services/auth_service.dart';
import '../authentication/viewmodels/auth_viewmodel.dart';
import 'journey_location_publisher.dart';

typedef JourneySharingState = ({
  String? journeyId,
  Position? position,
  String? message,
  bool listening,
});

const _idle = (journeyId: null, position: null, message: null, listening: false);

/// One foreground sharing session, independent of the currently open screen.
class JourneySharingController extends StateNotifier<JourneySharingState> {
  JourneySharingController(this._auth, this._location, {required bool foreground})
      : _foreground = foreground, super(_idle);

  final AuthService _auth;
  final LocationService _location;
  bool _foreground;
  int _accountGeneration = 0;
  int get accountGeneration => _accountGeneration;
  Object? _verification;
  StreamSubscription<Position>? _subscription;
  JourneyLocationPublisher? _publisher;
  Timer? _timer;

  Future<void> share(String journeyId, {required int accountGeneration}) async {
    if (!mounted || accountGeneration != _accountGeneration) return;
    if (state.journeyId != journeyId) stop();
    state = (journeyId: journeyId, position: state.position,
      message: _foreground ? 'Checking journey…' : 'Sharing paused while the app is in the background',
      listening: state.listening);
    _scheduleChecks();
    await _verify();
  }

  void setForeground(bool foreground) {
    if (_foreground == foreground) return;
    _foreground = foreground;
    if (!foreground) {
      _verification = null;
      _timer?.cancel();
      _timer = null;
      _cancelStream();
      if (state.journeyId != null) {
        _update('Sharing paused while the app is in the background');
      }
    } else if (state.journeyId != null) {
      _scheduleChecks();
      unawaited(_verify());
    }
  }

  void _scheduleChecks() {
    if (_foreground) {
      _timer ??= Timer.periodic(const Duration(seconds: 15), (_) => unawaited(_verify()));
    }
  }

  Future<void> _verify() async {
    final id = state.journeyId;
    if (!_foreground || id == null || _verification != null) return;
    final verification = Object();
    _verification = verification;
    try {
      final current = await JourneyLocationPublisher.currentJourneyId(_auth);
      if (!mounted || !identical(_verification, verification)) return;
      if (current != id) {
        stop();
      } else if (_subscription == null) {
        _startStream(id);
      }
    } catch (error) {
      if (!mounted || !identical(_verification, verification)) return;
      if (_revoked(error)) {
        stop();
      } else {
        _cancelStream();
        _update('Sharing paused: could not verify the journey');
      }
    } finally {
      if (identical(_verification, verification)) _verification = null;
    }
  }

  void _startStream(String id) {
    final publisher = JourneyLocationPublisher(_auth, id);
    _publisher = publisher;
    _subscription = _location.getPositionStream().listen(
      (position) => unawaited(_onFix(publisher, position)),
      onError: (Object error) {
        if (!mounted || !identical(_publisher, publisher)) return;
        _cancelStream();
        _update('GPS unavailable: $error');
      },
      onDone: () {
        if (!mounted || !identical(_publisher, publisher)) return;
        _cancelStream();
        _update('GPS stream stopped');
      },
    );
    _update('Waiting for a GPS fix…');
  }

  Future<void> _onFix(JourneyLocationPublisher publisher, Position fix) async {
    if (!mounted || !identical(_publisher, publisher)) return;
    state = (journeyId: state.journeyId, position: fix, message: state.message, listening: true);
    try {
      if (await publisher.publish(fix) && mounted && identical(_publisher, publisher)) {
        _update('Sharing journey location');
      }
    } catch (error) {
      if (!mounted || !identical(_publisher, publisher)) return;
      if (_revoked(error)) {
        stop();
      } else {
        _update('Fleet update failed: $error');
      }
    }
  }

  bool _revoked(Object error) => error is AuthApiException &&
      const [401, 403, 404, 409].contains(error.statusCode);

  void _update(String message) {
    state = (journeyId: state.journeyId, position: state.position,
      message: message, listening: _subscription != null);
  }

  void _cancelStream() {
    _publisher = null;
    final current = _subscription;
    _subscription = null;
    if (current != null) unawaited(current.cancel());
  }

  void stop() {
    _verification = null;
    _timer?.cancel();
    _timer = null;
    _cancelStream();
    state = _idle;
  }

  void stopForJourney(String journeyId) {
    if (mounted && state.journeyId == journeyId) stop();
  }

  void resetAccount() {
    _accountGeneration++;
    stop();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _cancelStream();
    super.dispose();
  }
}

final journeyLocationServiceProvider = Provider((ref) => LocationService());

final journeySharingProvider =
    StateNotifierProvider<JourneySharingController, JourneySharingState>((ref) {
  final controller = JourneySharingController(
    ref.watch(authServiceProvider),
    ref.watch(journeyLocationServiceProvider),
    foreground: WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed,
  );
  final lifecycle = AppLifecycleListener(
    onStateChange: (state) => controller.setForeground(state == AppLifecycleState.resumed),
  );
  ref.onDispose(lifecycle.dispose);
  ref.listen(authViewModelProvider.select((auth) => auth.valueOrNull?.driverId), (before, after) {
    if (before != after) controller.resetAccount();
  });
  return controller;
});
