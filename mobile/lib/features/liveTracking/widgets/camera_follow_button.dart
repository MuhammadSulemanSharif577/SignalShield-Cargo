
import 'package:flutter/material.dart';

class CameraFollowButton extends StatelessWidget {
  final bool isFollowing;
  final VoidCallback onPressed;

  const CameraFollowButton({
    super.key,
    required this.isFollowing,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return FloatingActionButton.small(
      heroTag: 'cameraFollowButton',
      backgroundColor: const Color(0xFF151D30),
      foregroundColor: Colors.white,
      onPressed: onPressed,
      tooltip: isFollowing
          ? 'Disable camera follow'
          : 'Enable camera follow',
      child: Icon(
        isFollowing
            ? Icons.gps_fixed
            : Icons.gps_not_fixed,
        color: isFollowing
            ? const Color(0xFF38BDF8)
            : const Color(0xFF8D9AB3),
      ),
    );
  }
}
