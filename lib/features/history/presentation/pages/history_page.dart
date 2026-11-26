import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../config/di/injection.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/extensions.dart';
import '../../../../services/auth_service.dart';
import '../../../../services/firestore_service.dart';
import '../../../../shared/models/emergency_model.dart';
import '../../../../widgets/emergency_card.dart';

/// P.A.C.E. – Emergency History Page
class HistoryPage extends StatelessWidget {
  const HistoryPage({super.key});

  @override
  Widget build(BuildContext context) {
    final authService = getIt<AuthService>();
    final firestoreService = getIt<FirestoreService>();
    final uid = authService.userId;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.borderLight),
            ),
            child: const Icon(Icons.arrow_back_ios_new_rounded,
                size: 18, color: AppColors.textPrimary),
          ),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(AppStrings.emergencyHistory,
            style: GoogleFonts.poppins(fontWeight: FontWeight.w600)),
        centerTitle: true,
      ),
      body: uid == null || uid.isEmpty
          ? _buildEmptyState()
          : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: firestoreService.streamUserIncidents(uid),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  );
                }

                if (snapshot.hasError) {
                  return _buildErrorState();
                }

                final docs = snapshot.data?.docs ?? [];
                if (docs.isEmpty) {
                  return _buildEmptyState();
                }

                final incidents = docs.map((doc) {
                  final data = doc.data();
                  final geo = data['initialLocation'] as GeoPoint?;
                  final startedAt = (data['startedAt'] as Timestamp?)?.toDate() ?? DateTime.now();
                  final resolvedAt = (data['resolvedAt'] as Timestamp?)?.toDate();
                  final duration = resolvedAt?.difference(startedAt);

                  final rawType = (data['triggerSource'] as String?)?.toLowerCase() ?? '';
                  EmergencyType type = EmergencyType.manual;
                  if (rawType.contains('wearable') || rawType.contains('band')) {
                    type = EmergencyType.wearable;
                  } else if (rawType.contains('auto') || rawType.contains('fall')) {
                    type = EmergencyType.automatic;
                  }

                  final rawStatus = (data['status'] as String?)?.toUpperCase() ?? '';
                  EmergencyStatus status = EmergencyStatus.resolved;
                  if (rawStatus == 'ACTIVE') {
                    status = EmergencyStatus.active;
                  } else if (rawStatus == 'CANCELLED') {
                    status = EmergencyStatus.cancelled;
                  }

                  return EmergencyModel(
                    id: doc.id,
                    userId: data['userId'] ?? uid,
                    timestamp: startedAt,
                    latitude: geo?.latitude ?? 0.0,
                    longitude: geo?.longitude ?? 0.0,
                    address: data['address'] ?? 'Emergency SOS Location',
                    type: type,
                    status: status,
                    duration: duration,
                    notes: data['resolutionNote'] ?? data['notes'],
                  );
                }).toList();

                return _buildHistoryList(context, incidents);
              },
            ),
    );
  }

  Widget _buildHistoryList(BuildContext context, List<EmergencyModel> history) {
    if (history.isEmpty) {
      return _buildEmptyState();
    }

    return ListView.builder(
      padding: const EdgeInsets.all(20),
      itemCount: history.length,
      itemBuilder: (context, index) {
        return EmergencyCard(
          emergency: history[index],
          index: index,
          onTap: () => _showIncidentDetails(context, history[index]),
        );
      },
    );
  }

  void _showIncidentDetails(BuildContext context, EmergencyModel emergency) {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppColors.surface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetCtx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppColors.emergencyLight,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.shield_rounded, color: AppColors.emergency, size: 24),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Incident Details',
                            style: GoogleFonts.poppins(
                              fontSize: 18,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          Text(
                            emergency.type.label,
                            style: GoogleFonts.outfit(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: AppColors.primary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: emergency.status == EmergencyStatus.active
                          ? AppColors.emergencyLight
                          : AppColors.primarySurface,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      emergency.status.label,
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: emergency.status == EmergencyStatus.active
                            ? AppColors.emergency
                            : AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Location Detail
              _detailRow(
                Icons.location_on_rounded,
                'Location',
                emergency.address,
              ),
              const SizedBox(height: 12),

              // GPS Coordinates
              _detailRow(
                Icons.my_location_rounded,
                'GPS Coordinates',
                '${emergency.latitude.toStringAsFixed(5)}, ${emergency.longitude.toStringAsFixed(5)}',
                trailing: IconButton(
                  icon: const Icon(Icons.copy_rounded, size: 18, color: AppColors.primary),
                  tooltip: 'Copy Coordinates',
                  onPressed: () {
                    Clipboard.setData(ClipboardData(
                      text: '${emergency.latitude}, ${emergency.longitude}',
                    ));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Coordinates copied to clipboard'),
                        duration: Duration(seconds: 2),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 12),

              // Timestamp & Duration
              _detailRow(
                Icons.access_time_rounded,
                'Timestamp',
                '${emergency.timestamp.formattedDateTime}${emergency.duration != null ? " • Duration: ${emergency.duration!.inMinutes} mins" : ""}',
              ),

              if (emergency.notes != null && emergency.notes!.isNotEmpty) ...[
                const SizedBox(height: 12),
                _detailRow(
                  Icons.note_alt_outlined,
                  'Resolution Notes',
                  emergency.notes!,
                ),
              ],

              const SizedBox(height: 24),

              // Action Buttons
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side: const BorderSide(color: AppColors.borderLight),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      icon: const Icon(Icons.map_rounded, color: AppColors.primary),
                      label: Text(
                        'Open in Maps',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                      onPressed: () async {
                        final uri = Uri.parse(
                          'https://www.google.com/maps/search/?api=1&query=${emergency.latitude},${emergency.longitude}',
                        );
                        if (await canLaunchUrl(uri)) {
                          await launchUrl(uri, mode: LaunchMode.externalApplication);
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () => Navigator.pop(sheetCtx),
                      child: Text(
                        'Close',
                        style: GoogleFonts.poppins(
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailRow(IconData icon, String label, String value, {Widget? trailing}) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.borderLight),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: AppColors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: GoogleFonts.outfit(
                    fontSize: 12,
                    color: AppColors.textTertiary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: GoogleFonts.outfit(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.cloud_off_rounded,
              size: 56,
              color: AppColors.emergency.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              'Unable to Load History',
              style: GoogleFonts.poppins(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Please check your connection and try again.',
              textAlign: TextAlign.center,
              style: GoogleFonts.outfit(
                fontSize: 14,
                color: AppColors.textTertiary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.verified_user_rounded,
            size: 64,
            color: AppColors.success.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 16),
          Text(
            'All Clear! ✨',
            style: GoogleFonts.poppins(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            AppStrings.noHistory,
            style: GoogleFonts.outfit(
              fontSize: 14,
              color: AppColors.textTertiary,
            ),
          ),
        ],
      ).animate().fadeIn(),
    );
  }
}
