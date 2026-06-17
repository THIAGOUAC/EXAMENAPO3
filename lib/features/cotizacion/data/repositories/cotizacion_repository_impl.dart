// lib/features/cotizacion/data/repositories/cotizacion_repository_impl.dart
import 'package:dartz/dartz.dart';

import '../../../../core/errors/failures.dart';
import '../../domain/entities/cotizacion_entity.dart';
import '../../domain/repositories/cotizacion_repository.dart';
import '../datasources/cotizacion_datasource.dart';
import '../models/cotizacion_model.dart';

class CotizacionRepositoryImpl implements CotizacionRepository {
  final CotizacionDataSource dataSource;

  const CotizacionRepositoryImpl({required this.dataSource});

  @override
  Future<Either<Failure, Unit>> guardarCotizacion({
    required String userId,
    required CotizacionEntity cotizacion,
  }) async {
    try {
      final model = CotizacionModel.fromEntity(cotizacion);

      await dataSource.guardar(userId: userId, model: model);

      return const Right(unit);
    } catch (e) {
      return Left(CotizacionFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, List<CotizacionEntity>>> obtenerHistorial(
    String userId,
  ) async {
    try {
      final modelos = await dataSource.obtenerHistorial(userId);

      return Right(modelos);
    } catch (e) {
      return Left(CotizacionFailure(message: e.toString()));
    }
  }

  @override
  Future<Either<Failure, Unit>> eliminarCotizacion({
    required String userId,
    required String cotizacionId,
  }) async {
    try {
      await dataSource.eliminar(userId: userId, cotizacionId: cotizacionId);

      return const Right(unit);
    } catch (e) {
      return Left(CotizacionFailure(message: e.toString()));
    }
  }
}
