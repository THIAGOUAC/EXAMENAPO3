// test/features/cotizacion/cotizacion_test.dart
import 'dart:io';
import 'dart:typed_data';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:local_auth/local_auth.dart';

import 'package:artesanias_andinas/core/errors/failures.dart';

import 'package:artesanias_andinas/features/auth/data/datasources/biometric_datasource.dart';
import 'package:artesanias_andinas/features/auth/domain/usecases/authenticate_biometric_usecase.dart';

import 'package:artesanias_andinas/features/location/domain/entities/location_entity.dart';
import 'package:artesanias_andinas/features/location/domain/repositories/location_repository.dart';
import 'package:artesanias_andinas/features/location/domain/usecases/get_current_location_usecase.dart';

import 'package:artesanias_andinas/features/vision_analysis/domain/entities/craft_analysis_entity.dart';
import 'package:artesanias_andinas/features/vision_analysis/domain/repositories/image_analysis_repository.dart';
import 'package:artesanias_andinas/features/vision_analysis/domain/usecases/analyze_image_usecase.dart';

import 'package:artesanias_andinas/features/cotizacion/data/datasources/cotizacion_datasource.dart';
import 'package:artesanias_andinas/features/cotizacion/data/models/cotizacion_model.dart';
import 'package:artesanias_andinas/features/cotizacion/data/repositories/cotizacion_repository_impl.dart';
import 'package:artesanias_andinas/features/cotizacion/domain/entities/cotizacion_entity.dart';
import 'package:artesanias_andinas/features/cotizacion/domain/repositories/cotizacion_repository.dart';
import 'package:artesanias_andinas/features/cotizacion/presentation/controllers/cotizacion_controller.dart';

// ════════════════════════════════════════════════════════════════════════
// FAKES — implementaciones manuales de las interfaces abstractas.
// No requieren build_runner / mockito porque solo necesitamos respuestas
// fijas y predecibles para cada test.
// ════════════════════════════════════════════════════════════════════════

class FakeBiometricDataSource implements BiometricDataSource {
  bool authenticateResult;
  bool deviceSupported;

  FakeBiometricDataSource({
    this.authenticateResult = true,
    this.deviceSupported = true,
  });

  @override
  Future<bool> isDeviceSupported() async => deviceSupported;

  @override
  Future<bool> canCheckBiometrics() async => deviceSupported;

  @override
  Future<List<BiometricType>> getAvailableBiometrics() async => [];

  @override
  Future<bool> authenticate({required String reason}) async =>
      authenticateResult;
}

class FakeImageAnalysisRepository implements ImageAnalysisRepository {
  final List<String> chunksToEmit;

  FakeImageAnalysisRepository({this.chunksToEmit = const []});

  @override
  Stream<Either<Failure, String>> analyzeImage({
    required Uint8List imageBytes,
    required AnalysisMode mode,
    String? productContext,
  }) {
    return Stream.fromIterable(chunksToEmit.map((c) => Right(c)));
  }

  @override
  Stream<Either<Failure, String>> askAboutImage({
    required Uint8List imageBytes,
    required String question,
  }) =>
      throw UnimplementedError();

  @override
  Future<Either<Failure, Unit>> saveAnalysis({
    required String userId,
    required CraftAnalysisEntity analysis,
  }) =>
      throw UnimplementedError();

  @override
  Future<Either<Failure, List<CraftAnalysisEntity>>> getAnalysisHistory(
    String userId,
  ) =>
      throw UnimplementedError();
}

class FakeLocationRepository implements LocationRepository {
  final LocationEntity ubicacion;

  FakeLocationRepository(this.ubicacion);

  @override
  Future<Either<Failure, LocationEntity>> getCurrentLocation() async =>
      Right(ubicacion);

  @override
  Stream<Either<Failure, LocationEntity>> watchLocation() =>
      throw UnimplementedError();

  @override
  Future<Either<Failure, bool>> checkLocationPermission() =>
      throw UnimplementedError();

  @override
  Future<Either<Failure, bool>> requestLocationPermission() =>
      throw UnimplementedError();
}

class FakeCotizacionRepository implements CotizacionRepository {
  Either<Failure, Unit> guardarResult = const Right(unit);
  Either<Failure, List<CotizacionEntity>> historialResult =
      const Right(<CotizacionEntity>[]);

  CotizacionEntity? ultimaCotizacionGuardada;

  @override
  Future<Either<Failure, Unit>> guardarCotizacion({
    required String userId,
    required CotizacionEntity cotizacion,
  }) async {
    ultimaCotizacionGuardada = cotizacion;
    return guardarResult;
  }

  @override
  Future<Either<Failure, List<CotizacionEntity>>> obtenerHistorial(
    String userId,
  ) async =>
      historialResult;

  @override
  Future<Either<Failure, Unit>> eliminarCotizacion({
    required String userId,
    required String cotizacionId,
  }) async =>
      const Right(unit);
}

class FakeCotizacionDataSource implements CotizacionDataSource {
  bool lanzarErrorAlGuardar;
  List<CotizacionModel> historial;

  FakeCotizacionDataSource({
    this.lanzarErrorAlGuardar = false,
    this.historial = const [],
  });

  @override
  Future<void> guardar({
    required String userId,
    required CotizacionModel model,
  }) async {
    if (lanzarErrorAlGuardar) {
      throw Exception('Firestore no disponible');
    }
  }

  @override
  Future<List<CotizacionModel>> obtenerHistorial(String userId) async =>
      historial;

  @override
  Future<void> eliminar({
    required String userId,
    required String cotizacionId,
  }) async {}
}

// ════════════════════════════════════════════════════════════════════════
// DATOS DE PRUEBA
// ════════════════════════════════════════════════════════════════════════

const _markdownCotizacionCompleta = '''
## Tipo de Artesanía
**Clasificación:** Textil

## Técnica Utilizada
**Técnica:** Tejido a telar de cintura

## Origen Regional
**Región:** Cusco

## Materiales
**Materiales:** Lana de alpaca, tintes naturales

## Cotización
**Precio USD:** \$15 - \$30
**Precio Soles:** S/ 55 - S/ 110
**Factores:** Calidad del tejido, antigüedad

## Consejos para el Comprador
- Conservación: Evitar la humedad
- Autenticidad y valor cultural: Representa la cosmovisión andina
''';

final _tUbicacion = LocationEntity(
  latitude: -13.5319,
  longitude: -71.9675,
  accuracy: 15.0,
  timestamp: DateTime(2026, 6, 16),
);

void main() {
  // ──────────────────────────────────────────────────────────────────────
  group('CotizacionEntity — reglas de negocio', () {
    final base = CotizacionEntity(
      id: '1',
      imagePath: '/tmp/foto.jpg',
      analysisText: 'texto',
      createdAt: DateTime(2026, 6, 16),
    );

    test('tieneUbicacion es false cuando no hay ubicación', () {
      expect(base.tieneUbicacion, isFalse);
    });

    test('tieneUbicacion es true cuando hay ubicación', () {
      final conUbicacion = base.copyWith(ubicacion: _tUbicacion);
      expect(conUbicacion.tieneUbicacion, isTrue);
    });

    test('tienePrecio es false si no se extrajo ningún precio', () {
      expect(base.tienePrecio, isFalse);
    });

    test('tienePrecio es true si se extrajo al menos un precio', () {
      final conPrecio = base.copyWith(precioEstimadoUsd: '\$15 - \$30');
      expect(conPrecio.tienePrecio, isTrue);
    });

    test('resumen usa valores por defecto cuando faltan datos', () {
      expect(base.resumen, 'Artesanía · origen desconocido');
    });

    test('resumen combina tipo y origen cuando están presentes', () {
      final completa = base.copyWith(tipo: 'Textil', origen: 'Cusco');
      expect(completa.resumen, 'Textil · Cusco');
    });
  });

  // ──────────────────────────────────────────────────────────────────────
  group('CotizacionParser — extracción de datos del análisis de Gemini', () {
    test('extrae tipo, técnica, origen, materiales y precios', () {
      final datos = CotizacionParser.parse(_markdownCotizacionCompleta);

      expect(datos['tipo'], 'Textil');
      expect(datos['tecnica'], 'Tejido a telar de cintura');
      expect(datos['origen'], 'Cusco');
      expect(datos['materiales'], 'Lana de alpaca, tintes naturales');
      expect(datos['precioUsd'], '\$15 - \$30');
      expect(datos['precioSoles'], 'S/ 55 - S/ 110');
    });

    test('devuelve null para campos marcados como "No identificado"', () {
      const texto = '**Clasificación:** No identificado';
      final datos = CotizacionParser.parse(texto);

      expect(datos['tipo'], isNull);
    });

    test('devuelve null para campos ausentes en el texto', () {
      final datos = CotizacionParser.parse('texto sin formato esperado');

      expect(datos['tipo'], isNull);
      expect(datos['precioUsd'], isNull);
    });
  });

  // ──────────────────────────────────────────────────────────────────────
  group('CotizacionRepositoryImpl', () {
    test('guardarCotizacion retorna Right(unit) cuando el dataSource '
        'tiene éxito', () async {
      final fakeDataSource = FakeCotizacionDataSource();
      final repository = CotizacionRepositoryImpl(dataSource: fakeDataSource);

      final cotizacion = CotizacionEntity(
        id: '1',
        imagePath: '/tmp/foto.jpg',
        analysisText: _markdownCotizacionCompleta,
        createdAt: DateTime(2026, 6, 16),
      );

      final result = await repository.guardarCotizacion(
        userId: 'user-1',
        cotizacion: cotizacion,
      );

      expect(result, const Right(unit));
    });

    test('guardarCotizacion retorna CotizacionFailure si el dataSource '
        'lanza una excepción', () async {
      final fakeDataSource =
          FakeCotizacionDataSource(lanzarErrorAlGuardar: true);
      final repository = CotizacionRepositoryImpl(dataSource: fakeDataSource);

      final cotizacion = CotizacionEntity(
        id: '1',
        imagePath: '/tmp/foto.jpg',
        analysisText: _markdownCotizacionCompleta,
        createdAt: DateTime(2026, 6, 16),
      );

      final result = await repository.guardarCotizacion(
        userId: 'user-1',
        cotizacion: cotizacion,
      );

      expect(result.isLeft(), isTrue);
      result.fold(
        (failure) => expect(failure, isA<CotizacionFailure>()),
        (_) => fail('Se esperaba un Failure'),
      );
    });

    test('obtenerHistorial retorna la lista entregada por el dataSource',
        () async {
      final modelo = CotizacionModel.initial(imagePath: '/tmp/foto.jpg');
      final fakeDataSource = FakeCotizacionDataSource(historial: [modelo]);
      final repository = CotizacionRepositoryImpl(dataSource: fakeDataSource);

      final result = await repository.obtenerHistorial('user-1');

      expect(result, isA<Right<Failure, List<CotizacionEntity>>>());
      result.fold(
        (_) => fail('Se esperaba una lista de cotizaciones'),
        (lista) => expect(lista.length, 1),
      );
    });
  });

  // ──────────────────────────────────────────────────────────────────────
  group('CotizacionNotifier (controller)', () {
    late File tempImage;

    setUp(() {
      tempImage = File(
        '${Directory.systemTemp.path}/cotizacion_test_${DateTime.now().microsecondsSinceEpoch}.jpg',
      )..writeAsBytesSync([0, 1, 2, 3]);
    });

    tearDown(() {
      if (tempImage.existsSync()) {
        tempImage.deleteSync();
      }
    });

    CotizacionNotifier buildNotifier({
      bool biometriaExitosa = true,
      List<String> chunks = const [],
      FakeCotizacionRepository? cotizacionRepository,
    }) {
      final authenticate = AuthenticateBiometricUseCase(
        FakeBiometricDataSource(authenticateResult: biometriaExitosa),
      );
      final analyzeImage = AnalyzeImageUseCase(
        FakeImageAnalysisRepository(chunksToEmit: chunks),
      );
      final getLocation = GetCurrentLocationUseCase(
        FakeLocationRepository(_tUbicacion),
      );

      return CotizacionNotifier(
        authenticate,
        analyzeImage,
        getLocation,
        cotizacionRepository ?? FakeCotizacionRepository(),
      );
    }

    test('verificarAccesoModulo marca isAuthenticated en true cuando la '
        'biometría tiene éxito', () async {
      final notifier = buildNotifier(biometriaExitosa: true);

      await notifier.verificarAccesoModulo();

      expect(notifier.state.isAuthenticated, isTrue);
      expect(notifier.state.isAuthenticating, isFalse);
      expect(notifier.state.error, isNull);
    });

    test('verificarAccesoModulo registra un error cuando la biometría '
        'falla', () async {
      final notifier = buildNotifier(biometriaExitosa: false);

      await notifier.verificarAccesoModulo();

      expect(notifier.state.isAuthenticated, isFalse);
      expect(notifier.state.error, isNotNull);
    });

    test('analizarFoto acumula los tokens de Gemini, extrae los datos de '
        'la cotización y captura la ubicación GPS', () async {
      final notifier = buildNotifier(
        chunks: [
          '## Tipo de Artesanía\n**Clasificación:** Textil\n\n',
          '## Origen Regional\n**Región:** Cusco\n\n',
          '## Cotización\n**Precio USD:** \$15 - \$30\n',
        ],
      );

      await notifier.analizarFoto(tempImage.path);

      final draft = notifier.state.draft;

      expect(notifier.state.isAnalyzing, isFalse);
      expect(draft, isNotNull);
      expect(draft!.isStreaming, isFalse);
      expect(draft.tipo, 'Textil');
      expect(draft.origen, 'Cusco');
      expect(draft.precioEstimadoUsd, '\$15 - \$30');
      // capturarUbicacion() se dispara automáticamente al finalizar.
      expect(draft.ubicacion, _tUbicacion);
    });

    test('guardarCotizacion re-verifica la biometría y persiste vía el '
        'repositorio antes de refrescar el historial', () async {
      final fakeRepo = FakeCotizacionRepository();
      final notifier = buildNotifier(
        chunks: ['**Clasificación:** Cerámica'],
        cotizacionRepository: fakeRepo,
      );

      await notifier.analizarFoto(tempImage.path);

      final guardada = CotizacionModel.fromEntity(
        notifier.state.draft!.copyWith(),
      );
      fakeRepo.historialResult = Right([guardada]);

      await notifier.guardarCotizacion(userId: 'user-1');

      expect(notifier.state.isSaving, isFalse);
      expect(notifier.state.error, isNull);
      expect(fakeRepo.ultimaCotizacionGuardada, isNotNull);
      expect(notifier.state.historial.length, 1);
    });

    test('guardarCotizacion no persiste si la re-verificación biométrica '
        'falla', () async {
      final fakeRepo = FakeCotizacionRepository();
      final notifier = buildNotifier(
        biometriaExitosa: false,
        chunks: ['**Clasificación:** Cerámica'],
        cotizacionRepository: fakeRepo,
      );

      await notifier.analizarFoto(tempImage.path);
      await notifier.guardarCotizacion(userId: 'user-1');

      expect(fakeRepo.ultimaCotizacionGuardada, isNull);
      expect(notifier.state.isSaving, isFalse);
      expect(notifier.state.error, isNotNull);
    });
  });
}
