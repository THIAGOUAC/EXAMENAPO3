// lib/features/cotizacion/presentation/pages/cotizacion_page.dart
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/providers/firebase_providers.dart';
import '../../../camera/presentation/controllers/camera_controller.dart';
import '../controllers/cotizacion_controller.dart';
import '../widgets/cotizacion_card.dart';
import '../widgets/cotizacion_map.dart';

class CotizacionPage extends ConsumerStatefulWidget {
  const CotizacionPage({super.key});

  @override
  ConsumerState<CotizacionPage> createState() => _CotizacionPageState();
}

class _CotizacionPageState extends ConsumerState<CotizacionPage> {
  bool _esPublica = true;

  @override
  void initState() {
    super.initState();

    // Verificar biometría apenas se entra al módulo.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(cotizacionProvider.notifier).verificarAccesoModulo();
    });
  }

  String? get _userId => ref.read(currentUidProvider);

  void _abrirSelectorDeFoto() {
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Wrap(
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt),
                title: const Text('Tomar foto'),
                onTap: () {
                  Navigator.of(context).pop();
                  ref.read(cameraProvider.notifier).takePhoto();
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library),
                title: const Text('Elegir de galería'),
                onTap: () {
                  Navigator.of(context).pop();
                  ref.read(cameraProvider.notifier).pickFromGallery();
                },
              ),
            ],
          ),
        );
      },
    );
  }

  void _abrirHistorial() {
    final userId = _userId;

    if (userId == null) return;

    ref.read(cotizacionProvider.notifier).cargarHistorial(userId);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.6,
          minChildSize: 0.3,
          maxChildSize: 0.9,
          expand: false,
          builder: (context, scrollController) {
            return Consumer(
              builder: (context, ref, _) {
                final state = ref.watch(cotizacionProvider);

                return Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Mis cotizaciones',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 8),
                      if (state.isLoadingHistorial)
                        const Expanded(
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (state.historial.isEmpty)
                        const Expanded(
                          child: Center(
                            child: Text(
                              'Todavía no tienes cotizaciones guardadas.',
                              style: TextStyle(color: Colors.grey),
                            ),
                          ),
                        )
                      else
                        Expanded(
                          child: ListView.builder(
                            controller: scrollController,
                            itemCount: state.historial.length,
                            itemBuilder: (context, index) {
                              final c = state.historial[index];

                              return CotizacionCard(
                                cotizacion: c,
                                onDelete: () {
                                  final userId = _userId;
                                  if (userId == null) return;

                                  ref
                                      .read(cotizacionProvider.notifier)
                                      .eliminarCotizacion(
                                        userId: userId,
                                        cotizacionId: c.id,
                                      );
                                },
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(cotizacionProvider);

    // Cuando la cámara/galería entrega una foto, lanzar el análisis de IA.
    ref.listen<CameraState>(cameraProvider, (previous, next) {
      final yaSeProceso = previous?.status == CameraStatus.success;

      if (next.status == CameraStatus.success &&
          !yaSeProceso &&
          next.photo != null) {
        ref
            .read(cotizacionProvider.notifier)
            .analizarFoto(next.photo!.localPath);
        ref.read(cameraProvider.notifier).reset();
      }

      if (next.status == CameraStatus.error &&
          next.errorMessage != null &&
          context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(next.errorMessage!)),
        );
      }
    });

    ref.listen<CotizacionState>(cotizacionProvider, (previous, next) {
      if (next.error != null && next.error != previous?.error) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.error!),
            backgroundColor: Colors.orange,
          ),
        );
      }
    });

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cotizar Artesanía'),
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            tooltip: 'Historial',
            onPressed: state.isAuthenticated ? _abrirHistorial : null,
          ),
        ],
      ),
      body: _buildBody(state),
      floatingActionButton: state.isAuthenticated
          ? FloatingActionButton.extended(
              onPressed: state.isAnalyzing ? null : _abrirSelectorDeFoto,
              icon: const Icon(Icons.camera_alt),
              label: const Text('Nueva cotización'),
              backgroundColor: Colors.teal,
            )
          : null,
    );
  }

  Widget _buildBody(CotizacionState state) {
    if (state.isAuthenticating) {
      return const Center(child: CircularProgressIndicator());
    }

    if (!state.isAuthenticated) {
      return _buildBiometricPrompt();
    }

    if (state.draft == null) {
      return _buildEmptyView();
    }

    return _buildResultView(state);
  }

  Widget _buildBiometricPrompt() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.fingerprint, size: 64, color: Colors.teal),
            const SizedBox(height: 16),
            const Text(
              'Verifica tu identidad para cotizar artesanías',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () =>
                  ref.read(cotizacionProvider.notifier).verificarAccesoModulo(),
              icon: const Icon(Icons.lock_open),
              label: const Text('Verificar identidad'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyView() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.request_quote, size: 64, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            const Text(
              'Toca "Nueva cotización" y fotografía una artesanía para '
              'que Tupac te ayude a tasarla.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultView(CotizacionState state) {
    final draft = state.draft!;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.file(
              File(draft.imagePath),
              height: 200,
              width: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
          const SizedBox(height: 16),
          if (state.isAnalyzing && draft.analysisText.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Column(
                  children: [
                    CircularProgressIndicator(color: Colors.teal),
                    SizedBox(height: 12),
                    Text(
                      'Tupac está tasando la artesanía...',
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),
            )
          else
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MarkdownBody(
                      data: draft.analysisText,
                      selectable: true,
                      styleSheet: MarkdownStyleSheet(
                        p: const TextStyle(fontSize: 15, height: 1.5),
                        h2: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                          color: Colors.teal,
                        ),
                        strong: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    if (draft.isStreaming)
                      const Text(
                        '▌',
                        style: TextStyle(color: Colors.teal, fontSize: 18),
                      ),
                  ],
                ),
              ),
            ),

          const Divider(height: 32),

          // ── Ubicación GPS ──────────────────────────────────────────
          if (draft.ubicacion != null)
            CotizacionMap(ubicacion: draft.ubicacion!)
          else if (!state.isAnalyzing)
            TextButton.icon(
              onPressed: () =>
                  ref.read(cotizacionProvider.notifier).capturarUbicacion(),
              icon: const Icon(Icons.location_searching),
              label: const Text('Capturar ubicación del taller'),
            ),

          const SizedBox(height: 16),

          // ── Visibilidad de la cotización ───────────────────────────
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Hacer pública esta cotización'),
            subtitle: const Text(
              'Otros usuarios podrán verla en la vitrina de la app',
              style: TextStyle(fontSize: 12),
            ),
            value: _esPublica,
            onChanged: (value) => setState(() => _esPublica = value),
          ),

          const SizedBox(height: 8),

          // ── Acciones ────────────────────────────────────────────────
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: draft.analysisText.isEmpty
                      ? null
                      : () => context.push(
                            '/chat',
                            extra: {
                              'productName': 'Cotización: ${draft.resumen}',
                              'productContext': draft.analysisText,
                            },
                          ),
                  icon: const Icon(Icons.chat),
                  label: const Text('Preguntar a Tupac'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: state.isSaving || draft.analysisText.isEmpty
                      ? null
                      : () {
                          final userId = _userId;

                          if (userId == null) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                  'Inicia sesión para guardar cotizaciones.',
                                ),
                              ),
                            );
                            return;
                          }

                          ref.read(cotizacionProvider.notifier).guardarCotizacion(
                                userId: userId,
                                esPublica: _esPublica,
                              );
                        },
                  icon: state.isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.save),
                  label: const Text('Guardar'),
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          TextButton(
            onPressed: () => ref.read(cotizacionProvider.notifier).reset(),
            child: const Text('Nueva cotización'),
          ),
        ],
      ),
    );
  }
}
