// lib/features/cotizacion/data/models/cotizacion_model.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:uuid/uuid.dart';

import '../../../location/data/models/location_model.dart';
import '../../../location/domain/entities/location_entity.dart';
import '../../domain/entities/cotizacion_entity.dart';

class CotizacionModel extends CotizacionEntity {
  const CotizacionModel({
    required super.id,
    required super.imagePath,
    required super.analysisText,
    super.isStreaming,
    super.tipo,
    super.tecnica,
    super.origen,
    super.materiales,
    super.precioEstimadoUsd,
    super.precioEstimadoSoles,
    super.ubicacion,
    required super.createdAt,
    super.esPublica,
  });

  /// Crea un draft vacío apenas se toma/selecciona la foto, antes de
  /// recibir la respuesta de Gemini (igual que [CraftAnalysisModel.initial]
  /// en vision_analysis).
  factory CotizacionModel.initial({required String imagePath}) {
    return CotizacionModel(
      id: const Uuid().v4(),
      imagePath: imagePath,
      analysisText: '',
      isStreaming: true,
      createdAt: DateTime.now(),
    );
  }

  /// Reconstruye un [CotizacionModel] a partir de cualquier
  /// [CotizacionEntity] (útil al guardar lo que ya armó el controller).
  factory CotizacionModel.fromEntity(CotizacionEntity entity) {
    return CotizacionModel(
      id: entity.id,
      imagePath: entity.imagePath,
      analysisText: entity.analysisText,
      isStreaming: entity.isStreaming,
      tipo: entity.tipo,
      tecnica: entity.tecnica,
      origen: entity.origen,
      materiales: entity.materiales,
      precioEstimadoUsd: entity.precioEstimadoUsd,
      precioEstimadoSoles: entity.precioEstimadoSoles,
      ubicacion: entity.ubicacion,
      createdAt: entity.createdAt,
      esPublica: entity.esPublica,
    );
  }

  factory CotizacionModel.fromFirestore(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};

    return CotizacionModel(
      id: doc.id,
      imagePath: data['imagePath'] as String? ?? '',
      analysisText: data['analysisText'] as String? ?? '',
      isStreaming: false,
      tipo: data['tipo'] as String?,
      tecnica: data['tecnica'] as String?,
      origen: data['origen'] as String?,
      materiales: data['materiales'] as String?,
      precioEstimadoUsd: data['precioEstimadoUsd'] as String?,
      precioEstimadoSoles: data['precioEstimadoSoles'] as String?,
      ubicacion: data['ubicacion'] != null
          ? _ubicacionFromMap(data['ubicacion'] as Map<String, dynamic>)
          : null,
      createdAt: data['createdAt'] is Timestamp
          ? (data['createdAt'] as Timestamp).toDate()
          : DateTime.now(),
      esPublica: data['esPublica'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toFirestore({required String userId}) {
    return {
      'userId': userId,
      'imagePath': imagePath,
      'analysisText': analysisText,
      'tipo': tipo,
      'tecnica': tecnica,
      'origen': origen,
      'materiales': materiales,
      'precioEstimadoUsd': precioEstimadoUsd,
      'precioEstimadoSoles': precioEstimadoSoles,
      'ubicacion': ubicacion != null ? _ubicacionToMap(ubicacion!) : null,
      'createdAt': Timestamp.fromDate(createdAt),
      'esPublica': esPublica,
    };
  }

  static Map<String, dynamic> _ubicacionToMap(LocationEntity location) {
    return {
      'latitude': location.latitude,
      'longitude': location.longitude,
      'accuracy': location.accuracy,
      'altitude': location.altitude,
      'speed': location.speed,
      'timestamp': Timestamp.fromDate(location.timestamp),
    };
  }

  static LocationModel _ubicacionFromMap(Map<String, dynamic> map) {
    return LocationModel(
      latitude: (map['latitude'] as num).toDouble(),
      longitude: (map['longitude'] as num).toDouble(),
      accuracy: (map['accuracy'] as num?)?.toDouble(),
      altitude: (map['altitude'] as num?)?.toDouble(),
      speed: (map['speed'] as num?)?.toDouble(),
      timestamp: map['timestamp'] is Timestamp
          ? (map['timestamp'] as Timestamp).toDate()
          : DateTime.now(),
    );
  }
}

/// Extrae los campos estructurados (tipo, técnica, origen, precio...) del
/// texto Markdown que devuelve Gemini para el prompt de cotización.
///
/// Vive en la capa Data porque depende del formato exacto del prompt
/// definido en `vision_datasource.dart` (Lab 20): si el prompt cambia,
/// solo este parser necesita actualizarse.
class CotizacionParser {
  const CotizacionParser._();

  static final _campos = {
    'tipo': RegExp(r'\*\*Clasificación:\*\*\s*(.+)'),
    'tecnica': RegExp(r'\*\*Técnica:\*\*\s*(.+)'),
    'origen': RegExp(r'\*\*Región:\*\*\s*(.+)'),
    'materiales': RegExp(r'\*\*Materiales:\*\*\s*(.+)'),
    'precioUsd': RegExp(r'\*\*Precio USD:\*\*\s*(.+)'),
    'precioSoles': RegExp(r'\*\*Precio Soles:\*\*\s*(.+)'),
  };

  /// Devuelve un mapa con las llaves `tipo`, `tecnica`, `origen`,
  /// `materiales`, `precioUsd`, `precioSoles`. Cualquier campo no
  /// encontrado o marcado como "no identificado" llega como `null`.
  static Map<String, String?> parse(String analysisText) {
    final resultado = <String, String?>{};

    for (final entry in _campos.entries) {
      final match = entry.value.firstMatch(analysisText);
      resultado[entry.key] = _limpiar(match?.group(1));
    }

    return resultado;
  }

  static String? _limpiar(String? valor) {
    if (valor == null) return null;

    final trimmed = valor.trim();

    if (trimmed.isEmpty) return null;
    if (trimmed.toLowerCase().contains('no identificado')) return null;

    return trimmed;
  }
}
