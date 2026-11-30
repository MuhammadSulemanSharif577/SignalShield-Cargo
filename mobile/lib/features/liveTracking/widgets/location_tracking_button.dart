
import 'package:flutter/material.dart';

class LocationTrackingButton extends StatelessWidget {
  final bool isTracking;
  final bool isGettingLocation;
  final VoidCallback onPressed;

  const LocationTrackingButton({
    super.key,
    required this.isTracking,
    required this.isGettingLocation,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton(
      heroTag: 'currentLocationButton',
      backgroundColor: const Color(0xFF2563EB),
      foregroundColor: Colors.white,
      onPressed: isGettingLocation ? null : onPressed,
      child: isGettingLocation
          ? const SizedBox(
        width: 22,
        height: 22,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: Colors.white,
        ),
      )
          : Icon(
        isTracking ? Icons.stop : Icons.my_location,
      ),
    );
  }
}
