// lib/features/cotizacion/presentation/widgets/cotizacion_card.dart
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../domain/entities/cotizacion_entity.dart';

/// Tarjeta compacta para mostrar una cotización guardada en el historial.
class CotizacionCard extends StatelessWidget {
  final CotizacionEntity cotizacion;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  const CotizacionCard({
    super.key,
    required this.cotizacion,
    this.onTap,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    // Formato numérico (no requiere inicializar datos de localización
    // de `intl` para 'es', a diferencia de patrones con nombres de mes).
    final fecha = DateFormat('dd/MM/yyyy HH:mm').format(cotizacion.createdAt);

    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: ListTile(
        onTap: onTap,
        contentPadding: const EdgeInsets.all(10),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: _buildThumbnail(),
        ),
        title: Text(
          cotizacion.resumen,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(fecha, style: const TextStyle(fontSize: 12)),
            if (cotizacion.tienePrecio)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Wrap(
                  spacing: 6,
                  children: [
                    if (cotizacion.precioEstimadoUsd != null)
                      _PrecioChip(texto: cotizacion.precioEstimadoUsd!),
                    if (cotizacion.precioEstimadoSoles != null)
                      _PrecioChip(texto: cotizacion.precioEstimadoSoles!),
                  ],
                ),
              ),
          ],
        ),
        trailing: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (cotizacion.tieneUbicacion)
              const Icon(Icons.location_on, size: 18, color: Colors.teal),
            if (onDelete != null)
              IconButton(
                icon: const Icon(Icons.delete_outline, size: 20),
                onPressed: onDelete,
                tooltip: 'Eliminar',
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildThumbnail() {
    final file = File(cotizacion.imagePath);

    if (cotizacion.imagePath.isEmpty || !file.existsSync()) {
      return Container(
        width: 56,
        height: 56,
        color: Colors.grey.shade200,
        child: const Icon(Icons.image_not_supported, color: Colors.grey),
      );
    }

    return Image.file(
      file,
      width: 56,
      height: 56,
      fit: BoxFit.cover,
    );
  }
}

class _PrecioChip extends StatelessWidget {
  final String texto;

  const _PrecioChip({required this.texto});

  @override
  Widget build(BuildContext context) {
    return Chip(
      visualDensity: VisualDensity.compact,
      label: Text(texto, style: const TextStyle(fontSize: 11)),
      backgroundColor: Colors.teal.shade50,
    );
  }
}
