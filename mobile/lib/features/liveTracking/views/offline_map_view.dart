
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import '../../dataset_collection/viewmodels/gnss_raw_collection_viewmodel.dart';
import '../../gnss_analysis/models/gnss_live_request.dart';
import '../../gnss_analysis/viewmodels/gnss_analysis_viewmodel.dart';
import '../widgets/camera_follow_button.dart';
import '../widgets/petrol_pump_marker_layer.dart';
import '../widgets/map_status_panel.dart';
import '../widgets/selected_pump_card.dart';
import '../widgets/map_attribution.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../dataset_collection/viewmodels/gnss_measurement_viewmodel.dart';
import 'package:go_router/go_router.dart';
import 'package:maplibre/maplibre.dart' hide Position;
import 'dart:async';
import '../../../core/services/offline_map_service.dart';
import '../../../core/services/offline_glyph_server.dart';
import '../../../core/services/petrol_pump_service.dart';
import '../../map/controllers/petrol_pump_controller.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/services/location_service.dart';
import '../widgets/location_tracking_button.dart';
import '../widgets/tracking_status_panel.dart';
import '../../../core/services/route_service.dart';
class OfflineMapView extends ConsumerStatefulWidget {
  const OfflineMapView({super.key});

  @override
  ConsumerState<OfflineMapView> createState() => _OfflineMapViewState();
}

class _OfflineMapViewState extends ConsumerState<OfflineMapView> {
  final OfflineGlyphServer _glyphServer = OfflineGlyphServer();
  late final PetrolPumpController _petrolPumpController;
  late final Future<(File, String)> _mapResources;
  bool _isTracking = false;
  bool _ownsGnssMonitoring = false;
  bool _ownsRawGnssCollection = false;
  String? _liveGnssSessionId;
  DateTime? _lastSubmittedGnssTimestamp;
  bool _isSubmittingLiveGnssRecord = false;
  bool _isCameraFollowing = true;
  double? _remainingRouteDistanceMeters;
  MapController? _mapController;
  Map<String, dynamic>? _selectedPump;
  StreamSubscription<Position>? _positionStreamSubscription;
  final LocationService _locationService = LocationService();
  double? _gpsAccuracy;
  DateTime? _lastLocationUpdate;

  final RouteService _routeService = RouteService();

  RouteResult? _activeRoute;
  bool _isCalculatingRoute = false;
  Position? _currentPosition;
  bool _isGettingLocation = false;
  String? _locationError;

  void _onPetrolPumpTapped(LayerFeatureEvent event) {
    final index = event.index;

    if (index < 0 || index >= _petrolPumpController.pumps.length) {
      return;
    }

    setState(() {
      _selectedPump = _petrolPumpController.pumps[index];
    });
  }


  double _calculateRemainingDistance(
      Position currentPosition,
      RouteResult route,
      ) {
    final coordinates = route.coordinates;

    if (coordinates.length < 2) {
      return route.distanceMeters;
    }

    const metersPerDegree = 111320.0;

    final latitudeScale = metersPerDegree;
    final longitudeScale = metersPerDegree *
        math.cos(currentPosition.latitude * math.pi / 180);

    double bestDistanceSquared = double.infinity;
    int bestSegmentIndex = 0;
    double bestProjection = 0;

    for (int i = 0; i < coordinates.length - 1; i++) {
      final a = coordinates[i];
      final b = coordinates[i + 1];

      final ax = (a[0] - currentPosition.longitude) *
          longitudeScale;
      final ay = (a[1] - currentPosition.latitude) *
          latitudeScale;

      final bx = (b[0] - currentPosition.longitude) *
          longitudeScale;
      final by = (b[1] - currentPosition.latitude) *
          latitudeScale;

      final dx = bx - ax;
      final dy = by - ay;

      final lengthSquared = dx * dx + dy * dy;

      double t = 0;

      if (lengthSquared > 0) {
        t = (-(ax * dx + ay * dy) / lengthSquared)
            .clamp(0.0, 1.0);
      }

      final projectedX = ax + t * dx;
      final projectedY = ay + t * dy;

      final distanceSquared =
          projectedX * projectedX +
              projectedY * projectedY;

      if (distanceSquared < bestDistanceSquared) {
        bestDistanceSquared = distanceSquared;
        bestSegmentIndex = i;
        bestProjection = t;
      }
    }

    final a = coordinates[bestSegmentIndex];
    final b = coordinates[bestSegmentIndex + 1];

    final segmentDistance = Geolocator.distanceBetween(
      a[1],
      a[0],
      b[1],
      b[0],
    );

    double remaining =
        segmentDistance * (1 - bestProjection);

    for (int i = bestSegmentIndex + 1;
    i < coordinates.length - 1;
    i++) {
      final start = coordinates[i];
      final end = coordinates[i + 1];

      remaining += Geolocator.distanceBetween(
        start[1],
        start[0],
        end[1],
        end[0],
      );
    }

    return remaining;
  }

  Future<void> _getDirections() async {
    if (_currentPosition == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please acquire your current location first.'),
        ),
      );
      return;
    }

    if (_selectedPump == null) return;

    setState(() {
      _isCalculatingRoute = true;
      _activeRoute = null;
    });

    try {
      final destinationLatitude =
      (_selectedPump!['latitude'] as num).toDouble();

      final destinationLongitude =
      (_selectedPump!['longitude'] as num).toDouble();

      final route = await _routeService.getDrivingRoute(
        startLatitude: _currentPosition!.latitude,
        startLongitude: _currentPosition!.longitude,
        destinationLatitude: destinationLatitude,
        destinationLongitude: destinationLongitude,
      );

      if (!mounted) return;

      setState(() {
        _activeRoute = route;
        _remainingRouteDistanceMeters = route.distanceMeters;
        _selectedPump = null;
        _isCalculatingRoute = false;
      });

// Automatically zoom to show the complete route.
      if (_mapController != null && route.coordinates.isNotEmpty) {
        final longitudes = route.coordinates.map((p) => p[0]);
        final latitudes = route.coordinates.map((p) => p[1]);

        final west = longitudes.reduce(math.min);
        final east = longitudes.reduce(math.max);
        final south = latitudes.reduce(math.min);
        final north = latitudes.reduce(math.max);

        await _mapController!.animateCamera(
          CameraUpdate.bounds(
            GeoBox(
              west: west,
              south: south,
              east: east,
              north: north,
            ),
            padding: const EdgeInsets.fromLTRB(
              48,
              100,
              48,
              150,
            ),
          ),
          animation: const CameraAnimation.ease(
            duration: Duration(milliseconds: 1000),
          ),
        );
      }

      if (!mounted) return;

      debugPrint(
        'ROUTE DISTANCE: ${route.distanceMeters} metres',
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isCalculatingRoute = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Route calculation failed: $e'),
        ),
      );
    }
  }

  String _formatRouteDistance(double meters) {
    if (meters >= 1000) {
      return '${(meters / 1000).toStringAsFixed(2)} km';
    }

    return '${meters.round()} m';
  }

  Feature<LineString> _buildRouteFeature(RouteResult route) {
    final routePoints = route.coordinates.map((coordinate) {
      return Geographic(
        lon: coordinate[0],
        lat: coordinate[1],
      );
    }).toList();

    return Feature<LineString>(
      geometry: LineString.from(routePoints),
    );
  }




  Future<void> _submitLiveGnssRecord(
      GnssMeasurementState gnssState,
      ) async {
    if (!_isTracking ||
        _liveGnssSessionId == null ||
        _isSubmittingLiveGnssRecord) {
      return;
    }

    final location = gnssState.latestLocation;

    debugPrint('[LIVE GNSS] Submission method called');
    debugPrint('[LIVE GNSS] Tracking: $_isTracking');
    debugPrint('[LIVE GNSS] Session exists: ${_liveGnssSessionId != null}');
    debugPrint('[LIVE GNSS] Location available: ${location != null}');

    if (location != null) {
      debugPrint(
        '[LIVE GNSS] satellite_count: ${location['satellite_count']}',
      );
      debugPrint(
        '[LIVE GNSS] horizontal_accuracy_m: ${location['horizontal_accuracy_m']}',
      );
      debugPrint(
        '[LIVE GNSS] speed_accuracy_mps: ${location['speed_accuracy_mps']}',
      );
    }



    if (location == null) return;

    final latitude = location['latitude'];
    final longitude = location['longitude'];
    final satelliteCount = location['satellite_count'];
    final horizontalAccuracy = location['horizontal_accuracy_m'];
    final speedAccuracy = location['speed_accuracy_mps'];
    final timestampMs = location['timestamp_ms'];

    if (latitude is! num ||
        longitude is! num ||
        satelliteCount is! num ||
        horizontalAccuracy is! num ||
        speedAccuracy is! num ||
        timestampMs is! num) {
      return;
    }

    final timestamp = DateTime.fromMillisecondsSinceEpoch(
      timestampMs.toInt(),
      isUtc: true,
    );

    final now = DateTime.now().toUtc();
    final age = now.difference(timestamp);

    if (age.inSeconds.abs() > 15) return;

    if (satelliteCount < 1 ||
        satelliteCount > 100 ||
        !latitude.isFinite ||
        !longitude.isFinite ||
        !horizontalAccuracy.isFinite ||
        !speedAccuracy.isFinite ||
        horizontalAccuracy < 0 ||
        speedAccuracy < 0 ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      return;
    }

    if (_lastSubmittedGnssTimestamp != null &&
        !timestamp.isAfter(_lastSubmittedGnssTimestamp!)) {
      return;
    }

    final request = GnssLiveRequest(
      sessionId: _liveGnssSessionId!,
      timestamp: timestamp,
      fixType: null,
      satelliteCount: satelliteCount.toInt(),
      horizontalAccuracyM: horizontalAccuracy.toDouble(),
      speedAccuracyMps: speedAccuracy.toDouble(),
      latitude: latitude.toDouble(),
      longitude: longitude.toDouble(),
    );

    _isSubmittingLiveGnssRecord = true;
    _lastSubmittedGnssTimestamp = timestamp;

    try {
      await ref
          .read(gnssAnalysisViewModelProvider.notifier)
          .analyzeLive(request);
    } finally {
      _isSubmittingLiveGnssRecord = false;
    }
  }



  Future<void> _startLocationTracking() async {
    if (_isTracking) return;

    await _positionStreamSubscription?.cancel();

    _liveGnssSessionId =
    'cargo-${DateTime.now().microsecondsSinceEpoch}-'
        '${math.Random.secure().nextInt(1 << 32)}';

    _lastSubmittedGnssTimestamp = null;

    // Start existing GNSS monitoring if it is not already active.
    final gnssState = ref.read(gnssMeasurementViewModelProvider);

    if (!gnssState.isListening) {
      ref.read(gnssMeasurementViewModelProvider.notifier).startListening();
      _ownsGnssMonitoring = true;
    }

    // Automatically start raw GNSS collection.
    final rawState = ref.read(gnssRawCollectionViewModelProvider);

    if (!rawState.isCollecting) {
      await ref
          .read(gnssRawCollectionViewModelProvider.notifier)
          .startCollection();

      final updatedState = ref.read(gnssRawCollectionViewModelProvider);

      if (updatedState.isCollecting) {
        _ownsRawGnssCollection = true;
        debugPrint(
          'RAW GNSS COLLECTION STARTED: ${updatedState.sessionId}',
        );
      } else {
        debugPrint(
          'RAW GNSS COLLECTION FAILED: ${updatedState.errorMessage}',
        );

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Raw GNSS collection failed: '
                    '${updatedState.errorMessage ?? "Unknown error"}',
              ),
            ),
          );
        }
      }
    }

    if (!mounted) return;

    setState(() {
      _isTracking = true;
    });

    _positionStreamSubscription =
        _locationService.getPositionStream().listen(
              (position) async {
            if (!mounted) return;

            setState(() {
              _currentPosition = position;
              _gpsAccuracy = position.accuracy;
              _lastLocationUpdate = position.timestamp;
              _locationError = null;
            });

            if (_activeRoute != null) {
              final remaining = _calculateRemainingDistance(
                position,
                _activeRoute!,
              );

              setState(() {
                _remainingRouteDistanceMeters = remaining;
              });
            }

            if (_mapController != null && _isCameraFollowing) {
              await _mapController!.moveCamera(
                CameraUpdate.position(
                  center: Geographic(
                    lon: position.longitude,
                    lat: position.latitude,
                  ),
                  zoom: 15,
                ),
              );
            }

            debugPrint(
              'LIVE GPS UPDATE: '
                  '${position.latitude}, ${position.longitude}',
            );
          },
          onError: (error) {
            if (!mounted) return;

            setState(() {
              _isTracking = false;
              _locationError = error.toString();
            });

            debugPrint('LIVE GPS ERROR: $error');
          },
        );
  }

  Future<void> _stopLocationTracking() async {
    await _positionStreamSubscription?.cancel();
    _positionStreamSubscription = null;

    // Stop raw collection only if this map started it.
    if (_ownsRawGnssCollection) {
      await ref
          .read(gnssRawCollectionViewModelProvider.notifier)
          .stopCollection();

      _ownsRawGnssCollection = false;

      debugPrint('RAW GNSS COLLECTION STOPPED');
    }

    if (_ownsGnssMonitoring) {
      await ref
          .read(gnssMeasurementViewModelProvider.notifier)
          .stopListening();

      _ownsGnssMonitoring = false;
    }

    _liveGnssSessionId = null;
    _lastSubmittedGnssTimestamp = null;

    if (!mounted) return;

    setState(() {
      _isTracking = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Location tracking and automatic GNSS collection stopped.',
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _petrolPumpController = PetrolPumpController();

    unawaited(_petrolPumpController.initialize());
    _petrolPumpController.addListener(_onPetrolPumpsChanged);
    _mapResources = _loadMapResources();
  }


  void _onPetrolPumpsChanged() {
    if (!mounted) return;

    setState(() {});
  }
  Future<(File, String)> _loadMapResources() async {
    final mapFile = await OfflineMapService().getPakistanMapFile();

    // Start the local glyph server before MapLibre loads its style.
    final glyphUrl = await _glyphServer.start();

    return (mapFile, glyphUrl);
  }


  List<Feature<Point>> get _petrolPumpFeatures {
    return _petrolPumpController.pumps.map((pump) {
      final latitude =
      (pump['latitude'] as num).toDouble();

      final longitude =
      (pump['longitude'] as num).toDouble();

      return Feature<Point>(
        id: pump['id'].toString(),
        geometry: Point.build([
          longitude,
          latitude,
        ]),
        properties: {
          'name': pump['name']?.toString() ?? 'Petrol Pump',
        },
      );
    }).toList();
  }




  Future<void> _getCurrentLocation() async {
    setState(() {
      _isGettingLocation = true;
      _locationError = null;
    });




    try {
      final position =
      await _locationService.getCurrentLocation();

      if (!mounted) return;

      setState(() {
        _currentPosition = position;
        _isGettingLocation = false;
      });

      await _startLocationTracking();

      debugPrint('MAP CONTROLLER: $_mapController');

      if (_mapController != null) {
        debugPrint(
          'MOVING CAMERA TO: '
              '${position.latitude}, ${position.longitude}',
        );

        await _mapController!.moveCamera(
          CameraUpdate.position(
            center: Geographic(
              lon: position.longitude,
              lat: position.latitude,
            ),
            zoom: 15,
          ),
        );

        debugPrint('CAMERA MOVE COMMAND COMPLETED');
        final camera = await _mapController!.getCamera();
        debugPrint('CAMERA AFTER MOVE: $camera');
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Location acquired!\n'
                'Latitude: ${position.latitude}\n'
                'Longitude: ${position.longitude}',
          ),
          duration: const Duration(seconds: 5),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isGettingLocation = false;
        _locationError = e.toString();
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to get location: $e'),
        ),
      );
    }
  }


  String _buildMapStyle(String filePath, String glyphUrl) {
    final pmtilesUrl = 'pmtiles://${Uri.file(filePath)}';

    final style = {
      'version': 8,
      'name': 'SignalShield Pakistan Offline',
      'glyphs': glyphUrl,
      'center': [69.022978, 30.241484],
      'zoom': 5,

      'sources': {
        'pakistan': {
          'type': 'vector',
          'url': pmtilesUrl,
          'minzoom': 0,
          'maxzoom': 14,
          'attribution': 'Â© OpenStreetMap contributors',
        },
      },

      'layers': [
        // Background
        {
          'id': 'background',
          'type': 'background',
          'paint': {
            'background-color': '#080E1D',
          },
        },

        // Land cover
        {
          'id': 'landcover',
          'type': 'fill',
          'source': 'pakistan',
          'source-layer': 'landcover',
          'paint': {
            'fill-color': '#18263B',
          },
        },

        // Land use
        {
          'id': 'landuse',
          'type': 'fill',
          'source': 'pakistan',
          'source-layer': 'landuse',
          'paint': {
            'fill-color': '#1B2B40',
            'fill-opacity': 0.5,
          },
        },

        // Water bodies
        {
          'id': 'water',
          'type': 'fill',
          'source': 'pakistan',
          'source-layer': 'water',
          'paint': {
            'fill-color': '#123B5D',
          },
        },

        // Rivers and waterways
        {
          'id': 'waterway',
          'type': 'line',
          'source': 'pakistan',
          'source-layer': 'waterway',
          'paint': {
            'line-color': '#2563EB',
            'line-width': 1.2,
          },
        },

        // Roads
        {
          'id': 'roads',
          'type': 'line',
          'source': 'pakistan',
          'source-layer': 'transportation',
          'paint': {
            'line-color': '#64748B',
            'line-width': [
              'interpolate',
              ['linear'],
              ['zoom'],
              4, 0.6,
              10, 2.0,
              14, 5.0,
            ],
          },
        },

        // City, town and village labels
        {
          'id': 'place-labels',
          'type': 'symbol',
          'source': 'pakistan',
          'source-layer': 'place',
          'minzoom': 4,
          'layout': {
            'text-field': [
              'coalesce',
              ['get', 'name:en'],
              ['get', 'name'],
            ],
            'text-font': ['Klokantech Noto Sans Regular'],
            'text-size': [
              'interpolate',
              ['linear'],
              ['zoom'],
              4, 10,
              8, 13,
              12, 15,
            ],
            'text-anchor': 'center',
            'text-max-width': 8,
            'text-allow-overlap': false,
          },
          'paint': {
            'text-color': '#F4F7FF',
            'text-halo-color': '#080E1D',
            'text-halo-width': 1.5,
          },
        },

        // Road names
        {
          'id': 'road-labels',
          'type': 'symbol',
          'source': 'pakistan',
          'source-layer': 'transportation_name',
          'minzoom': 9,
          'layout': {
            'symbol-placement': 'line',
            'text-field': [
              'coalesce',
              ['get', 'name:en'],
              ['get', 'name'],
              ['get', 'ref'],
            ],
            'text-font': ['Klokantech Noto Sans Regular'],
            'text-size': 10,
            'text-allow-overlap': false,
          },
          'paint': {
            'text-color': '#CBD5E1',
            'text-halo-color': '#080E1D',
            'text-halo-width': 1.2,
          },
        },

        // River and waterway names
        {
          'id': 'waterway-labels',
          'type': 'symbol',
          'source': 'pakistan',
          'source-layer': 'water_name',
          'minzoom': 7,
          'layout': {
            'text-field': [
              'coalesce',
              ['get', 'name:en'],
              ['get', 'name'],
            ],
            'text-font': ['Klokantech Noto Sans Regular'],
            'text-size': 11,
            'text-allow-overlap': false,
          },
          'paint': {
            'text-color': '#7DD3FC',
            'text-halo-color': '#080E1D',
            'text-halo-width': 1.2,
          },
        },

        // Points of interest
        {
          'id': 'poi-labels',
          'type': 'symbol',
          'source': 'pakistan',
          'source-layer': 'poi',
          'minzoom': 12,
          'layout': {
            'text-field': [
              'coalesce',
              ['get', 'name:en'],
              ['get', 'name'],
            ],
            'text-font': ['Klokantech Noto Sans Regular'],
            'text-size': 10,
            'text-offset': [0, 0.8],
            'text-allow-overlap': false,
          },
          'paint': {
            'text-color': '#F4F7FF',
            'text-halo-color': '#080E1D',
            'text-halo-width': 1.2,
          },
        },
      ],
    };

    return jsonEncode(style);
  }

  @override
  void dispose() {
    unawaited(_glyphServer.stop());
    _petrolPumpController.removeListener(_onPetrolPumpsChanged);
    _petrolPumpController.dispose();
    _positionStreamSubscription?.cancel();
    if (_ownsGnssMonitoring) {
      unawaited(ref.read(gnssMeasurementViewModelProvider.notifier).stopListening());
      _ownsGnssMonitoring = false;
    }

    if (_ownsRawGnssCollection) {
      unawaited(
        ref
            .read(gnssRawCollectionViewModelProvider.notifier)
            .stopCollection(),
      );

      _ownsRawGnssCollection = false;
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final gnssState = ref.watch(gnssMeasurementViewModelProvider);
    final rawGnssState = ref.watch(gnssRawCollectionViewModelProvider);

    ref.listen<GnssMeasurementState>(
      gnssMeasurementViewModelProvider,
          (previous, next) {
        if (!_isTracking) return;

        final previousTimestamp = previous?.nativeLocationUpdatedAt;
        final nextTimestamp = next.nativeLocationUpdatedAt;

        if (nextTimestamp == null ||
            nextTimestamp == previousTimestamp) {
          return;
        }

        unawaited(_submitLiveGnssRecord(next));
      },
    );

    return Scaffold(
      backgroundColor: const Color(0xFF080E1D),
      appBar: AppBar(
        leading: IconButton(
          onPressed: () => context.go('/dashboard'),
          icon: const Icon(Icons.arrow_back),
        ),
        title: const Text('Pakistan Offline Map'),
        backgroundColor: const Color(0xFF151D30),
        foregroundColor: Colors.white,
      ),
      body: FutureBuilder<(File, String)>(
        future: _mapResources,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          if (snapshot.hasError || !snapshot.hasData) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text(
                  'Unable to load Pakistan map:\n${snapshot.error}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            );
          }

          final (mapFile, glyphUrl) = snapshot.data!;

          return Stack(
            children: [

              MapLibreMap(
                onMapCreated: (controller) {
                  _mapController = controller;
                },
                layers: [

                  if (_activeRoute != null)
                    PolylineLayer(
                      polylines: [
                        _buildRouteFeature(_activeRoute!),
                      ],
                      color: const .literal(Color(0xFF2563EB)),
                      width: const .literal(6),
                    ),


                  PetrolPumpMarkerLayer.create(
                    points: _petrolPumpFeatures,
                    onClick: _onPetrolPumpTapped,
                  ),

                  if (_currentPosition != null)
                    MarkerLayer(
                      points: [
                        Feature<Point>(
                          id: 'current-driver-location',
                          geometry: Point.build([
                            _currentPosition!.longitude,
                            _currentPosition!.latitude,
                          ]),
                          properties: {
                            'name': 'Your Location',
                          },
                        ),
                      ],
                      icon: const .iconData(
                        Icons.my_location,
                        color: Color(0xFF38BDF8),
                        size: 38,
                      ),
                      iconSize: const .literal(1.0),
                      iconAnchor: const .literal(IconAnchor.center),
                      iconAllowOverlap: const .literal(true),
                      iconIgnorePlacement: const .literal(true),
                    ),
                ],

                options: MapOptions(
                  style: MapStyle.json(
                    _buildMapStyle(mapFile.path, glyphUrl),
                  ),
                  initCamera: CameraUpdate.position(
                    center: Geographic(
                      lon: 69.022978,
                      lat: 30.241484,
                    ),
                    zoom: 5,
                  ),
                  minZoom: 4,
                  maxZoom: 17,
                ),

              ),

              TrackingStatusPanel(
                isTracking: _isTracking,
                accuracy: _gpsAccuracy,
                lastUpdate: _lastLocationUpdate,
                gnssListening: gnssState.isListening,
                gnssLastUpdated: gnssState.lastUpdated,
                measurements: gnssState.measurements,
                measurementCountHistory: gnssState.measurementCountHistory,
                clock: gnssState.clock,
                gnssError: gnssState.errorMessage,

                rawCollectionActive: rawGnssState.isCollecting,
                rawSavedEpochs: rawGnssState.savedEpochs,
                rawSavedMeasurements: rawGnssState.savedMeasurements,
                rawSessionId: rawGnssState.sessionId,
                rawCollectionError: rawGnssState.errorMessage,
                rawUploadActive: rawGnssState.isUploading,
                rawUploadError: rawGnssState.uploadErrorMessage,
              ),

              if (_activeRoute != null &&
                  _remainingRouteDistanceMeters != null)
                Positioned(
                  left: 16,
                  right: 80,
                  bottom: 16,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFF151D30),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xFF2563EB),
                      ),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black26,
                          blurRadius: 12,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.navigation,
                          color: Color(0xFF38BDF8),
                          size: 30,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'REMAINING DISTANCE',
                                style: TextStyle(
                                  color: Color(0xFF8D9AB3),
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                _formatRouteDistance(
                                  _remainingRouteDistanceMeters!,
                                ),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 23,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () {
                            setState(() {
                              _activeRoute = null;
                              _remainingRouteDistanceMeters = null;
                            });
                          },
                          icon: const Icon(
                            Icons.close,
                            color: Color(0xFF8D9AB3),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),


              Positioned(
                right: 16,
                bottom: 82,
                child: CameraFollowButton(
                  isFollowing: _isCameraFollowing,
                  onPressed: () {
                    setState(() {
                      _isCameraFollowing = !_isCameraFollowing;
                    });

                    // If re-enabled, immediately center on current position.
                    if (_isCameraFollowing && _currentPosition != null) {
                      _mapController?.moveCamera(
                        CameraUpdate.position(
                          center: Geographic(
                            lon: _currentPosition!.longitude,
                            lat: _currentPosition!.latitude,
                          ),
                          zoom: 15,
                        ),
                      );
                    }
                  },
                ),
              ),


              Positioned(
                right: 16,
                bottom: 16,
                child: LocationTrackingButton(
                  isTracking: _isTracking,
                  isGettingLocation: _isGettingLocation,
                  onPressed: () {
                    if (_isTracking) {
                      unawaited(_stopLocationTracking());
                    } else {
                      _getCurrentLocation();
                    }
                  },
                ),
              ),




              if (_selectedPump != null)
                SelectedPumpCard(
                  pump: _selectedPump!,
                  onClose: () {
                    setState(() {
                      _selectedPump = null;
                    });
                  },
                  onGetDirections: _getDirections,
                ),
              // const MapAttribution(),
            ],
          );
        },
      ),
    );
  }
}

