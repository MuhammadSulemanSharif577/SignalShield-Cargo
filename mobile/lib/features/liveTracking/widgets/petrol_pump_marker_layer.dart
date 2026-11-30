
import 'package:flutter/material.dart';
import 'package:maplibre/maplibre.dart' hide Position;

class PetrolPumpMarkerLayer {
  static MarkerLayer create({
    required List<Feature<Point>> points,
    required ValueChanged<LayerFeatureEvent> onClick,
  }) {
    return MarkerLayer(
      points: points,
      onClick: onClick,

      icon: const .iconData(
        Icons.local_gas_station,
        color: Color(0xFFF59E0B),
        size: 40,
      ),

      iconSize: const .literal(1.0),
      iconAnchor: const .literal(IconAnchor.bottom),
      iconAllowOverlap: const .literal(true),
      iconIgnorePlacement: const .literal(true),

      textField: const Expression.raw(['get', 'name']),
      textFont: const .literal([
        'Klokantech Noto Sans Regular',
      ]),
      textSize: const .literal(12),
      textColor: const .literal(Color(0xFFFFFFFF)),
      textHaloColor: const .literal(Color(0xFF080E1D)),
      textHaloWidth: const .literal(2),
      textOffset: const .literal(Offset(0, 2.0)),

      minZoom: 10,
    );
  }
}
