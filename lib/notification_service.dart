import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Saves this device's FCM token so the Cloud Function can send
/// push notifications for new chat messages. Respects the user's
/// "Notifications" preference (users/{uid}.notificationsEnabled): when it is
/// off, no token is stored, so the server has nothing to push to.
class NotificationService {
  static final NotificationService _instance = NotificationService._();
  factory NotificationService() => _instance;
  NotificationService._();

  String? _savedForUid;

  DocumentReference<Map<String, dynamic>> _userRef(String uid) =>
      FirebaseFirestore.instance.collection('users').doc(uid);

  Future<void> init(String uid) async {
    if (_savedForUid == uid) return;
    try {
      // Default ON when the field has never been set.
      final snap = await _userRef(uid).get();
      final enabled = (snap.data()?['notificationsEnabled'] ?? true) == true;
      if (!enabled) {
        // Clear any stale token so the server won't push to this user.
        await _userRef(uid)
            .set({'fcmToken': FieldValue.delete()}, SetOptions(merge: true));
        _savedForUid = uid;
        return;
      }
      final fm = FirebaseMessaging.instance;
      await fm.requestPermission(); // Android 13+ notification permission
      final token = await fm.getToken();
      if (token != null) {
        await _userRef(uid).set({'fcmToken': token}, SetOptions(merge: true));
      }
      fm.onTokenRefresh.listen((t) {
        _userRef(uid).set({'fcmToken': t}, SetOptions(merge: true));
      }, onError: (_) {});
      _savedForUid = uid;
    } catch (_) {
      // notifications are optional; never block login on this
    }
  }

  /// Turn push notifications on/off for this user and persist the choice.
  /// On: re-register this device's token. Off: remove the token entirely.
  Future<void> setEnabled(String uid, bool enabled) async {
    final fm = FirebaseMessaging.instance;
    if (enabled) {
      await fm.requestPermission();
      final token = await fm.getToken();
      await _userRef(uid).set({
        'notificationsEnabled': true,
        if (token != null) 'fcmToken': token,
      }, SetOptions(merge: true));
      _savedForUid = uid;
    } else {
      await _userRef(uid).set({
        'notificationsEnabled': false,
        'fcmToken': FieldValue.delete(),
      }, SetOptions(merge: true));
      // Re-evaluate on next init.
      _savedForUid = null;
    }
  }
}
