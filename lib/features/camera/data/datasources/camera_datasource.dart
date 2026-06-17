import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:uuid/uuid.dart';

import '../../domain/entities/captured_photo_entity.dart';
import '../models/captured_photo_model.dart';

abstract class CameraDataSource {
  Future<CapturedPhotoModel> takePhoto();

  Future<CapturedPhotoModel> pickFromGallery();

  Future<bool> checkPermission();

  Future<bool> requestPermission();
}

class CameraDataSourceImpl implements CameraDataSource {
  final ImagePicker _picker;

  CameraDataSourceImpl({ImagePicker? picker}) : _picker = picker ?? ImagePicker();

  static const double _maxWidth = 1080;
  static const double _maxHeight = 1080;
  static const int _quality = 85;

  @override
  Future<bool> checkPermission() async {
    final status = await Permission.camera.status;
    return status.isGranted;
  }

  @override
  Future<bool> requestPermission() async {
    final current = await Permission.camera.status;

    if (current.isGranted) return true;

    if (current.isPermanentlyDenied) {
      await openAppSettings();
      return false;
    }

    final result = await Permission.camera.request();
    return result.isGranted;
  }

  @override
  Future<CapturedPhotoModel> takePhoto() async {
    final hasPermission = await requestPermission();

    if (!hasPermission) {
      throw Exception('Permiso de cámara denegado');
    }

    final XFile? file = await _picker.pickImage(
      source: ImageSource.camera,
      maxWidth: _maxWidth,
      maxHeight: _maxHeight,
      imageQuality: _quality,
      preferredCameraDevice: CameraDevice.rear,
    );

    if (file == null) {
      throw Exception('cancelled');
    }

    final rutaPermanente = await _guardarDeFormaPermanente(file);

    return CapturedPhotoModel.fromPersistentPath(
      rutaPermanente,
      source: PhotoSource.camera,
    );
  }

  @override
  Future<CapturedPhotoModel> pickFromGallery() async {
    final XFile? file = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: _maxWidth,
      maxHeight: _maxHeight,
      imageQuality: _quality,
    );

    if (file == null) {
      throw Exception('cancelled');
    }

    final rutaPermanente = await _guardarDeFormaPermanente(file);

    return CapturedPhotoModel.fromPersistentPath(
      rutaPermanente,
      source: PhotoSource.gallery,
    );
  }

  /// image_picker entrega archivos en un directorio CACHÉ temporal que
  /// Android puede limpiar al cerrar la app (o por bajo almacenamiento).
  /// Por eso copiamos el archivo al directorio de documentos de la app
  /// (persistente entre sesiones) antes de devolver la ruta.
  Future<String> _guardarDeFormaPermanente(XFile file) async {
    final directorioDocs = await getApplicationDocumentsDirectory();
    final carpetaFotos = Directory(
      '${directorioDocs.path}${Platform.pathSeparator}fotos_artesanias',
    );

    if (!await carpetaFotos.exists()) {
      await carpetaFotos.create(recursive: true);
    }

    final extension = file.path.contains('.')
        ? file.path.split('.').last
        : 'jpg';
    final nombreArchivo = '${const Uuid().v4()}.$extension';
    final rutaDestino =
        '${carpetaFotos.path}${Platform.pathSeparator}$nombreArchivo';

    await File(file.path).copy(rutaDestino);

    return rutaDestino;
  }
}