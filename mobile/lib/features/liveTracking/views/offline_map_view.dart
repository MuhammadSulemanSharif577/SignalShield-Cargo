
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import '../widgets/camera_follow_button.dart';
import '../widgets/petrol_pump_marker_layer.dart';
import '../widgets/map_status_panel.dart';
import '../widgets/selected_pump_card.dart';
import '../widgets/map_attribution.dart';
import 'package:flutter/material.dart';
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
class OfflineMapView extends StatefulWidget {
  const OfflineMapView({super.key});

  @override
  State<OfflineMapView> createState() => _OfflineMapViewState();
}

class _OfflineMapViewState extends State<OfflineMapView> {
  final OfflineGlyphServer _glyphServer = OfflineGlyphServer();
  late final PetrolPumpController _petrolPumpController;
  late final Future<(File, String)> _mapResources;
  bool _isTracking = false;
  bool _isCameraFollowing = true;
  MapController? _mapController;
  Map<String, dynamic>? _selectedPump;
  StreamSubscription<Position>? _positionStreamSubscription;
  final LocationService _locationService = LocationService();
  double? _gpsAccuracy;
  DateTime? _lastLocationUpdate;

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


  void _startLocationTracking() {
    _positionStreamSubscription?.cancel();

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

  void _stopLocationTracking() {
    _positionStreamSubscription?.cancel();
    _positionStreamSubscription = null;

    if (!mounted) return;

    setState(() {
      _isTracking = false;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Location tracking stopped.'),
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

      _startLocationTracking();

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
          'attribution': '© OpenStreetMap contributors',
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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
                      _stopLocationTracking();
                    } else {
                      _getCurrentLocation();
                    }
                  },
                ),
              ),


              MapStatusPanel(
                pumpCount: _petrolPumpController.pumps.length,
                isOnline: _petrolPumpController.isOnline,
                isLoading: _petrolPumpController.isLoading,
                error: _petrolPumpController.error,
              ),

              if (_selectedPump != null)
                SelectedPumpCard(
                  pump: _selectedPump!,
                  onClose: () {
                    setState(() {
                      _selectedPump = null;
                    });
                  },
                  onGetDirections: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'Destination selected. Route calculation is next.',
                        ),
                      ),
                    );
                  },
                ),


              const MapAttribution(),
            ],
          );
        },
      ),
    );
  }
}
