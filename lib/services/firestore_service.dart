import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// SheShield – Firestore Database Service
///
/// Handles all cloud database operations:
/// - User profile creation & sync
/// - Emergency contacts management
/// - Real-time SOS Incident Alerts creation & resolution
/// - Live breadcrumb location tracking during active SOS
class FirestoreService {
  final FirebaseFirestore? _firestore;

  FirestoreService({FirebaseFirestore? firestore})
      : _firestore = firestore ?? (Firebase.apps.isNotEmpty ? FirebaseFirestore.instance : null);

  // Collection references
  CollectionReference<Map<String, dynamic>>? get _usersCollection =>
      _firestore?.collection('users');

  CollectionReference<Map<String, dynamic>>? get _incidentsCollection =>
      _firestore?.collection('incidents');

  // ──────────────────────────────────────────────
  // User Profile Operations
  // ──────────────────────────────────────────────

  /// Save or update user profile document
  Future<void> saveUserProfile({
    required String uid,
    required String name,
    required String email,
    String? phone,
    String? bloodGroup,
    String? medicalNotes,
    Map<String, dynamic>? extraData,
  }) async {
    final collection = _usersCollection;
    if (collection == null) {
      debugPrint('⚠️ Firestore not available: cannot save user profile');
      return;
    }
    try {
      final userData = {
        'uid': uid,
        'name': name,
        'email': email,
        'phone': phone ?? '',
        'bloodGroup': bloodGroup ?? '',
        'medicalNotes': medicalNotes ?? '',
        'updatedAt': FieldValue.serverTimestamp(),
        ...?extraData,
      };

      await collection.doc(uid).set(userData, SetOptions(merge: true));
      debugPrint('👤 Firestore profile saved for user $uid');
    } catch (e) {
      debugPrint('⚠️ Error saving user profile in Firestore: $e');
      rethrow;
    }
  }

  /// Get user profile document snapshot
  Future<DocumentSnapshot<Map<String, dynamic>>?> getUserProfile(String uid) {
    return _usersCollection?.doc(uid).get() ?? Future.value(null);
  }

  /// Stream of user profile updates
  Stream<DocumentSnapshot<Map<String, dynamic>>> streamUserProfile(String uid) {
    final collection = _usersCollection;
    if (collection == null) return const Stream.empty();
    return collection.doc(uid).snapshots();
  }

  /// Update only the user's FCM token without overwriting profile fields
  Future<void> updateFcmToken({
    required String uid,
    required String token,
  }) async {
    final collection = _usersCollection;
    if (collection == null) {
      debugPrint('⚠️ Firestore not available: cannot update FCM token');
      return;
    }
    try {
      await collection.doc(uid).set({
        'uid': uid,
        'fcmToken': token,
        'lastTokenUpdate': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      debugPrint('✅ FCM token updated in Firestore for user $uid');
    } catch (e) {
      debugPrint('⚠️ Error updating FCM token in Firestore: $e');
      rethrow;
    }
  }

  // ──────────────────────────────────────────────
  // Emergency Contacts Operations
  // ──────────────────────────────────────────────

  /// Collection reference for user's emergency contacts
  CollectionReference<Map<String, dynamic>>? _contactsRef(String uid) =>
      _usersCollection?.doc(uid).collection('contacts');

  /// Add emergency contact
  Future<String> addEmergencyContact({
    required String uid,
    required String name,
    required String phone,
    required String relation,
    bool isPrimary = false,
  }) async {
    final ref = _contactsRef(uid);
    if (ref == null) {
      throw StateError('Firestore is not initialized.');
    }
    try {
      final docRef = await ref.add({
        'name': name,
        'phone': phone,
        'relation': relation,
        'isPrimary': isPrimary,
        'createdAt': FieldValue.serverTimestamp(),
      });
      return docRef.id;
    } catch (e) {
      debugPrint('⚠️ Error adding contact in Firestore: $e');
      rethrow;
    }
  }

  /// Get a single emergency contact document
  Future<DocumentSnapshot<Map<String, dynamic>>?> getEmergencyContact({
    required String uid,
    required String contactId,
  }) async {
    final ref = _contactsRef(uid);
    if (ref == null) return null;
    try {
      return await ref.doc(contactId).get();
    } catch (e) {
      debugPrint('⚠️ Error fetching contact from Firestore: $e');
      rethrow;
    }
  }

  /// Update emergency contact
  Future<void> updateEmergencyContact({
    required String uid,
    required String contactId,
    required Map<String, dynamic> data,
  }) async {
    final ref = _contactsRef(uid);
    if (ref == null) return;
    try {
      await ref.doc(contactId).update(data);
    } catch (e) {
      debugPrint('⚠️ Error updating contact in Firestore: $e');
      rethrow;
    }
  }

  /// Delete emergency contact
  Future<void> deleteEmergencyContact({
    required String uid,
    required String contactId,
  }) async {
    final ref = _contactsRef(uid);
    if (ref == null) return;
    try {
      await ref.doc(contactId).delete();
    } catch (e) {
      debugPrint('⚠️ Error deleting contact in Firestore: $e');
      rethrow;
    }
  }

  /// Stream list of emergency contacts for user
  Stream<QuerySnapshot<Map<String, dynamic>>> streamEmergencyContacts(String uid) {
    final ref = _contactsRef(uid);
    if (ref == null) return const Stream.empty();
    return ref.orderBy('createdAt', descending: true).snapshots();
  }

  // ──────────────────────────────────────────────
  // Emergency SOS Incident Operations
  // ──────────────────────────────────────────────

  /// Trigger a new SOS Incident alert in real-time Firestore
  Future<String> triggerSosIncident({
    required String uid,
    required String userName,
    double? latitude,
    double? longitude,
    required String triggerSource, // 'wearable_button', 'app_button', 'voice_command', etc.
    String? address,
    Map<String, dynamic>? additionalData,
  }) async {
    final collection = _incidentsCollection;
    if (collection == null) {
      throw StateError('Firestore is not initialized.');
    }
    try {
      final hasLocation = latitude != null && longitude != null;
      final docRef = await collection.add({
        'userId': uid,
        'userName': userName,
        'status': 'ACTIVE', // 'ACTIVE', 'RESOLVED', 'CANCELLED'
        'triggerSource': triggerSource,
        'hasLocation': hasLocation,
        'initialLocation': hasLocation ? GeoPoint(latitude, longitude) : null,
        'address': address ?? (hasLocation ? '' : 'GPS Location Unavailable'),
        'startedAt': FieldValue.serverTimestamp(),
        'resolvedAt': null,
        ...?additionalData,
      });

      // Also append initial location breadcrumb if GPS fix is available
      if (hasLocation) {
        await addLocationBreadcrumb(
          incidentId: docRef.id,
          latitude: latitude,
          longitude: longitude,
        );
      }

      debugPrint('🚨 SOS Incident created in Firestore with ID: ${docRef.id}');
      return docRef.id;
    } catch (e) {
      debugPrint('⚠️ Error triggering SOS Incident in Firestore: $e');
      rethrow;
    }
  }

  /// Append real-time location breadcrumb to active SOS incident
  Future<void> addLocationBreadcrumb({
    required String incidentId,
    required double latitude,
    required double longitude,
    double? accuracy,
    double? speed,
  }) async {
    final collection = _incidentsCollection;
    if (collection == null) return;
    try {
      await collection
          .doc(incidentId)
          .collection('locations')
          .add({
        'location': GeoPoint(latitude, longitude),
        'accuracy': accuracy ?? 0.0,
        'speed': speed ?? 0.0,
        'timestamp': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('⚠️ Error adding location breadcrumb: $e');
    }
  }

  /// Mark SOS Incident as RESOLVED or CANCELLED
  Future<void> resolveSosIncident({
    required String incidentId,
    String resolutionStatus = 'RESOLVED',
    String? note,
  }) async {
    final collection = _incidentsCollection;
    if (collection == null) return;
    try {
      final updateData = <String, dynamic>{
        'status': resolutionStatus,
        'resolvedAt': FieldValue.serverTimestamp(),
      };
      if (note != null && note.isNotEmpty) {
        updateData['resolutionNote'] = note;
      }
      await collection.doc(incidentId).update(updateData);
      debugPrint('✅ SOS Incident $incidentId marked as $resolutionStatus');
    } catch (e) {
      debugPrint('⚠️ Error resolving SOS Incident: $e');
      rethrow;
    }
  }

  /// Stream live active SOS incident updates
  Stream<DocumentSnapshot<Map<String, dynamic>>> streamIncident(String incidentId) {
    final collection = _incidentsCollection;
    if (collection == null) return const Stream.empty();
    return collection.doc(incidentId).snapshots();
  }

  /// Stream real-time location breadcrumbs for active SOS incident
  Stream<QuerySnapshot<Map<String, dynamic>>> streamIncidentLocations(String incidentId) {
    final collection = _incidentsCollection;
    if (collection == null) return const Stream.empty();
    return collection
        .doc(incidentId)
        .collection('locations')
        .orderBy('timestamp', descending: true)
        .snapshots();
  }

  /// Stream list of SOS incidents for a specific user
  Stream<QuerySnapshot<Map<String, dynamic>>> streamUserIncidents(String uid) {
    final collection = _incidentsCollection;
    if (collection == null) return const Stream.empty();
    return collection
        .where('userId', isEqualTo: uid)
        .orderBy('startedAt', descending: true)
        .snapshots();
  }

  // ──────────────────────────────────────────────
  // Secure Live Location Sharing Operations
  // ──────────────────────────────────────────────

  CollectionReference<Map<String, dynamic>>? get _liveSharesCollection =>
      _firestore?.collection('live_shares');

  /// Resolve registered user UIDs matching a list of contact phone numbers
  Future<List<String>> resolveGuardianUidsByPhones(List<String> phones) async {
    final usersCol = _usersCollection;
    if (usersCol == null || phones.isEmpty) return [];
    final uids = <String>[];
    for (final phone in phones) {
      final trimmed = phone.trim();
      if (trimmed.isEmpty) continue;
      try {
        final snap = await usersCol.where('phone', isEqualTo: trimmed).limit(1).get();
        if (snap.docs.isNotEmpty) {
          uids.add(snap.docs.first.id);
        }
      } catch (e) {
        debugPrint('⚠️ Error resolving guardian UID for $trimmed: $e');
      }
    }
    return uids;
  }

  /// Create an access-controlled live location share session
  Future<void> createLiveShare({
    required String shareId,
    required String ownerUid,
    required String ownerName,
    required List<String> allowedUids,
    required List<String> sharedWithNames,
    int? durationMinutes,
    double? latitude,
    double? longitude,
    double? accuracy,
    String? address,
  }) async {
    final collection = _liveSharesCollection;
    if (collection == null) {
      throw StateError('Firestore is not initialized.');
    }
    final expiresAt = durationMinutes != null
        ? Timestamp.fromDate(DateTime.now().add(Duration(minutes: durationMinutes)))
        : null;

    await collection.doc(shareId).set({
      'shareId': shareId,
      'ownerUid': ownerUid,
      'ownerName': ownerName,
      'allowedUids': allowedUids,
      'sharedWithNames': sharedWithNames,
      'active': true,
      'durationMinutes': durationMinutes,
      'expiresAt': expiresAt,
      'latestLocation': (latitude != null && longitude != null)
          ? GeoPoint(latitude, longitude)
          : null,
      'accuracy': accuracy,
      'address': address ?? '',
      'startedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Update the live location on an active share session
  Future<void> updateLiveShareLocation({
    required String shareId,
    required double latitude,
    required double longitude,
    double? accuracy,
    String? address,
  }) async {
    final collection = _liveSharesCollection;
    if (collection == null) return;
    try {
      await collection.doc(shareId).update({
        'latestLocation': GeoPoint(latitude, longitude),
        'accuracy': accuracy ?? 0.0,
        if (address != null && address.isNotEmpty) 'address': address,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('⚠️ Error updating live share location: $e');
    }
  }

  /// Immediately revoke / stop an active live location share
  Future<void> stopLiveShare(String shareId) async {
    final collection = _liveSharesCollection;
    if (collection == null) return;
    await collection.doc(shareId).update({
      'active': false,
      'stoppedAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Stream a live share document
  Stream<DocumentSnapshot<Map<String, dynamic>>> streamLiveShare(String shareId) {
    final collection = _liveSharesCollection;
    if (collection == null) return const Stream.empty();
    return collection.doc(shareId).snapshots();
  }
}

