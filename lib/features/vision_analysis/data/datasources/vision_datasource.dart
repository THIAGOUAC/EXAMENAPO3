import 'dart:typed_data';

import 'package:firebase_ai/firebase_ai.dart';

import '../../domain/entities/craft_analysis_entity.dart';

const _promptRapido = '''
Analiza esta imagen de una artesanía andina en exactamente 3 líneas:
1. TIPO: ¿Qué tipo de artesanía es? (cerámica, textil, joyería, tallado...)
2. TÉCNICA: ¿Qué técnica artesanal se usó?
3. ORIGEN: ¿De qué región andina podría ser? (Cusco, Puno, Ayacucho...)

Sé conciso y preciso. Si no puedes identificar algo, dilo honestamente.
''';

const _promptDetallado = '''
Eres un experto en artesanías andinas del Perú. Analiza esta imagen en detalle:

## Identificación
- Tipo de artesanía:
- Técnica principal:
- Materiales probables:

## Origen Cultural
- Región andina probable:
- Pueblo o comunidad artesanal:
- Período o influencia cultural:

## Valor y Mercado
- Rango de precio estimado en USD:
- Demanda internacional:
- Cuidados y conservación:

## Valor Cultural
- Significado simbólico o historia de esta artesanía:

Responde en español. Si no ves claramente la artesanía, pide una foto con mejor iluminación.
''';

/// Prompt dedicado a la cotización de artesanías (módulo "Cotización").
///
/// El formato (encabezados + campos en negrita) es intencionalmente
/// estricto: CotizacionParser (en `cotizacion_model.dart`) extrae estos
/// mismos campos con expresiones regulares, así que si cambias el texto
/// de las etiquetas en negrita, también debes actualizar ese parser.
const _promptCotizacion = '''
Eres un experto tasador de artesanías andinas del Perú. Analiza esta imagen
y completa EXACTAMENTE este formato Markdown, sin omitir ninguna línea:

## Tipo de Artesanía
**Clasificación:** (textil, cerámica, joyería, tallado, orfebrería, otro)

## Técnica Utilizada
**Técnica:** (nombre breve de la técnica artesanal)

## Origen Regional
**Región:** (región andina probable: Cusco, Puno, Ayacucho, etc.)

## Materiales
**Materiales:** (lista breve separada por comas)

## Cotización
**Precio USD:** (rango estimado, ejemplo: \$15 - \$30)
**Precio Soles:** (rango estimado, ejemplo: S/ 55 - S/ 110)
**Factores:** (calidad, antigüedad, rareza u otros factores que afectan el precio)

## Consejos para el Comprador
- Conservación: (recomendaciones breves)
- Autenticidad y valor cultural: (breve nota)

Responde en español. Si no puedes identificar un campo con certeza, escribe
"No identificado" en ese campo en vez de omitirlo.
''';

abstract class VisionDataSource {
  Stream<String> analyzeImage({
    required Uint8List imageBytes,
    required AnalysisMode mode,
    String? productContext,
  });

  Stream<String> askAboutImage({
    required Uint8List imageBytes,
    required String question,
  });
}

class VisionDataSourceImpl implements VisionDataSource {
  late final GenerativeModel _model;

  VisionDataSourceImpl() {
    _model = FirebaseAI.googleAI().generativeModel(
      model: 'gemini-2.5-flash',
      generationConfig: GenerationConfig(
        temperature: 0.4,
        topK: 32,
        topP: 0.90,
        maxOutputTokens: 1024,
      ),
    );
  }

  @override
  Stream<String> analyzeImage({
    required Uint8List imageBytes,
    required AnalysisMode mode,
    String? productContext,
  }) async* {
    // AnalysisMode.custom se usa aquí para el módulo de Cotización
    // (lib/features/cotizacion). El modo "rápido"/"detallado" conserva
    // su comportamiento original sin cambios.
    var prompt = switch (mode) {
      AnalysisMode.quick => _promptRapido,
      AnalysisMode.detailed => _promptDetallado,
      AnalysisMode.custom => _promptCotizacion,
    };

    if (productContext != null && productContext.isNotEmpty) {
      prompt = 'Contexto del producto:\n$productContext\n\n$prompt';
    }

    yield* _generarConReintentos([
      Content.multi([
        TextPart(prompt),
        InlineDataPart('image/jpeg', imageBytes),
      ]),
    ]);
  }

  @override
  Stream<String> askAboutImage({
    required Uint8List imageBytes,
    required String question,
  }) async* {
    final prompt = '''
Responde esta pregunta sobre la artesanía de la imagen:

$question

Basa tu respuesta solo en lo que ves en la imagen. Si no puedes responder con certeza, dilo.
''';

    yield* _generarConReintentos([
      Content.multi([
        TextPart(prompt),
        InlineDataPart('image/jpeg', imageBytes),
      ]),
    ]);
  }

  /// Llama a Gemini con reintentos automáticos ante errores transitorios
  /// (modelo sobrecargado / "alta demanda" / cuota agotada momentáneamente).
  ///
  /// Solo reintenta si TODAVÍA no se emitió ningún texto al usuario (para
  /// no duplicar contenido a mitad de un streaming). Si el error no es
  /// transitorio, o ya se agotaron los reintentos, propaga un mensaje
  /// claro en español en vez del error crudo del SDK.
  Stream<String> _generarConReintentos(List<Content> contenido) async* {
    const maxIntentos = 3;
    var intento = 0;
    var seEmitioAlgo = false;

    while (true) {
      intento++;

      try {
        final responseStream = _model.generateContentStream(contenido);

        await for (final chunk in responseStream) {
          final text = chunk.text;

          if (text != null && text.isNotEmpty) {
            seEmitioAlgo = true;
            yield text;
          }
        }

        return;
      } catch (e) {
        final transitorio = _esErrorTransitorio(e);

        if (!transitorio || seEmitioAlgo || intento >= maxIntentos) {
          throw _mensajeAmigable(e, transitorio: transitorio);
        }

        await Future.delayed(Duration(seconds: intento * 2));
      }
    }
  }

  bool _esErrorTransitorio(Object error) {
    final texto = error.toString().toLowerCase();

    return texto.contains('overloaded') ||
        texto.contains('unavailable') ||
        texto.contains('503') ||
        texto.contains('429') ||
        texto.contains('resource_exhausted') ||
        texto.contains('quota');
  }

  Exception _mensajeAmigable(Object error, {required bool transitorio}) {
    if (transitorio) {
      return Exception(
        'El servicio de IA (Gemini) está con mucha demanda en este '
        'momento. Espera unos segundos y vuelve a intentarlo.',
      );
    }

    return Exception('No se pudo analizar la imagen: $error');
  }
}
