// lib/features/cotizacion/presentation/widgets/cotizacion_map.dart
import 'package:flutter/material.dart';

import '../../../location/domain/entities/location_entity.dart';
import '../../../location/presentation/widgets/gps_track_map.dart';

/// Muestra la ubicación GPS de la tienda/taller donde se cotizó la pieza.
///
/// Reutiliza [GpsTrackMap] (Lab 17) con un único punto en lugar de un
/// recorrido, ya que aquí solo nos interesa marcar un lugar fijo.
class CotizacionMap extends StatelessWidget {
  final LocationEntity ubicacion;

  const CotizacionMap({super.key, required this.ubicacion});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(Icons.location_on, size: 18, color: Colors.teal),
            const SizedBox(width: 6),
            Text(
              'Ubicación del taller / tienda',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const Spacer(),
            if (ubicacion.isAccurate)
              const Chip(
                visualDensity: VisualDensity.compact,
                label: Text('GPS preciso', style: TextStyle(fontSize: 11)),
                backgroundColor: Color(0xFFE0F2F1),
              ),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox(
            height: 180,
            child: GpsTrackMap(
              currentLocation: ubicacion,
              trackHistory: const [],
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${ubicacion.latitude.toStringAsFixed(5)}, '
          '${ubicacion.longitude.toStringAsFixed(5)}'
          '${ubicacion.accuracy != null ? ' · ±${ubicacion.accuracy!.toStringAsFixed(0)} m' : ''}',
          style: const TextStyle(fontSize: 12, color: Colors.grey),
        ),
      ],
    );
  }
}
