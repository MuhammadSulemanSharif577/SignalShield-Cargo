
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:maplibre/maplibre.dart';

import '../../../core/services/offline_map_service.dart';
import '../../../core/services/offline_glyph_server.dart';
import '../../../core/services/petrol_pump_service.dart';
import '../../map/controllers/petrol_pump_controller.dart';
class OfflineMapView extends StatefulWidget {
  const OfflineMapView({super.key});

  @override
  State<OfflineMapView> createState() => _OfflineMapViewState();
}

class _OfflineMapViewState extends State<OfflineMapView> {
  final OfflineGlyphServer _glyphServer = OfflineGlyphServer();
  late final PetrolPumpController _petrolPumpController;
  late final Future<(File, String)> _mapResources;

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
                layers: [

                  MarkerLayer(
                    points: _petrolPumpFeatures,

                    // Petrol pump icon
                    icon: const .iconData(
                      Icons.local_gas_station,
                      color: Color(0xFFF59E0B),
                      size: 40,
                    ),
                    iconSize: const .literal(1.0),
                    iconAnchor: const .literal(IconAnchor.bottom),
                    iconAllowOverlap: const .literal(true),
                    iconIgnorePlacement: const .literal(true),

                    // Petrol pump name underneath the icon
                    textField: const Expression.raw(['get', 'name']),
                    textFont: const .literal([
                      'Klokantech Noto Sans Regular',
                    ]),
                    textSize: const .literal(12),
                    textColor: const .literal(Color(0xFFFFFFFF)),
                    textHaloColor: const .literal(Color(0xFF080E1D)),
                    textHaloWidth: const .literal(2),

                    // Move the name below the icon
                    textOffset: const .literal(Offset(0, 2.0)),

                    minZoom: 10,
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


              Positioned(
                top: 12,
                left: 12,
                child: Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF151D30),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'Petrol pumps: ${_petrolPumpController.pumps.length}\n'
                        'Online: ${_petrolPumpController.isOnline}\n'
                        'Loading: ${_petrolPumpController.isLoading}\n'
                        'Error: ${_petrolPumpController.error ?? "None"}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),

              Positioned(
                left: 12,
                bottom: 12,
                child: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF151D30),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: const Text(
                    '© OpenStreetMap contributors',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
