
import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';

import '../../../core/services/device_location_service.dart';
import '../../../core/services/petrol_pump_service.dart';

class PetrolPumpController extends ChangeNotifier {
  PetrolPumpController({
    PetrolPumpService? petrolPumpService,
    DeviceLocationService? locationService,
    Connectivity? connectivity,
  })  : _petrolPumpService =
      petrolPumpService ?? PetrolPumpService(),
        _locationService =
            locationService ?? DeviceLocationService(),
        _connectivity =
            connectivity ?? Connectivity();

  final PetrolPumpService _petrolPumpService;
  final DeviceLocationService _locationService;
  final Connectivity _connectivity;

  StreamSubscription<List<ConnectivityResult>>?
  _connectivitySubscription;

  List<Map<String, dynamic>> _pumps = [];

  bool _isLoading = false;
  bool _isOnline = false;
  String? _error;

  List<Map<String, dynamic>> get pumps => _pumps;

  bool get isLoading => _isLoading;

  bool get isOnline => _isOnline;

  String? get error => _error;

  Future<void> initialize() async {
    // Load saved petrol pumps immediately.
    await loadSavedPumps();

    // Check the current network connection.
    final results = await _connectivity.checkConnectivity();

    _isOnline = results.any(
          (result) => result != ConnectivityResult.none,
    );

    // Fetch data if a network connection is available.
    if (_isOnline) {
      await refreshNearbyPumps();
    }

    // Monitor future connectivity changes.
    _connectivitySubscription ??=
        _connectivity.onConnectivityChanged.listen(
          _handleConnectivityChange,
        );

    notifyListeners();
  }

  Future<void> _handleConnectivityChange(
      List<ConnectivityResult> results,
      ) async {
    final wasOnline = _isOnline;

    _isOnline = results.any(
          (result) => result != ConnectivityResult.none,
    );

    // Refresh only when connectivity returns.
    if (!wasOnline && _isOnline) {
      await refreshNearbyPumps();
    }

    notifyListeners();
  }

  Future<void> loadSavedPumps() async {
    try {
      _pumps = await _petrolPumpService.getSavedPumps();
      notifyListeners();
    } catch (e) {
      _error = 'Unable to load saved petrol pumps.';
      notifyListeners();
    }
  }

  Future<void> refreshNearbyPumps() async {
    if (_isLoading || !_isOnline) return;

    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final position =
      await _locationService.getCurrentPosition();

      await _petrolPumpService.fetchAndSaveNearbyPumps(
        latitude: position.latitude,
        longitude: position.longitude,
        radiusInMeters: 10000,
      );

      await loadSavedPumps();
    } catch (e) {
      // Keep previously saved petrol pumps.
      _error = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _connectivitySubscription?.cancel();
    super.dispose();
  }
}
