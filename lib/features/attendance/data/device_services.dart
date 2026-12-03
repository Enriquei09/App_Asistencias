import 'package:geolocator/geolocator.dart';
import 'package:image_picker/image_picker.dart';

class LocationFix {
  const LocationFix({
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
    required this.timestamp,
    required this.isMocked,
  });

  final double latitude;
  final double longitude;
  final int accuracyMeters;
  final DateTime timestamp;

  /// El sistema reporta una ubicación simulada (app de GPS falso).
  final bool isMocked;
}

class LocationException implements Exception {
  const LocationException(this.message, {this.canOpenSettings = false});
  final String message;
  final bool canOpenSettings;

  @override
  String toString() => message;
}

abstract interface class LocationService {
  Future<LocationFix> current();
  Future<void> openSettings();
}

abstract interface class PhotoService {
  /// Toma una foto con la cámara frontal. Devuelve la ruta o `null` si se canceló.
  Future<String?> takeSelfie();
}

class GeolocatorLocationService implements LocationService {
  @override
  Future<LocationFix> current() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationException(
        'Activa la ubicación (GPS) de tu teléfono.',
        canOpenSettings: true,
      );
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied) {
      throw const LocationException('Necesitamos tu ubicación para registrar la checada.');
    }
    if (permission == LocationPermission.deniedForever) {
      throw const LocationException(
        'El permiso de ubicación está bloqueado. Actívalo en Ajustes.',
        canOpenSettings: true,
      );
    }

    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 20),
        ),
      );
      return LocationFix(
        latitude: p.latitude,
        longitude: p.longitude,
        accuracyMeters: p.accuracy.round(),
        timestamp: p.timestamp,
        isMocked: p.isMocked,
      );
    } on Exception {
      // Sin señal a tiempo: se usa la última conocida si existe.
      final last = await Geolocator.getLastKnownPosition();
      if (last == null) {
        throw const LocationException(
          'No se pudo obtener tu ubicación. Intenta en un lugar abierto.',
        );
      }
      return LocationFix(
        latitude: last.latitude,
        longitude: last.longitude,
        accuracyMeters: last.accuracy.round(),
        timestamp: last.timestamp,
        isMocked: last.isMocked,
      );
    }
  }

  @override
  Future<void> openSettings() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      await Geolocator.openLocationSettings();
    } else {
      await Geolocator.openAppSettings();
    }
  }
}

class CameraPhotoService implements PhotoService {
  final _picker = ImagePicker();

  @override
  Future<String?> takeSelfie() async {
    final file = await _picker.pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: CameraDevice.front,
      // La API acepta jpg/png de hasta 5 MB.
      maxWidth: 1280,
      maxHeight: 1280,
      imageQuality: 75,
    );
    return file?.path;
  }
}
