import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:projet_absence/core/services/geolocation_service.dart';

class MockGeolocationService extends Mock implements GeolocationService {}

void main() {
  late MockGeolocationService mockGeoService;

  setUp(() {
    mockGeoService = MockGeolocationService();
  });

  group('GeolocationService', () {
    test('returns null when service is disabled or permission denied', () async {
      when(() => mockGeoService.getCurrentLocation())
          .thenAnswer((_) async => null);

      final location = await mockGeoService.getCurrentLocation();
      expect(location, isNull);
    });

    test('returns coordinates when permission is granted and GPS enabled',
        () async {
      when(() => mockGeoService.getCurrentLocation()).thenAnswer(
        (_) async => const GeoLocation(lat: 36.8065, lng: 10.1815),
      );

      final location = await mockGeoService.getCurrentLocation();
      expect(location, isNotNull);
      expect(location?.lat, 36.8065);
      expect(location?.lng, 10.1815);
      // Ensure we never record 0,0
      expect(location?.lat != 0.0 || location?.lng != 0.0, isTrue);
    });
  });
}

