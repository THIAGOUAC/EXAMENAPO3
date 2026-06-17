// ============================================================================
//  main.dart
// ============================================================================

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'firebase_options.dart';

import 'core/di/injection_container.dart' as di;
import 'core/theme/app_theme.dart';
import 'core/router/app_router.dart';

import 'core/providers/firebase_providers.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ── Inicializar Firebase ────────────────────────────────────────────────
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // ── Inyección de dependencias ───────────────────────────────────────────
  await di.init();

  runApp(
    const ProviderScope(
      child: ArtesaniasApp(),
    ),
  );
}

class ArtesaniasApp extends ConsumerWidget {
  const ArtesaniasApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Escucha reactiva del estado Firebase Auth
    ref.watch(authStateProvider);

    return MaterialApp.router(
      title: 'Artesanías Andinas',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      darkTheme: AppTheme.darkTheme,
      // Forzamos el tema claro siempre. Muchos widgets de la app usan
      // colores de fondo claros "hardcodeados" (Colors.orange.shade50,
      // Colors.teal.shade50, etc.) sin fijar el color del texto; si el
      // teléfono está en modo oscuro, el texto hereda el color claro del
      // darkTheme y queda invisible sobre esos fondos. Bloquear el modo
      // claro evita ese problema sin tener que tocar cada widget.
      themeMode: ThemeMode.light,
      routerConfig: appRouter(ref),
    );
  }
}
