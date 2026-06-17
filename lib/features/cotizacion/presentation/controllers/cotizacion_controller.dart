// lib/features/cotizacion/presentation/controllers/cotizacion_controller.dart
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/di/injection_container.dart';
import '../../../../core/usecases/usecase.dart';
import '../../../auth/domain/usecases/authenticate_biometric_usecase.dart';
import '../../../location/domain/entities/location_entity.dart';
import '../../../location/domain/usecases/get_current_location_usecase.dart';
import '../../../vision_analysis/domain/entities/craft_analysis_entity.dart';
import '../../../vision_analysis/domain/usecases/analyze_image_usecase.dart';
import '../../data/models/cotizacion_model.dart';
import '../../domain/entities/cotizacion_entity.dart';
import '../../domain/repositories/cotizacion_repository.dart';

class CotizacionState {
  final bool isAuthenticating;
  final bool isAuthenticated;
  final bool isAnalyzing;
  final bool isSaving;
  final bool isLoadingHistorial;
  final String? error;
  final CotizacionEntity? draft;
  final List<CotizacionEntity> historial;

  const CotizacionState({
    this.isAuthenticating = false,
    this.isAuthenticated = false,
    this.isAnalyzing = false,
    this.isSaving = false,
    this.isLoadingHistorial = false,
    this.error,
    this.draft,
    this.historial = const [],
  });

  CotizacionState copyWith({
    bool? isAuthenticating,
    bool? isAuthenticated,
    bool? isAnalyzing,
    bool? isSaving,
    bool? isLoadingHistorial,
    String? error,
    bool clearError = false,
    CotizacionEntity? draft,
    bool clearDraft = false,
    List<CotizacionEntity>? historial,
  }) {
    return CotizacionState(
      isAuthenticating: isAuthenticating ?? this.isAuthenticating,
      isAuthenticated: isAuthenticated ?? this.isAuthenticated,
      isAnalyzing: isAnalyzing ?? this.isAnalyzing,
      isSaving: isSaving ?? this.isSaving,
      isLoadingHistorial: isLoadingHistorial ?? this.isLoadingHistorial,
      error: clearError ? null : error ?? this.error,
      draft: clearDraft ? null : draft ?? this.draft,
      historial: historial ?? this.historial,
    );
  }
}

class CotizacionNotifier extends StateNotifier<CotizacionState> {
  final AuthenticateBiometricUseCase _authenticate;
  final AnalyzeImageUseCase _analyzeImage;
  final GetCurrentLocationUseCase _getLocation;
  final CotizacionRepository _repository;

  CotizacionNotifier(
    this._authenticate,
    this._analyzeImage,
    this._getLocation,
    this._repository,
  ) : super(const CotizacionState());

  /// 0. Verifica la biometría para *entrar* al módulo de cotización.
  /// Es independiente de [_verificarBiometriaParaGuardar]: aquí se protege
  /// el acceso a la pantalla, allá se protege la escritura en Firestore.
  Future<void> verificarAccesoModulo() async {
    state = state.copyWith(isAuthenticating: true, clearError: true);

    final result = await _authenticate(
      const AuthenticateBiometricParams(
        reason: 'Verifica tu identidad para cotizar artesanías',
      ),
    );

    result.fold(
      (failure) => state = state.copyWith(
        isAuthenticating: false,
        isAuthenticated: false,
        error: failure.message,
      ),
      (autenticado) => state = state.copyWith(
        isAuthenticating: false,
        isAuthenticated: autenticado,
        error: autenticado ? null : 'No se pudo verificar tu identidad.',
      ),
    );
  }

  /// 1. Tomar/seleccionar foto → analizar con Gemini usando el prompt de
  ///    cotización y, al terminar, capturar la ubicación GPS del taller.
  Future<void> analizarFoto(String imagePath) async {
    state = state.copyWith(
      isAnalyzing: true,
      clearError: true,
      draft: CotizacionModel.initial(imagePath: imagePath),
    );

    try {
      final bytes = await File(imagePath).readAsBytes();

      final params = AnalyzeImageParams(
        imageBytes: bytes,
        // AnalysisMode.custom dispara el prompt de cotización dedicado
        // en VisionDataSourceImpl (ver vision_datasource.dart, Lab 20).
        mode: AnalysisMode.custom,
      );

      var accumulated = '';

      await for (final chunk in _analyzeImage(params)) {
        chunk.fold(
          (failure) {
            state = state.copyWith(
              isAnalyzing: false,
              error: failure.message,
              draft: state.draft?.copyWith(isStreaming: false),
            );
          },
          (token) {
            accumulated += token;

            state = state.copyWith(
              draft: state.draft?.copyWith(analysisText: accumulated),
            );
          },
        );
      }

      final extraido = CotizacionParser.parse(accumulated);

      state = state.copyWith(
        isAnalyzing: false,
        draft: state.draft?.copyWith(
          analysisText: accumulated,
          isStreaming: false,
          tipo: extraido['tipo'],
          tecnica: extraido['tecnica'],
          origen: extraido['origen'],
          materiales: extraido['materiales'],
          precioEstimadoUsd: extraido['precioUsd'],
          precioEstimadoSoles: extraido['precioSoles'],
        ),
      );

      await capturarUbicacion();
    } catch (e) {
      state = state.copyWith(isAnalyzing: false, error: e.toString());
    }
  }

  /// 2. Capturar la ubicación GPS de la tienda/taller.
  Future<void> capturarUbicacion() async {
    final result = await _getLocation(NoParams());

    result.fold(
      (failure) => state = state.copyWith(error: failure.message),
      (LocationEntity ubicacion) => state = state.copyWith(
        draft: state.draft?.copyWith(ubicacion: ubicacion),
      ),
    );
  }

  /// Verificación biométrica previa al guardado. Se hace de nuevo aquí
  /// (además del desbloqueo inicial del módulo) porque guardar en
  /// Firestore es la acción sensible que realmente queremos proteger.
  Future<bool> _verificarBiometriaParaGuardar() async {
    final result = await _authenticate(
      const AuthenticateBiometricParams(
        reason: 'Verifica tu identidad para guardar esta cotización',
      ),
    );

    return result.fold(
      (failure) {
        state = state.copyWith(error: failure.message);
        return false;
      },
      (autenticado) {
        if (!autenticado) {
          state = state.copyWith(
            error: 'No se pudo verificar tu identidad.',
          );
        }
        return autenticado;
      },
    );
  }

  /// 3. Guardar la cotización actual en Firestore.
  Future<void> guardarCotizacion({
    required String userId,
    bool esPublica = true,
  }) async {
    final draft = state.draft;

    if (draft == null || draft.analysisText.isEmpty) {
      state = state.copyWith(
        error: 'Primero analiza una foto antes de guardar.',
      );
      return;
    }

    state = state.copyWith(isSaving: true, clearError: true);

    final autorizado = await _verificarBiometriaParaGuardar();

    if (!autorizado) {
      state = state.copyWith(isSaving: false);
      return;
    }

    final cotizacion = draft.copyWith(esPublica: esPublica);

    final result = await _repository.guardarCotizacion(
      userId: userId,
      cotizacion: cotizacion,
    );

    await result.fold(
      (failure) async {
        state = state.copyWith(isSaving: false, error: failure.message);
      },
      (_) async {
        state = state.copyWith(isSaving: false, draft: cotizacion);
        await cargarHistorial(userId);
      },
    );
  }

  /// 4. Cargar el historial de cotizaciones del usuario.
  Future<void> cargarHistorial(String userId) async {
    state = state.copyWith(isLoadingHistorial: true, clearError: true);

    final result = await _repository.obtenerHistorial(userId);

    result.fold(
      (failure) => state = state.copyWith(
        isLoadingHistorial: false,
        error: failure.message,
      ),
      (historial) => state = state.copyWith(
        isLoadingHistorial: false,
        historial: historial,
      ),
    );
  }

  Future<void> eliminarCotizacion({
    required String userId,
    required String cotizacionId,
  }) async {
    final result = await _repository.eliminarCotizacion(
      userId: userId,
      cotizacionId: cotizacionId,
    );

    result.fold(
      (failure) => state = state.copyWith(error: failure.message),
      (_) => state = state.copyWith(
        historial: state.historial
            .where((c) => c.id != cotizacionId)
            .toList(),
      ),
    );
  }

  /// Reinicia el draft actual para empezar una nueva cotización,
  /// conservando el historial ya cargado.
  void reset() {
    state = state.copyWith(clearDraft: true, clearError: true);
  }
}

final cotizacionProvider =
    StateNotifierProvider.autoDispose<CotizacionNotifier, CotizacionState>(
  (ref) {
    return CotizacionNotifier(
      sl<AuthenticateBiometricUseCase>(),
      sl<AnalyzeImageUseCase>(),
      sl<GetCurrentLocationUseCase>(),
      sl<CotizacionRepository>(),
    );
  },
);
