
import 'package:flutter/material.dart';

class MapStatusPanel extends StatelessWidget {
  final int pumpCount;
  final bool isOnline;
  final bool isLoading;
  final String? error;

  const MapStatusPanel({
    super.key,
    required this.pumpCount,
    required this.isOnline,
    required this.isLoading,
    required this.error,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 12,
      left: 12,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFF151D30),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          'Petrol pumps: $pumpCount\n'
              'Online: $isOnline\n'
              'Loading: $isLoading\n'
              'Error: ${error ?? "None"}',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 12,
          ),
        ),
      ),
    );
  }
}
