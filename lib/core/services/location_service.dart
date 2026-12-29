import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

enum LocationFailure { servicesDisabled, permissionDenied, permissionForever, unavailable, pluginMissing }

class LocationException implements Exception {
  final LocationFailure failure;
  const LocationException(this.failure);

  String message(bool isBn) {
    switch (failure) {
      case LocationFailure.servicesDisabled:
        return isBn ? 'ফোনের লোকেশন (GPS) চালু করুন' : 'Please turn on your phone\'s location (GPS)';
      case LocationFailure.permissionDenied:
        return isBn ? 'লোকেশন অনুমতি দেওয়া হয়নি' : 'Location permission was denied';
      case LocationFailure.permissionForever:
        return isBn
            ? 'লোকেশন অনুমতি বন্ধ আছে। অ্যাপ সেটিংস থেকে চালু করুন'
            : 'Location permission is blocked. Enable it in app settings';
      case LocationFailure.pluginMissing:
        return isBn
            ? 'অ্যাপটি সম্পূর্ণ বন্ধ করে আবার রান করুন (hot reload যথেষ্ট নয়)'
            : 'Please fully stop and re-run the app (hot reload is not enough)';
      case LocationFailure.unavailable:
        return isBn
            ? 'বর্তমান অবস্থান পাওয়া যায়নি। খোলা জায়গায় গিয়ে আবার চেষ্টা করুন'
            : 'Could not get a GPS fix. Move to an open area and try again';
    }
  }
}

class LocationService {
  LocationService._();

  /// Returns the device position, falling back to the last known one.
  /// Throws [LocationException] with a user-friendly reason on failure.
  static Future<Position> getCurrentPosition() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const LocationException(LocationFailure.servicesDisabled);
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.deniedForever) {
        throw const LocationException(LocationFailure.permissionForever);
      }
      if (permission == LocationPermission.denied) {
        throw const LocationException(LocationFailure.permissionDenied);
      }

      try {
        return await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 20),
          ),
        );
      } catch (e) {
        debugPrint('getCurrentPosition failed: $e');
        final last = await Geolocator.getLastKnownPosition();
        if (last != null) return last;
        throw const LocationException(LocationFailure.unavailable);
      }
    } on LocationException {
      rethrow;
    } catch (e) {
      debugPrint('Location error: $e');
      if (e.toString().contains('MissingPluginException')) {
        throw const LocationException(LocationFailure.pluginMissing);
      }
      throw const LocationException(LocationFailure.unavailable);
    }
  }
}
