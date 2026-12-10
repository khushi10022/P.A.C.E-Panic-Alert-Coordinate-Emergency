import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../config/di/injection.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../services/firestore_service.dart';

/// P.A.C.E. – Guardian Live Tracking View
///
/// Subscribes to an active SOS incident and its real-time location
/// breadcrumbs in Firestore so guardians can track the user's route.
class GuardianTrackingPage extends StatefulWidget {
  final String incidentId;

  const GuardianTrackingPage({super.key, required this.incidentId});

  @override
  State<GuardianTrackingPage> createState() => _GuardianTrackingPageState();
}

class _GuardianTrackingPageState extends State<GuardianTrackingPage> {
  GoogleMapController? _mapController;

  @override
  void dispose() {
    _mapController?.dispose();
    super.dispose();
  }

  Future<void> _openInMaps(double lat, double lng) async {
    final uri = Uri.parse('https://maps.google.com/?q=$lat,$lng');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final firestore = getIt<FirestoreService>();

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: Text(
          'Live Guardian Tracking',
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        centerTitle: true,
      ),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: firestore.streamIncident(widget.incidentId),
        builder: (context, incidentSnap) {
          if (incidentSnap.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: AppColors.primary),
            );
          }

          final incidentData = incidentSnap.data?.data();
          if (incidentData == null) {
            return Center(
              child: Text(
                'Incident not found or access denied.',
                style: GoogleFonts.outfit(color: AppColors.textSecondary),
              ),
            );
          }

          final userName = incidentData['userName'] ?? 'User';
          final status = (incidentData['status'] ?? 'ACTIVE').toString();
          final address = incidentData['address'] ?? 'Acquiring address...';
          final initialGeo = incidentData['initialLocation'] as GeoPoint?;

          return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
            stream: firestore.streamIncidentLocations(widget.incidentId),
            builder: (context, locSnap) {
              final points = <LatLng>[];
              for (final doc in (locSnap.data?.docs ?? []).reversed) {
                final geo = doc.data()['location'] as GeoPoint?;
                if (geo != null) {
                  points.add(LatLng(geo.latitude, geo.longitude));
                }
              }

              final LatLng? latestPoint = points.isNotEmpty
                  ? points.last
                  : (initialGeo != null
                      ? LatLng(initialGeo.latitude, initialGeo.longitude)
                      : null);

              return Column(
                children: [
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: status == 'ACTIVE'
                          ? AppColors.emergencyLight
                          : AppColors.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: status == 'ACTIVE'
                            ? AppColors.emergency.withValues(alpha: 0.3)
                            : AppColors.borderLight,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          status == 'ACTIVE'
                              ? Icons.warning_rounded
                              : Icons.verified_user_rounded,
                          color: status == 'ACTIVE'
                              ? AppColors.emergency
                              : AppColors.success,
                          size: 28,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '$userName • $status',
                                style: GoogleFonts.poppins(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 15,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                address,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (latestPoint != null)
                          IconButton(
                            icon: const Icon(Icons.open_in_new_rounded,
                                color: AppColors.primary),
                            onPressed: () => _openInMaps(
                              latestPoint.latitude,
                              latestPoint.longitude,
                            ),
                          ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: latestPoint == null
                        ? Center(
                            child: Text(
                              'Waiting for live GPS coordinates...',
                              style: GoogleFonts.outfit(color: AppColors.textSecondary),
                            ),
                          )
                        : ClipRRect(
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(24),
                            ),
                            child: GoogleMap(
                              initialCameraPosition: CameraPosition(
                                target: latestPoint,
                                zoom: 16,
                              ),
                              onMapCreated: (c) => _mapController = c,
                              markers: {
                                Marker(
                                  markerId: const MarkerId('sos_latest'),
                                  position: latestPoint,
                                  infoWindow: InfoWindow(
                                    title: userName,
                                    snippet: status,
                                  ),
                                ),
                              },
                              polylines: points.length > 1
                                  ? {
                                      Polyline(
                                        polylineId: const PolylineId('sos_route'),
                                        points: points,
                                        color: AppColors.emergency,
                                        width: 4,
                                      ),
                                    }
                                  : {},
                            ),
                          ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
