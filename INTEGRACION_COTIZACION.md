# Módulo "Cotización de Artesanías" — integración

## Archivos NUEVOS (cópialos directo a tu proyecto, mismas rutas)
```
lib/features/cotizacion/domain/entities/cotizacion_entity.dart
lib/features/cotizacion/domain/repositories/cotizacion_repository.dart
lib/features/cotizacion/data/datasources/cotizacion_datasource.dart
lib/features/cotizacion/data/models/cotizacion_model.dart
lib/features/cotizacion/data/repositories/cotizacion_repository_impl.dart
lib/features/cotizacion/presentation/controllers/cotizacion_controller.dart
lib/features/cotizacion/presentation/pages/cotizacion_page.dart
lib/features/cotizacion/presentation/widgets/cotizacion_card.dart
lib/features/cotizacion/presentation/widgets/cotizacion_map.dart
test/features/cotizacion/cotizacion_test.dart
```

## Archivos MODIFICADOS (reemplaza los tuyos por estos)
```
lib/features/vision_analysis/data/datasources/vision_datasource.dart
  → se agregó _promptCotizacion y el branch para AnalysisMode.custom.
    El modo quick/detailed no cambió.

lib/core/di/injection_container.dart
  → se registró CotizacionDataSource y CotizacionRepository al final de init().

lib/core/router/app_router.dart
  → se agregó la ruta GoRoute('/cotizacion').

lib/core/errors/failures.dart
  → se agregó la clase CotizacionFailure.

lib/features/products/presentation/pages/product_list_page.dart
  → se agregó un IconButton "Cotizar" en el AppBar que navega a /cotizacion.
```

## Regla de seguridad de Firestore que necesitas añadir

El módulo escribe en la colección raíz `cotizaciones` (como pide el checklist
de la guía), con un campo `userId` en cada documento para filtrar el
historial de cada usuario. Agrega esto a tus reglas de Firestore:

```
match /cotizaciones/{cotizacionId} {
  allow read: if request.auth != null &&
    (resource.data.esPublica == true || resource.data.userId == request.auth.uid);
  allow create: if request.auth != null && request.resource.data.userId == request.auth.uid;
  allow update, delete: if request.auth != null && resource.data.userId == request.auth.uid;
}
```

## Cómo correr los tests

```
flutter test test/features/cotizacion/
```

Los tests usan fakes manuales (no mockito/build_runner) para
BiometricDataSource, ImageAnalysisRepository, LocationRepository y
CotizacionRepository/DataSource, así que corren sin generar código.

## Checklist de la guía — cómo quedó cubierto

- [x] BiometricButton/verificación integrada: `verificarAccesoModulo()` al
      entrar al módulo + segunda verificación en `guardarCotizacion()`.
- [x] Prompt personalizado para cotización en `vision_datasource.dart`.
- [x] Captura de ubicación con `GetCurrentLocationUseCase` (reutilizado).
- [x] Chatbot con contexto usando `chatProvider`/`ChatPage` (navegación
      `context.push('/chat', extra: {...})`, sin tocar el feature de chat).
- [x] Guardado en Firestore en colección `cotizaciones`.
- [x] Mapa mostrando ubicación (reutiliza `GpsTrackMap` del Lab 17).
- [x] Historial de cotizaciones (bottom sheet desde el ícono de historial).
- [x] Tests unitarios (14 tests: entity, parser/model, repository,
      controller) — supera el mínimo de 3.
