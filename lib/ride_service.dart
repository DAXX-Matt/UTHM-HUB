import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class RideService {
  final _rides = FirebaseFirestore.instance.collection('rides');

  /// Simple campus fare: RM 2.00 base + RM 1.20 per km.
  static double estimateFare(double distanceKm) => 2.0 + 1.2 * distanceKm;

  Future<String> requestRide({
    required LatLng pickup,
    required String pickupAddress,
    required LatLng dropoff,
    required String destination,
    double? distanceKm,
    double? fareRm,
  }) async {
    final user = FirebaseAuth.instance.currentUser!;
    // real name from users collection (never email)
    String passengerName = 'Passenger';
    try {
      final me = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final n = (me.data()?['name'] ?? '').toString().trim();
      if (n.isNotEmpty && !n.contains('@')) passengerName = n;
    } catch (_) {}

    final doc = await _rides.add({
      'passengerUid': user.uid,
      'passengerName': passengerName,
      'pickup': GeoPoint(pickup.latitude, pickup.longitude),
      'pickupAddress': pickupAddress,
      'dropoff': GeoPoint(dropoff.latitude, dropoff.longitude),
      'destination': destination,
      'distanceKm': distanceKm,
      'fare': fareRm,
      'status': 'pending',
      'driverUid': null,
      'driverName': null,
      'driverLocation': null,
      'rejectedBy': <String>[],
      'createdAt': FieldValue.serverTimestamp(),
    });
    return doc.id;
  }

  Stream<QuerySnapshot> pendingRides() =>
      _rides.where('status', isEqualTo: 'pending').snapshots();

  Stream<QuerySnapshot> myAcceptedRides(String driverUid) => _rides
      .where('driverUid', isEqualTo: driverUid)
      .where('status', isEqualTo: 'accepted')
      .snapshots();

  /// Ride history (all statuses), sorted client-side by date.
  Stream<QuerySnapshot> historyAsPassenger(String uid) =>
      _rides.where('passengerUid', isEqualTo: uid).snapshots();

  Stream<QuerySnapshot> historyAsDriver(String uid) =>
      _rides.where('driverUid', isEqualTo: uid).snapshots();

  Future<void> acceptRide(String rideId) async {
    final user = FirebaseAuth.instance.currentUser!;
    String driverName = 'Driver';
    try {
      final me = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final n = (me.data()?['name'] ?? '').toString().trim();
      if (n.isNotEmpty && !n.contains('@')) driverName = n;
    } catch (_) {}
    await _rides.doc(rideId).update({
      'status': 'accepted',
      'driverUid': user.uid,
      'driverName': driverName,
      'acceptedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Driver shares live position -> passenger sees it move on the map.
  Future<void> updateDriverLocation(
      String rideId, double lat, double lng) async {
    try {
      await _rides.doc(rideId).update({
        'driverLocation': GeoPoint(lat, lng),
        'driverLocationAt': FieldValue.serverTimestamp(),
      });
    } catch (_) {}
  }

  // Passenger cancels (while pending or accepted, before trip starts)
  Future<void> cancelRide(String rideId, String reason) async {
    await _rides.doc(rideId).update({
      'status': 'cancelled_by_passenger',
      'cancelReason': reason,
      'cancelledAt': FieldValue.serverTimestamp(),
    });
  }

  // Driver rejects: just hides it for THIS driver
  Future<void> rejectRide(String rideId) async {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    await _rides.doc(rideId).update({
      'rejectedBy': FieldValue.arrayUnion([uid]),
    });
  }

  Future<void> updateStatus(String rideId, String status) =>
      _rides.doc(rideId).update({'status': status});

  Stream<DocumentSnapshot> rideStatus(String rideId) =>
      _rides.doc(rideId).snapshots();

  static String latLngString(GeoPoint g) => '${g.latitude},${g.longitude}';
}
