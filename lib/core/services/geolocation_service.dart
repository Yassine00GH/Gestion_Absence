import 'package:geolocator/geolocator.dart';

/// Value object representing geographical latitude and longitude.
class GeoLocation {
  final double lat;
  final double lng;

  const GeoLocation({required this.lat, required this.lng});

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is GeoLocation && other.lat == lat && other.lng == lng;
  }

  @override
  int get hashCode => Object.hash(lat, lng);

  @override
  String toString() => '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}';
}

/// Abstract contract for geolocation retrieval to allow dependency injection and mocking.
abstract class GeolocationService {
  Future<GeoLocation?> getCurrentLocation();
}

/// Production implementation using the `geolocator` plugin.
class GeolocatorServiceImpl implements GeolocationService {
  const GeolocatorServiceImpl();

  @override
  Future<GeoLocation?> getCurrentLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return null;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return null;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return null;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 5),
        ),
      );

      // Never record dummy coordinates 0,0
      if (position.latitude == 0.0 && position.longitude == 0.0) {
        return null;
      }

      return GeoLocation(
        lat: position.latitude,
        lng: position.longitude,
      );
    } catch (_) {
      // Fail safely without blocking roll call
      return null;
    }
  }
}

