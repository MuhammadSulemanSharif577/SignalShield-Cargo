
import 'package:flutter/material.dart';

class SelectedPumpCard extends StatelessWidget {
  final Map<String, dynamic> pump;
  final VoidCallback onClose;
  final VoidCallback onGetDirections;

  const SelectedPumpCard({
    super.key,
    required this.pump,
    required this.onClose,
    required this.onGetDirections,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: 12,
      right: 12,
      bottom: 55,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF151D30),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: const Color(0xFF2563EB),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.local_gas_station,
                  color: Color(0xFFF59E0B),
                  size: 26,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    pump['name']?.toString() ?? 'Petrol Pump',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: onClose,
                  icon: const Icon(
                    Icons.close,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 8),

            Text(
              'Latitude: ${pump['latitude']}',
              style: const TextStyle(color: Colors.white70),
            ),

            Text(
              'Longitude: ${pump['longitude']}',
              style: const TextStyle(color: Colors.white70),
            ),

            const SizedBox(height: 12),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: onGetDirections,
                icon: const Icon(Icons.directions),
                label: const Text('Get Directions'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF2563EB),
                  foregroundColor: Colors.white,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
