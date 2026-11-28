import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class MapSample extends StatefulWidget {
  const MapSample({super.key});

  @override
  State<MapSample> createState() => MapSampleState();
}

class MapSampleState extends State<MapSample> {
  final Completer<GoogleMapController> _controller = Completer();

  // Temporary location for testing
  static const LatLng _truckLocation = LatLng(
    33.6844,
    73.0479,
  ); // Islamabad

  static const CameraPosition _initialCameraPosition = CameraPosition(
    target: _truckLocation,
    zoom: 14,
  );

  final Set<Marker> _markers = {
    Marker(
      markerId: const MarkerId('truck'),
      position: _truckLocation,
      infoWindow: const InfoWindow(
        title: 'Cargo Vehicle',
        snippet: 'Current simulated location',
      ),
      icon: BitmapDescriptor.defaultMarkerWithHue(
        BitmapDescriptor.hueAzure,
      ),
    ),
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF080E1D),
      appBar: AppBar(
        title: const Text('Live Tracking'),
        backgroundColor: const Color(0xFF151D30),
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          GoogleMap(
            mapType: MapType.normal,
            initialCameraPosition: _initialCameraPosition,
            markers: _markers,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            compassEnabled: true,
            onMapCreated: (GoogleMapController controller) {
              if (!_controller.isCompleted) {
                _controller.complete(controller);
              }
            },
          ),

          // Map controls
          Positioned(
            right: 16,
            bottom: 24,
            child: FloatingActionButton(
              heroTag: 'centerTruck',
              backgroundColor: const Color(0xFF2563EB),
              onPressed: _centerTruck,
              child: const Icon(
                Icons.my_location,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _centerTruck() async {
    if (!_controller.isCompleted) return;

    final controller = await _controller.future;

    await controller.animateCamera(
      CameraUpdate.newCameraPosition(_initialCameraPosition),
    );
  }
}