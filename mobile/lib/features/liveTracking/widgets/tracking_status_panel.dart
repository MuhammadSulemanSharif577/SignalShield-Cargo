
import 'package:flutter/material.dart';

class TrackingStatusPanel extends StatelessWidget {
  final bool isTracking;
  final double? accuracy;
  final DateTime? lastUpdate;

  const TrackingStatusPanel({
    super.key,
    required this.isTracking,
    this.accuracy,
    this.lastUpdate,
  });

  @override
  Widget build(BuildContext context) {
    final statusColor = isTracking
        ? const Color(0xFF22C55E)
        : const Color(0xFF8D9AB3);

    return Positioned(
      top: 16,
      left: 16,
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 10,
        ),
        decoration: BoxDecoration(
          color: const Color(0xFF151D30),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: const Color(0xFF26344D),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.circle,
                  size: 10,
                  color: statusColor,
                ),
                const SizedBox(width: 8),
                Text(
                  isTracking ? 'GPS Tracking Active' : 'GPS Tracking Stopped',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            if (isTracking) ...[
              const SizedBox(height: 7),

              Text(
                accuracy == null
                    ? 'Accuracy: Waiting...'
                    : 'Accuracy: ${accuracy!.toStringAsFixed(1)} m',
                style: const TextStyle(
                  color: Color(0xFF8D9AB3),
                  fontSize: 11,
                ),
              ),

              const SizedBox(height: 4),

              Text(
                lastUpdate == null
                    ? 'Last update: Waiting...'
                    : 'Last update: ${TimeOfDay.fromDateTime(lastUpdate!).format(context)}',
                style: const TextStyle(
                  color: Color(0xFF8D9AB3),
                  fontSize: 11,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
