// lib/features/cotizacion/data/datasources/cotizacion_datasource.dart
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/cotizacion_model.dart';

/// Fuente de datos remota: lee y escribe cotizaciones en Firestore.
///
/// Pertenece a la capa Data. No conoce entidades de dominio "puras",
/// trabaja directamente con [CotizacionModel] y con Firestore.
abstract class CotizacionDataSource {
  Future<void> guardar({
    required String userId,
    required CotizacionModel model,
  });

  Future<List<CotizacionModel>> obtenerHistorial(String userId);

  Future<void> eliminar({
    required String userId,
    required String cotizacionId,
  });
}

class CotizacionDataSourceImpl implements CotizacionDataSource {
  final FirebaseFirestore firestore;

  CotizacionDataSourceImpl({required this.firestore});

  /// Colección raíz "cotizaciones" (checklist de la guía de evaluación).
  /// Cada documento guarda el campo `userId` para poder filtrar el
  /// historial de cada usuario sin necesidad de sub-colecciones.
  CollectionReference<Map<String, dynamic>> get _collection =>
      firestore.collection('cotizaciones');

  @override
  Future<void> guardar({
    required String userId,
    required CotizacionModel model,
  }) async {
    await _collection.doc(model.id).set(model.toFirestore(userId: userId));
  }

  @override
  Future<List<CotizacionModel>> obtenerHistorial(String userId) async {
    final snapshot = await _collection
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .limit(50)
        .get();

    return snapshot.docs
        .map((doc) => CotizacionModel.fromFirestore(doc))
        .toList();
  }

  @override
  Future<void> eliminar({
    required String userId,
    required String cotizacionId,
  }) async {
    await _collection.doc(cotizacionId).delete();
  }
}
