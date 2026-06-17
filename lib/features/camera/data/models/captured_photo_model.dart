import 'dart:io';

import 'package:image_picker/image_picker.dart';

import '../../domain/entities/captured_photo_entity.dart';

class CapturedPhotoModel extends CapturedPhotoEntity {
  const CapturedPhotoModel({
    required super.localPath,
    required super.fileSizeBytes,
    required super.capturedAt,
    required super.source,
    super.productId,
    super.profileId,
  });

  factory CapturedPhotoModel.fromXFile(
    XFile file, {
    required PhotoSource source,
    String? productId,
    String? profileId,
  }) {
    final fileObj = File(file.path);

    return CapturedPhotoModel(
      localPath: file.path,
      fileSizeBytes: fileObj.existsSync() ? fileObj.lengthSync() : 0,
      capturedAt: DateTime.now(),
      source: source,
      productId: productId,
      profileId: profileId,
    );
  }

  /// Crea el modelo a partir de una ruta que YA fue copiada a un
  /// directorio permanente (documentos de la app), a diferencia de
  /// [fromXFile] que apunta directo al caché temporal de image_picker.
  ///
  /// image_picker advierte explícitamente que los archivos que entrega
  /// son temporales y pueden borrarse al cerrar la app o por limpieza
  /// del sistema; por eso CameraDataSourceImpl copia el archivo antes de
  /// construir el modelo final con este constructor.
  factory CapturedPhotoModel.fromPersistentPath(
    String persistentPath, {
    required PhotoSource source,
    String? productId,
    String? profileId,
  }) {
    final fileObj = File(persistentPath);

    return CapturedPhotoModel(
      localPath: persistentPath,
      fileSizeBytes: fileObj.existsSync() ? fileObj.lengthSync() : 0,
      capturedAt: DateTime.now(),
      source: source,
      productId: productId,
      profileId: profileId,
    );
  }
}