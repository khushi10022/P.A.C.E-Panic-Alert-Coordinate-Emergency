import 'package:flutter_test/flutter_test.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:pace/shared/providers/live_tracking_provider.dart';

void main() {
  group('Live Tracking State Model Tests', () {
    test('Formatted distance outputs meters and kilometers appropriately', () {
      const stateMeters = LiveTrackingState(totalDistanceMeters: 450);
      expect(stateMeters.formattedDistance, equals('450 m'));

      const stateKm = LiveTrackingState(totalDistanceMeters: 2350);
      expect(stateKm.formattedDistance, equals('2.35 km'));
    });

    test('Formatted duration formats mm:ss and hh:mm:ss properly', () {
      const stateMinutes = LiveTrackingState(elapsedDuration: Duration(minutes: 4, seconds: 22));
      expect(stateMinutes.formattedDuration, equals('04:22'));

      const stateHours = LiveTrackingState(elapsedDuration: Duration(hours: 1, minutes: 15, seconds: 8));
      expect(stateHours.formattedDuration, equals('01:15:08'));
    });

    test('Formatted speed formats to 1 decimal place', () {
      const stateSpeed = LiveTrackingState(currentSpeedKmh: 4.56);
      expect(stateSpeed.formattedSpeed, equals('4.6 km/h'));
    });

    test('State copyWith updates attributes correctly', () {
      const initial = LiveTrackingState();
      final updated = initial.copyWith(
        isTracking: true,
        totalDistanceMeters: 1200,
        routePoints: const [LatLng(28.6139, 77.2090), LatLng(28.6145, 77.2100)],
      );

      expect(updated.isTracking, isTrue);
      expect(updated.totalDistanceMeters, equals(1200));
      expect(updated.routePoints.length, equals(2));
    });
  });
}

