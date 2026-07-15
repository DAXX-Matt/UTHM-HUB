import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

/// Real presence system.
/// - Heartbeat: updates lastSeen every 60 seconds while the app is open.
/// - Lifecycle: app minimized/closed -> offline, reopened -> online.
/// - A user counts as ONLINE only if isOnline == true AND their last
///   heartbeat is fresh (< 5 minutes). See AppUser.isReallyOnline.
class PresenceService with WidgetsBindingObserver {
  static final PresenceService _instance = PresenceService._();
  factory PresenceService() => _instance;
  PresenceService._();

  Timer? _heartbeat;
  String? _uid;

  /// Call when a user is logged in.
  void start(String uid) {
    if (_uid == uid && _heartbeat != null) return; // already running
    _stopLocal();
    _uid = uid;
    WidgetsBinding.instance.addObserver(this);
    _setOnline(true);
    _heartbeat =
        Timer.periodic(const Duration(seconds: 60), (_) => _setOnline(true));
  }

  /// Call on logout: mark offline, then stop the heartbeat.
  Future<void> stop() async {
    await _setOnline(false);
    _stopLocal();
  }

  void _stopLocal() {
    _heartbeat?.cancel();
    _heartbeat = null;
    WidgetsBinding.instance.removeObserver(this);
    _uid = null;
  }

  Future<void> _setOnline(bool value) async {
    final uid = _uid;
    if (uid == null) return;
    try {
      await FirebaseFirestore.instance.collection('users').doc(uid).set({
        'isOnline': value,
        'lastSeen': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (_) {
      // ignore network hiccups; next heartbeat will retry
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _setOnline(true);
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      _setOnline(false);
    }
  }
}
