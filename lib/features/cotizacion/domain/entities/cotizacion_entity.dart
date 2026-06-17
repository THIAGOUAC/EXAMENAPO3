// lib/features/cotizacion/domain/entities/cotizacion_entity.dart
import 'package:equatable/equatable.dart';

import '../../../location/domain/entities/location_entity.dart';

/// Entidad de dominio que representa la cotización de una artesanía.
///
/// Pertenece a la capa Domain: no depende de Firestore, Gemini ni de
/// ningún paquete externo, solo de [LocationEntity] (otra entidad de
/// dominio).
class CotizacionEntity extends Equatable {
  final String id;
  final String imagePath;
  final String analysisText;

  /// `true` mientras Gemini sigue enviando tokens (streaming en curso).
  final bool isStreaming;

  // ── Datos extraídos del análisis de IA (pueden no estar presentes) ──────
  final String? tipo;
  final String? tecnica;
  final String? origen;
  final String? materiales;
  final String? precioEstimadoUsd;
  final String? precioEstimadoSoles;

  final LocationEntity? ubicacion;
  final DateTime createdAt;

  /// Si la cotización es visible para otros usuarios de la app
  /// (vitrina pública) o solo para quien la creó.
  final bool esPublica;

  const CotizacionEntity({
    required this.id,
    required this.imagePath,
    required this.analysisText,
    this.isStreaming = false,
    this.tipo,
    this.tecnica,
    this.origen,
    this.materiales,
    this.precioEstimadoUsd,
    this.precioEstimadoSoles,
    this.ubicacion,
    required this.createdAt,
    this.esPublica = true,
  });

  /// Regla de negocio: una cotización tiene ubicación registrada.
  bool get tieneUbicacion => ubicacion != null;

  /// Regla de negocio: la IA logró extraer al menos un precio estimado.
  bool get tienePrecio =>
      precioEstimadoUsd != null || precioEstimadoSoles != null;

  /// Regla de negocio: la IA logró clasificar la pieza (tipo u origen).
  bool get tieneDatosExtraidos => tipo != null || origen != null;

  /// Resumen corto para mostrar en tarjetas / listas.
  String get resumen {
    final tipoTexto = tipo ?? 'Artesanía';
    final origenTexto = origen ?? 'origen desconocido';
    return '$tipoTexto · $origenTexto';
  }

  CotizacionEntity copyWith({
    String? analysisText,
    bool? isStreaming,
    String? tipo,
    String? tecnica,
    String? origen,
    String? materiales,
    String? precioEstimadoUsd,
    String? precioEstimadoSoles,
    LocationEntity? ubicacion,
    bool? esPublica,
  }) {
    return CotizacionEntity(
      id: id,
      imagePath: imagePath,
      analysisText: analysisText ?? this.analysisText,
      isStreaming: isStreaming ?? this.isStreaming,
      tipo: tipo ?? this.tipo,
      tecnica: tecnica ?? this.tecnica,
      origen: origen ?? this.origen,
      materiales: materiales ?? this.materiales,
      precioEstimadoUsd: precioEstimadoUsd ?? this.precioEstimadoUsd,
      precioEstimadoSoles: precioEstimadoSoles ?? this.precioEstimadoSoles,
      ubicacion: ubicacion ?? this.ubicacion,
      createdAt: createdAt,
      esPublica: esPublica ?? this.esPublica,
    );
  }

  @override
  List<Object?> get props => [
        id,
        imagePath,
        analysisText,
        isStreaming,
        tipo,
        tecnica,
        origen,
        materiales,
        precioEstimadoUsd,
        precioEstimadoSoles,
        ubicacion,
        createdAt,
        esPublica,
      ];
}
