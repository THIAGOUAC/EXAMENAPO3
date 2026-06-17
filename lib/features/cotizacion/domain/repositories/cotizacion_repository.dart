// lib/features/cotizacion/domain/repositories/cotizacion_repository.dart
import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../entities/cotizacion_entity.dart';

/// Contrato del repositorio de cotizaciones.
///
/// Pertenece a la capa Domain. El controller depende únicamente de esta
/// abstracción, nunca de Firestore directamente (Clean Architecture).
abstract class CotizacionRepository {
  /// Guarda (crea o actualiza) una cotización en Firestore.
  Future<Either<Failure, Unit>> guardarCotizacion({
    required String userId,
    required CotizacionEntity cotizacion,
  });

  /// Obtiene el historial de cotizaciones del usuario, más recientes primero.
  Future<Either<Failure, List<CotizacionEntity>>> obtenerHistorial(
    String userId,
  );

  /// Elimina una cotización del historial del usuario.
  Future<Either<Failure, Unit>> eliminarCotizacion({
    required String userId,
    required String cotizacionId,
  });
}
