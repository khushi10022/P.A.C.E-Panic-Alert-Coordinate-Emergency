import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/helpers.dart';
import '../../../../config/router/app_router.dart';
import '../../../../shared/providers/firebase_providers.dart';
import '../../../../shared/providers/live_tracking_provider.dart';
import '../../../../widgets/gradient_button.dart';

/// P.A.C.E. – Live Interactive GPS Tracking & Map Page 💅
class TrackingPage extends ConsumerStatefulWidget {
  const TrackingPage({super.key});

  @override
  ConsumerState<TrackingPage> createState() => _TrackingPageState();
}

class _TrackingPageState extends ConsumerState<TrackingPage> {
  GoogleMapController? _mapController;
  bool _isMapExpanded = false;

  // Custom luxury dark map style matching P.A.C.E. palette
  static const String _luxuryDarkMapStyle = '''[
    {"elementType": "geometry", "stylers": [{"color": "#171421"}]},
    {"elementType": "labels.text.fill", "stylers": [{"color": "#f8c8dc"}]},
    {"elementType": "labels.text.stroke", "stylers": [{"color": "#171421"}]},
    {"featureType": "administrative.locality", "elementType": "labels.text.fill", "stylers": [{"color": "#f0a6ca"}]},
    {"featureType": "poi", "elementType": "labels.text.fill", "stylers": [{"color": "#e8def8"}]},
    {"featureType": "poi.park", "elementType": "geometry", "stylers": [{"color": "#201a2d"}]},
    {"featureType": "road", "elementType": "geometry", "stylers": [{"color": "#282136"}]},
    {"featureType": "road", "elementType": "geometry.stroke", "stylers": [{"color": "#1d1728"}]},
    {"featureType": "road", "elementType": "labels.text.fill", "stylers": [{"color": "#cac4d0"}]},
    {"featureType": "road.highway", "elementType": "geometry", "stylers": [{"color": "#7b1e3a"}]},
    {"featureType": "road.highway", "elementType": "geometry.stroke", "stylers": [{"color": "#4a0e20"}]},
    {"featureType": "road.highway", "elementType": "labels.text.fill", "stylers": [{"color": "#ffb2dd"}]},
    {"featureType": "water", "elementType": "geometry", "stylers": [{"color": "#0d0b12"}]},
    {"featureType": "water", "elementType": "labels.text.fill", "stylers": [{"color": "#5e5873"}]}
  ]''';

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
  }

  Future<void> _recenterCamera(LatLng target) async {
    Helpers.lightHaptic();
    await _mapController?.animateCamera(
      CameraUpdate.newCameraPosition(
        CameraPosition(target: target, zoom: 16.5, tilt: 25.0),
      ),
    );
  }

  Future<void> _zoomIn() async {
    Helpers.lightHaptic();
    await _mapController?.animateCamera(CameraUpdate.zoomIn());
  }

  Future<void> _zoomOut() async {
    Helpers.lightHaptic();
    await _mapController?.animateCamera(CameraUpdate.zoomOut());
  }

  void _showStopConfirmation(BuildContext context, LiveTrackingNotifier notifier, LiveTrackingState state) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            const Icon(Icons.stop_circle_rounded, color: AppColors.emergency, size: 24),
            const SizedBox(width: 10),
            Text('Stop Live Tracking?', style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Your journey will be saved to your device session. Contacts will see your final location pin.',
              style: GoogleFonts.outfit(color: AppColors.textSecondary, height: 1.4),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surfaceVariant,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: [
                  _miniSummary('Distance', state.formattedDistance),
                  _miniSummary('Duration', state.formattedDuration),
                  _miniSummary('Speed', state.formattedSpeed),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Keep Tracking', style: GoogleFonts.poppins(color: AppColors.textTertiary)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.emergency,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: () {
              Navigator.pop(ctx);
              notifier.stopTracking();
              Helpers.mediumHaptic();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('🛑 Live tracking session completed.')),
              );
            },
            child: Text('Stop & Save', style: GoogleFonts.poppins(fontWeight: FontWeight.w600, color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _miniSummary(String title, String value) {
    return Column(
      children: [
        Text(value, style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.primaryLight)),
        Text(title, style: GoogleFonts.outfit(fontSize: 10, color: AppColors.textTertiary)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final trackingState = ref.watch(liveTrackingProvider);
    final trackingNotifier = ref.read(liveTrackingProvider.notifier);

    // Auto-follow camera updates when enabled
    ref.listen<LiveTrackingState>(liveTrackingProvider, (previous, next) {
      if (next.autoFollow &&
          next.isTracking &&
          next.currentLatLng != null &&
          _mapController != null) {
        _mapController!.animateCamera(
          CameraUpdate.newLatLng(next.currentLatLng!),
        );
      }
    });

    final currentTarget = trackingState.currentLatLng ?? const LatLng(28.6139, 77.2090);

    // Polylines for live GPS path
    final Set<Polyline> polylines = {
      if (trackingState.routePoints.length >= 2)
        Polyline(
          polylineId: const PolylineId('live_gps_trail'),
          points: trackingState.routePoints,
          color: AppColors.primary,
          width: 5,
          jointType: JointType.round,
          startCap: Cap.roundCap,
          endCap: Cap.roundCap,
        ),
    };

    // Markers for Start Point and Live Coordinates
    final Set<Marker> markers = {
      if (trackingState.routePoints.isNotEmpty)
        Marker(
          markerId: const MarkerId('start_location_pin'),
          position: trackingState.routePoints.first,
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
          infoWindow: const InfoWindow(title: 'Journey Start', snippet: 'Tracking initiated here'),
        ),
      if (trackingState.currentLatLng != null)
        Marker(
          markerId: const MarkerId('current_location_pin'),
          position: trackingState.currentLatLng!,
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRose),
          infoWindow: InfoWindow(
            title: trackingState.isTracking ? 'Active Safety Position' : 'Current Location',
            snippet: trackingState.currentAddress,
          ),
        ),
    };

    // Accuracy Circle radar
    final Set<Circle> circles = {
      if (trackingState.currentLatLng != null)
        Circle(
          circleId: const CircleId('accuracy_radar'),
          center: trackingState.currentLatLng!,
          radius: (trackingState.currentPosition?.accuracy ?? 20.0).clamp(10.0, 50.0),
          fillColor: AppColors.primary.withValues(alpha: 0.15),
          strokeColor: AppColors.primary.withValues(alpha: 0.4),
          strokeWidth: 2,
        ),
    };

    final mapHeight = _isMapExpanded ? MediaQuery.of(context).size.height * 0.65 : 340.0;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // ── App Header ──
          SliverToBoxAdapter(
            child: Container(
              padding: EdgeInsets.fromLTRB(
                20,
                MediaQuery.of(context).padding.top + 16,
                20,
                16,
              ),
              child: Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.trackingTitle,
                        style: GoogleFonts.poppins(
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      Text(
                        'Continuous Real-Time GPS Protection',
                        style: GoogleFonts.outfit(
                          fontSize: 12,
                          color: AppColors.textTertiary,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),

                  // Live Status Pill
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: trackingState.isTracking
                          ? AppColors.success.withValues(alpha: 0.15)
                          : AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: trackingState.isTracking
                            ? AppColors.success.withValues(alpha: 0.4)
                            : AppColors.borderLight,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: trackingState.isTracking ? AppColors.success : AppColors.textTertiary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Text(
                          trackingState.isTracking ? 'LIVE' : 'STANDBY',
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                            color: trackingState.isTracking ? AppColors.success : AppColors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ── Permission Notice Banner (if GPS or permission disabled) ──
          if (!trackingState.hasPermission || !trackingState.isGpsEnabled)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.emergency.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.emergency.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.location_off_rounded, color: AppColors.emergency, size: 24),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              !trackingState.isGpsEnabled ? 'Device GPS Disabled' : 'Location Permission Required',
                              style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              'Enable GPS permissions for real-time safety telemetry and guardian alerts.',
                              style: GoogleFonts.outfit(fontSize: 11, color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                      TextButton(
                        onPressed: () => trackingNotifier.initLocation(),
                        child: Text('Enable', style: GoogleFonts.poppins(fontWeight: FontWeight.w700, color: AppColors.emergency)),
                      ),
                    ],
                  ),
                ),
              ),
            ),

          // ── Interactive Google Map Container ──
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeInOut,
                height: mapHeight,
                decoration: BoxDecoration(
                  color: AppColors.surfaceVariant,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: trackingState.isTracking ? AppColors.primary.withValues(alpha: 0.4) : AppColors.borderLight,
                    width: trackingState.isTracking ? 1.5 : 1.0,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: trackingState.isTracking
                          ? AppColors.primary.withValues(alpha: 0.12)
                          : Colors.black.withValues(alpha: 0.15),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: Stack(
                    children: [
                      // Google Map Component
                      GoogleMap(
                        initialCameraPosition: CameraPosition(
                          target: currentTarget,
                          zoom: 16.0,
                        ),
                        style: _luxuryDarkMapStyle,
                        mapType: trackingState.mapType,
                        myLocationEnabled: true,
                        myLocationButtonEnabled: false,
                        zoomControlsEnabled: false,
                        compassEnabled: true,
                        polylines: polylines,
                        markers: markers,
                        circles: circles,
                        onMapCreated: _onMapCreated,
                      ),

                      // Top Map Floating Status Pill
                      Positioned(
                        top: 14,
                        left: 14,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: AppColors.surface.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: AppColors.borderLight),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.2),
                                blurRadius: 8,
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                trackingState.isTracking ? Icons.sensors_rounded : Icons.location_pin,
                                color: trackingState.isTracking ? AppColors.primaryLight : AppColors.secondary,
                                size: 16,
                              ),
                              const SizedBox(width: 6),
                                Text(
                                  trackingState.currentPosition != null
                                      ? (trackingState.isPoorAccuracy
                                          ? 'Weak GPS (±${trackingState.currentPosition!.accuracy.round()}m)'
                                          : 'GPS ±${trackingState.currentPosition!.accuracy.round()}m')
                                      : 'No GPS Fix',
                                  style: GoogleFonts.outfit(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: trackingState.isPoorAccuracy
                                        ? AppColors.emergency
                                        : AppColors.textPrimary,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),

                      // Floating Interactive Map Controls (Right Side)
                      Positioned(
                        right: 14,
                        top: 14,
                        child: Column(
                          children: [
                            // Recenter to Current Location
                            _mapActionButton(
                              icon: Icons.my_location_rounded,
                              tooltip: 'Recenter on me',
                              color: AppColors.primaryLight,
                              onTap: () => _recenterCamera(currentTarget),
                            ),
                            const SizedBox(height: 8),

                            // Map Type Cycle (Normal / Satellite / Terrain)
                            _mapActionButton(
                              icon: Icons.layers_rounded,
                              tooltip: 'Change map style',
                              color: AppColors.textSecondary,
                              onTap: () => trackingNotifier.cycleMapType(),
                            ),
                            const SizedBox(height: 8),

                            // Toggle Auto-Follow Camera
                            _mapActionButton(
                              icon: trackingState.autoFollow ? Icons.navigation_rounded : Icons.navigation_outlined,
                              tooltip: 'Auto-follow camera',
                              color: trackingState.autoFollow ? AppColors.success : AppColors.textTertiary,
                              onTap: () {
                                Helpers.lightHaptic();
                                trackingNotifier.toggleAutoFollow();
                              },
                            ),
                            const SizedBox(height: 8),

                            // Zoom In
                            _mapActionButton(
                              icon: Icons.add_rounded,
                              tooltip: 'Zoom In',
                              color: AppColors.textSecondary,
                              onTap: _zoomIn,
                            ),
                            const SizedBox(height: 8),

                            // Zoom Out
                            _mapActionButton(
                              icon: Icons.remove_rounded,
                              tooltip: 'Zoom Out',
                              color: AppColors.textSecondary,
                              onTap: _zoomOut,
                            ),
                            const SizedBox(height: 8),

                            // Toggle Fullscreen / Expand Map
                            _mapActionButton(
                              icon: _isMapExpanded ? Icons.fullscreen_exit_rounded : Icons.fullscreen_rounded,
                              tooltip: _isMapExpanded ? 'Collapse Map' : 'Expand Map',
                              color: AppColors.textPrimary,
                              onTap: () {
                                Helpers.lightHaptic();
                                setState(() => _isMapExpanded = !_isMapExpanded);
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ).animate().fadeIn(duration: 400.ms).slideY(begin: 0.05, end: 0),
            ),
          ),

          // ── Real-Time Telemetry Stats Row ──
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
              child: Row(
                children: [
                  _telemetryCard(
                    icon: Icons.route_rounded,
                    label: AppStrings.distance,
                    value: trackingState.formattedDistance,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 12),
                  _telemetryCard(
                    icon: Icons.timer_rounded,
                    label: AppStrings.duration,
                    value: trackingState.formattedDuration,
                    color: AppColors.roseGold,
                  ),
                  const SizedBox(width: 12),
                  _telemetryCard(
                    icon: Icons.speed_rounded,
                    label: 'Pace',
                    value: trackingState.formattedSpeed,
                    color: AppColors.success,
                  ),
                ],
              ).animate().fadeIn(delay: 200.ms),
            ),
          ),

          // ── Current Address Card ──
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: AppColors.primarySurface,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.pin_drop_rounded,
                        color: AppColors.primary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Current Safety Coordinates',
                            style: GoogleFonts.outfit(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textTertiary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            trackingState.currentAddress,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          if (trackingState.currentPosition != null) ...[
                            const SizedBox(height: 2),
                            Text(
                              '${trackingState.currentPosition!.latitude.toStringAsFixed(5)}° N, ${trackingState.currentPosition!.longitude.toStringAsFixed(5)}° E'
                              '${trackingState.lastUpdatedAt != null ? ' • Updated ${TimeOfDay.fromDateTime(trackingState.lastUpdatedAt!).format(context)}' : ''}',
                              style: GoogleFonts.outfit(fontSize: 10, color: AppColors.textSecondary),
                            ),
                          ],
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.copy_rounded, size: 18, color: AppColors.textTertiary),
                      tooltip: 'Copy Coordinates',
                      onPressed: () {
                        if (trackingState.currentPosition != null) {
                          final coords =
                              '${trackingState.currentPosition!.latitude}, ${trackingState.currentPosition!.longitude}';
                          Clipboard.setData(ClipboardData(text: coords));
                          Helpers.lightHaptic();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('📍 Coordinates copied to clipboard!')),
                          );
                        }
                      },
                    ),
                  ],
                ),
              ).animate().fadeIn(delay: 350.ms),
            ),
          ),

          // ── Emergency Share Live Location ──
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: GestureDetector(
                onTap: () {
                  Helpers.lightHaptic();
                  _showLiveShareSheet(context);
                },
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: trackingState.isSharing
                        ? AppColors.success.withValues(alpha: 0.1)
                        : AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: trackingState.isSharing
                          ? AppColors.success.withValues(alpha: 0.4)
                          : AppColors.borderLight,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: (trackingState.isSharing
                                  ? AppColors.success
                                  : AppColors.secondary)
                              .withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          Icons.share_location_rounded,
                          color: trackingState.isSharing
                              ? AppColors.success
                              : AppColors.secondary,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              trackingState.isSharing
                                  ? 'Live Location Sharing Active'
                                  : AppStrings.shareLocation,
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            Text(
                              trackingState.isSharing
                                  ? 'Shared with: ${trackingState.sharedWithNames.join(', ')}'
                                  : 'Select contacts, duration, or send live map link',
                              style: GoogleFonts.outfit(
                                fontSize: 11,
                                color: AppColors.textTertiary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.arrow_forward_ios_rounded,
                        size: 16,
                        color: AppColors.textTertiary,
                      ),
                    ],
                  ),
                ),
              ).animate().fadeIn(delay: 450.ms),
            ),
          ),

          // ── Emergency SOS Shortcut Card ──
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: GestureDetector(
                onTap: () => context.go(AppRouter.sos),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppColors.emergencyLight,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.emergency.withValues(alpha: 0.2)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.warning_amber_rounded, color: AppColors.emergency, size: 22),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'In Danger? Hold SOS button for instant alert dispatch',
                          style: GoogleFonts.outfit(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.emergency,
                          ),
                        ),
                      ),
                      Text(
                        'OPEN SOS',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppColors.emergency,
                        ),
                      ),
                    ],
                  ),
                ),
              ).animate().fadeIn(delay: 500.ms),
            ),
          ),

          // ── Start / Stop Live Tracking Button ──
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 110),
              child: GradientButton(
                text: trackingState.isTracking
                    ? AppStrings.stopTracking
                    : 'Start Live GPS Journey',
                icon: trackingState.isTracking
                    ? Icons.stop_rounded
                    : Icons.play_arrow_rounded,
                gradient: trackingState.isTracking
                    ? AppColors.emergencyGradient
                    : AppColors.primaryGradient,
                onPressed: () {
                  Helpers.mediumHaptic();
                  if (trackingState.isTracking) {
                    _showStopConfirmation(context, trackingNotifier, trackingState);
                  } else {
                    trackingNotifier.startTracking();
                  }
                },
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _mapActionButton({
    required IconData icon,
    required String tooltip,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.surface.withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.borderLight),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.25),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(icon, size: 18, color: color),
          ),
        ),
      ),
    );
  }

  Widget _telemetryCard({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 10),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.borderLight),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 8),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: GoogleFonts.outfit(
                fontSize: 11,
                color: AppColors.textTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showLiveShareSheet(BuildContext context) {
    final selectedPhones = <String>{};
    final selectedNames = <String>[];
    int? selectedDuration = 30;

    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => StatefulBuilder(
        builder: (sheetCtx, setSheetState) {
          return Consumer(
            builder: (ctx, ref, _) {
              final trackingState = ref.watch(liveTrackingProvider);
              final notifier = ref.read(liveTrackingProvider.notifier);
              final contactsAsync = ref.watch(emergencyContactsStreamProvider);

              return SafeArea(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        trackingState.isSharing
                            ? 'Live Location Sharing Active'
                            : 'Share Live Location',
                        style: GoogleFonts.poppins(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (trackingState.isSharing) ...[
                        Text(
                          'Currently shared with: ${trackingState.sharedWithNames.isEmpty ? 'Selected guardians' : trackingState.sharedWithNames.join(', ')}',
                          style: GoogleFonts.outfit(color: AppColors.textSecondary),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          trackingState.shareExpiresAt != null
                              ? 'Expires at ${TimeOfDay.fromDateTime(trackingState.shareExpiresAt!).format(sheetCtx)}'
                              : 'Active until manually stopped',
                          style: GoogleFonts.outfit(
                            fontSize: 13,
                            color: AppColors.success,
                          ),
                        ),
                        const SizedBox(height: 20),
                        GradientButton(
                          text: 'Stop Sharing Now',
                          icon: Icons.stop_circle_rounded,
                          onPressed: () async {
                            await notifier.stopLiveShare();
                            if (sheetCtx.mounted) Navigator.pop(sheetCtx);
                          },
                        ),
                      ] else ...[
                        Text(
                          'Select Emergency Contacts',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        contactsAsync.when(
                          data: (snap) {
                            if (snap.docs.isEmpty) {
                              return Padding(
                                padding: const EdgeInsets.symmetric(vertical: 8),
                                child: Text(
                                  'No emergency contacts found. Add contacts first to share securely.',
                                  style: GoogleFonts.outfit(
                                    fontSize: 13,
                                    color: AppColors.textTertiary,
                                  ),
                                ),
                              );
                            }
                            return ConstrainedBox(
                              constraints: const BoxConstraints(maxHeight: 160),
                              child: ListView(
                                shrinkWrap: true,
                                children: snap.docs.map((doc) {
                                  final data = doc.data();
                                  final name = (data['name'] ?? 'Contact').toString();
                                  final phone = (data['phone'] ?? '').toString();
                                  final checked = selectedPhones.contains(phone);
                                  return CheckboxListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(name, style: GoogleFonts.outfit(color: AppColors.textPrimary)),
                                    subtitle: Text(phone, style: GoogleFonts.outfit(fontSize: 12, color: AppColors.textTertiary)),
                                    value: checked,
                                    onChanged: (v) {
                                      setSheetState(() {
                                        if (v == true) {
                                          selectedPhones.add(phone);
                                          if (!selectedNames.contains(name)) selectedNames.add(name);
                                        } else {
                                          selectedPhones.remove(phone);
                                          selectedNames.remove(name);
                                        }
                                      });
                                    },
                                  );
                                }).toList(),
                              ),
                            );
                          },
                          loading: () => const Padding(
                            padding: EdgeInsets.all(12),
                            child: Center(child: CircularProgressIndicator(color: AppColors.primary)),
                          ),
                          error: (_, _) => Text(
                            'Unable to load contacts.',
                            style: GoogleFonts.outfit(color: AppColors.emergency),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Sharing Duration',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          children: <int?, String>{
                            15: '15 min',
                            30: '30 min',
                            60: '1 hour',
                            null: 'Until stopped',
                          }.entries.map((entry) {
                            final isSelected = selectedDuration == entry.key;
                            return ChoiceChip(
                              label: Text(entry.value),
                              selected: isSelected,
                              onSelected: (_) => setSheetState(() => selectedDuration = entry.key),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 20),
                        GradientButton(
                          text: 'Start Secure Live Share',
                          icon: Icons.share_location_rounded,
                          onPressed: selectedPhones.isEmpty
                              ? null
                              : () async {
                                  final ok = await notifier.startLiveShare(
                                    contactPhones: selectedPhones.toList(),
                                    contactNames: List<String>.from(selectedNames),
                                    durationMinutes: selectedDuration,
                                  );
                                  if (sheetCtx.mounted) {
                                    Navigator.pop(sheetCtx);
                                    if (!ok && context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            ref.read(liveTrackingProvider).errorMessage ??
                                                'Unable to start live sharing.',
                                          ),
                                        ),
                                      );
                                    }
                                  }
                                },
                        ),
                        const SizedBox(height: 8),
                        Center(
                          child: TextButton.icon(
                            onPressed: () async {
                              Navigator.pop(sheetCtx);
                              final shared = await notifier.shareLiveLocation();
                              if (!shared && context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('Waiting for GPS fix before sharing.'),
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.send_rounded, size: 16),
                            label: const Text('Send One-Time Map Snapshot'),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
