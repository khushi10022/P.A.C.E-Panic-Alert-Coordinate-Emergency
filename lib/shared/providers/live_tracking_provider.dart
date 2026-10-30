import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../config/di/injection.dart';
import '../../services/location_service.dart';

/// P.A.C.E. – Live Tracking State
class LiveTrackingState {
  final bool isTracking;
  final Position? currentPosition;
  final String currentAddress;
  final List<LatLng> routePoints;
  final double totalDistanceMeters;
  final Duration elapsedDuration;
  final double currentSpeedKmh;
  final DateTime? startTime;
  final bool hasPermission;
  final bool isGpsEnabled;
  final bool autoFollow;
  final MapType mapType;
  final String? errorMessage;

  const LiveTrackingState({
    this.isTracking = false,
    this.currentPosition,
    this.currentAddress = 'Acquiring GPS location...',
    this.routePoints = const [],
    this.totalDistanceMeters = 0.0,
    this.elapsedDuration = Duration.zero,
    this.currentSpeedKmh = 0.0,
    this.startTime,
    this.hasPermission = true,
    this.isGpsEnabled = true,
    this.autoFollow = true,
    this.mapType = MapType.normal,
    this.errorMessage,
  });

  String get formattedDistance {
    if (totalDistanceMeters < 1000) {
      return '${totalDistanceMeters.toStringAsFixed(0)} m';
    } else {
      return '${(totalDistanceMeters / 1000).toStringAsFixed(2)} km';
    }
  }

  String get formattedDuration {
    final hours = elapsedDuration.inHours;
    final minutes = elapsedDuration.inMinutes % 60;
    final seconds = elapsedDuration.inSeconds % 60;
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    }
    return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }

  String get formattedSpeed {
    return '${currentSpeedKmh.toStringAsFixed(1)} km/h';
  }

  LatLng? get currentLatLng {
    if (currentPosition == null) return null;
    return LatLng(currentPosition!.latitude, currentPosition!.longitude);
  }

  LiveTrackingState copyWith({
    bool? isTracking,
    Position? currentPosition,
    String? currentAddress,
    List<LatLng>? routePoints,
    double? totalDistanceMeters,
    Duration? elapsedDuration,
    double? currentSpeedKmh,
    DateTime? startTime,
    bool? hasPermission,
    bool? isGpsEnabled,
    bool? autoFollow,
    MapType? mapType,
    String? errorMessage,
  }) {
    return LiveTrackingState(
      isTracking: isTracking ?? this.isTracking,
      currentPosition: currentPosition ?? this.currentPosition,
      currentAddress: currentAddress ?? this.currentAddress,
      routePoints: routePoints ?? this.routePoints,
      totalDistanceMeters: totalDistanceMeters ?? this.totalDistanceMeters,
      elapsedDuration: elapsedDuration ?? this.elapsedDuration,
      currentSpeedKmh: currentSpeedKmh ?? this.currentSpeedKmh,
      startTime: startTime ?? this.startTime,
      hasPermission: hasPermission ?? this.hasPermission,
      isGpsEnabled: isGpsEnabled ?? this.isGpsEnabled,
      autoFollow: autoFollow ?? this.autoFollow,
      mapType: mapType ?? this.mapType,
      errorMessage: errorMessage,
    );
  }
}

/// Provider for Live Journey & GPS Tracking
final liveTrackingProvider =
    StateNotifierProvider<LiveTrackingNotifier, LiveTrackingState>((ref) {
  return LiveTrackingNotifier();
});

class LiveTrackingNotifier extends StateNotifier<LiveTrackingState> {
  final LocationService _locationService = getIt<LocationService>();

  StreamSubscription<Position>? _positionSubscription;
  Timer? _durationTimer;
  DateTime? _lastGeocodeTime;

  LiveTrackingNotifier() : super(const LiveTrackingState()) {
    initLocation();
  }

  /// Initial position probe on startup
  Future<void> initLocation() async {
    try {
      final isServiceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!isServiceEnabled) {
        state = state.copyWith(isGpsEnabled: false, currentAddress: 'GPS is disabled on device');
        return;
      }

      final permission = await _locationService.checkPermissions();
      if (!permission) {
        state = state.copyWith(hasPermission: false, currentAddress: 'Location permission needed');
        return;
      }

      state = state.copyWith(hasPermission: true, isGpsEnabled: true);

      final position = await _locationService.getCurrentPosition();
      if (position != null) {
        final address = await _locationService.getAddressFromCoordinates(
          position.latitude,
          position.longitude,
        );
        state = state.copyWith(
          currentPosition: position,
          currentAddress: address,
          routePoints: [LatLng(position.latitude, position.longitude)],
        );
      }
    } catch (e) {
      debugPrint('📍 Error initializing live tracking: $e');
    }
  }

  /// Start real-time live GPS tracking
  Future<bool> startTracking() async {
    final hasPerm = await _locationService.checkPermissions();
    if (!hasPerm) {
      state = state.copyWith(hasPermission: false);
      return false;
    }

    final initialPos = await _locationService.getCurrentPosition();
    final initialList = <LatLng>[];
    if (initialPos != null) {
      initialList.add(LatLng(initialPos.latitude, initialPos.longitude));
    }

    state = state.copyWith(
      isTracking: true,
      startTime: DateTime.now(),
      elapsedDuration: Duration.zero,
      totalDistanceMeters: 0.0,
      currentSpeedKmh: 0.0,
      routePoints: initialList,
      currentPosition: initialPos,
      errorMessage: null,
    );

    // 1. Start duration ticker
    _durationTimer?.cancel();
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (state.isTracking && state.startTime != null) {
        final diff = DateTime.now().difference(state.startTime!);
        state = state.copyWith(elapsedDuration: diff);
      }
    });

    // 2. Start high-frequency position stream
    await _positionSubscription?.cancel();
    _positionSubscription = _locationService.getPositionStream().listen(
      (newPosition) {
        _onNewPosition(newPosition);
      },
      onError: (err) {
        debugPrint('📍 Position stream error: $err');
        state = state.copyWith(errorMessage: err.toString());
      },
    );

    debugPrint('🚀 [LiveTracking] Real-time tracking session started');
    return true;
  }

  /// Process new incoming GPS coordinate
  void _onNewPosition(Position newPosition) {
    if (!state.isTracking) return;

    final newLatLng = LatLng(newPosition.latitude, newPosition.longitude);
    double addedDistance = 0.0;

    if (state.currentPosition != null) {
      addedDistance = Geolocator.distanceBetween(
        state.currentPosition!.latitude,
        state.currentPosition!.longitude,
        newPosition.latitude,
        newPosition.longitude,
      );
    }

    // Filter out GPS drift/noise under 1.5 meters
    final shouldAddPoint = state.routePoints.isEmpty || addedDistance >= 1.5;
    final updatedPoints = List<LatLng>.from(state.routePoints);
    if (shouldAddPoint) {
      updatedPoints.add(newLatLng);
    }

    final speedKmh = newPosition.speed >= 0 ? newPosition.speed * 3.6 : 0.0;
    final newTotalDist = state.totalDistanceMeters + (shouldAddPoint ? addedDistance : 0.0);

    state = state.copyWith(
      currentPosition: newPosition,
      routePoints: updatedPoints,
      totalDistanceMeters: newTotalDist,
      currentSpeedKmh: speedKmh,
    );

    // Throttle reverse geocoding to once every 20 seconds
    final now = DateTime.now();
    if (_lastGeocodeTime == null || now.difference(_lastGeocodeTime!).inSeconds >= 20) {
      _lastGeocodeTime = now;
      _updateAddress(newPosition.latitude, newPosition.longitude);
    }
  }

  Future<void> _updateAddress(double lat, double lng) async {
    final addr = await _locationService.getAddressFromCoordinates(lat, lng);
    if (mounted && addr.isNotEmpty && addr != 'Location Unavailable') {
      state = state.copyWith(currentAddress: addr);
    }
  }

  /// Stop active live tracking session
  void stopTracking() {
    _durationTimer?.cancel();
    _positionSubscription?.cancel();
    _durationTimer = null;
    _positionSubscription = null;

    state = state.copyWith(
      isTracking: false,
      currentSpeedKmh: 0.0,
    );
    debugPrint('🛑 [LiveTracking] Real-time tracking stopped');
  }

  /// Toggle Auto-Follow Camera
  void toggleAutoFollow() {
    state = state.copyWith(autoFollow: !state.autoFollow);
  }

  /// Toggle Map Style Type (Normal -> Satellite -> Terrain)
  void cycleMapType() {
    MapType nextType;
    switch (state.mapType) {
      case MapType.normal:
        nextType = MapType.satellite;
        break;
      case MapType.satellite:
        nextType = MapType.terrain;
        break;
      default:
        nextType = MapType.normal;
    }
    state = state.copyWith(mapType: nextType);
  }

  /// Share live location link with emergency contacts
  Future<void> shareLiveLocation() async {
    final pos = state.currentPosition;
    final lat = pos?.latitude ?? 28.6139;
    final lng = pos?.longitude ?? 77.2090;
    final mapsUrl = 'https://maps.google.com/?q=$lat,$lng';

    final text = '🚨 P.A.C.E. Live Safety Tracking\n'
        'I am sharing my real-time location with you for emergency safety:\n\n'
        '📍 Address: ${state.currentAddress}\n'
        '🌐 View on Google Maps: $mapsUrl\n'
        '🕒 Timestamp: ${DateTime.now().toLocal()}\n\n'
        'Sent via P.A.C.E. Smart Safety Wearable System';

    await Share.share(text, subject: '🚨 Emergency Live Location Alert');
  }

  @override
  void dispose() {
    _durationTimer?.cancel();
    _positionSubscription?.cancel();
    super.dispose();
  }
}

