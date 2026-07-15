import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:iconsax/iconsax.dart';
import 'app_theme.dart';
import 'ride_service.dart';
import 'chat_screen.dart';

class RideStatusScreen extends StatefulWidget {
  final String rideId;
  const RideStatusScreen({super.key, required this.rideId});

  @override
  State<RideStatusScreen> createState() => _RideStatusScreenState();
}

class _RideStatusScreenState extends State<RideStatusScreen> {
  final _ride = RideService();
  GoogleMapController? _map;

  Future<void> _cancel(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Cancel Ride'),
        content: const Text('Are you sure you want to cancel this ride?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('No')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Yes, cancel',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _ride.cancelRide(widget.rideId, 'Cancelled by passenger');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(title: const Text('Ride Status')),
      body: StreamBuilder<DocumentSnapshot>(
        stream: _ride.rideStatus(widget.rideId),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snap.hasData || !snap.data!.exists) {
            return const Center(child: Text('Ride not found.'));
          }
          final data = snap.data!.data() as Map<String, dynamic>;
          final status = (data['status'] ?? 'pending').toString();

          if (status == 'pending') return _pendingView(context, data);
          if (status == 'accepted') return _acceptedView(context, data);
          if (status == 'cancelled_by_passenger') {
            return _endView(Icons.cancel, Colors.red, 'Ride cancelled.');
          }
          return _endView(
              Icons.flag, Colors.green, 'Trip completed. Thank you!');
        },
      ),
    );
  }

  // ---------- PENDING ----------
  Widget _pendingView(BuildContext context, Map<String, dynamic> data) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 20),
            const Text('Looking for a driver...',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Text('To: ${data['destination'] ?? '-'}',
                style: const TextStyle(color: AppColors.grey)),
            if (data['fare'] != null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                    'Estimated fare: RM ${(data['fare'] as num).toStringAsFixed(2)}',
                    style: const TextStyle(
                        color: AppColors.accent, fontWeight: FontWeight.w700)),
              ),
            const SizedBox(height: 28),
            OutlinedButton(
              style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                  side: const BorderSide(color: Colors.red)),
              onPressed: () => _cancel(context),
              child: const Text('Cancel Ride'),
            ),
          ],
        ),
      ),
    );
  }

  // ---------- ACCEPTED: live map ----------
  Widget _acceptedView(BuildContext context, Map<String, dynamic> data) {
    final pickup = data['pickup'] as GeoPoint?;
    final dropoff = data['dropoff'] as GeoPoint?;
    final driverLoc = data['driverLocation'] as GeoPoint?;
    final driverName = (data['driverName'] ?? 'Driver').toString();
    final driverUid = (data['driverUid'] ?? '').toString();

    final markers = <Marker>{};
    if (pickup != null) {
      markers.add(Marker(
        markerId: const MarkerId('pickup'),
        position: LatLng(pickup.latitude, pickup.longitude),
        infoWindow: const InfoWindow(title: 'Pickup'),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
      ));
    }
    if (dropoff != null) {
      markers.add(Marker(
        markerId: const MarkerId('dropoff'),
        position: LatLng(dropoff.latitude, dropoff.longitude),
        infoWindow: const InfoWindow(title: 'Destination'),
      ));
    }
    if (driverLoc != null) {
      markers.add(Marker(
        markerId: const MarkerId('driver'),
        position: LatLng(driverLoc.latitude, driverLoc.longitude),
        infoWindow: InfoWindow(title: driverName),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueAzure),
      ));
      // follow the driver as they move (real-time)
      _map?.animateCamera(CameraUpdate.newLatLng(
          LatLng(driverLoc.latitude, driverLoc.longitude)));
    }

    final start = driverLoc ?? pickup;

    return Column(
      children: [
        // ---------- LIVE MAP ----------
        Expanded(
          child: start == null
              ? const Center(child: Text('Waiting for location...'))
              : GoogleMap(
                  initialCameraPosition: CameraPosition(
                    target: LatLng(start.latitude, start.longitude),
                    zoom: 15,
                  ),
                  markers: markers,
                  onMapCreated: (c) => _map = c,
                ),
        ),
        // ---------- INFO PANEL ----------
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            boxShadow: [
              BoxShadow(color: Colors.black12, blurRadius: 12),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.accent.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Iconsax.driving,
                        color: AppColors.accent, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(driverName,
                            style: const TextStyle(
                                fontWeight: FontWeight.w800, fontSize: 16)),
                        Text(
                            driverLoc == null
                                ? 'Driver is on the way!'
                                : 'Live location active',
                            style: TextStyle(
                                fontSize: 12,
                                color: driverLoc == null
                                    ? AppColors.grey
                                    : Colors.green)),
                      ],
                    ),
                  ),
                  if (data['fare'] != null)
                    Text('RM ${(data['fare'] as num).toStringAsFixed(2)}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: AppColors.accent)),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      icon: const Icon(Iconsax.message, size: 18),
                      label: const Text('Chat'),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ChatScreen(
                            chatId: 'ride_${widget.rideId}',
                            title: driverName,
                            otherUid: driverUid,
                            otherName: driverName,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                          foregroundColor: Colors.red,
                          side: const BorderSide(color: Colors.red)),
                      onPressed: () => _cancel(context),
                      child: const Text('Cancel'),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () =>
                      _ride.updateStatus(widget.rideId, 'completed'),
                  child: const Text('End Trip'),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _endView(IconData icon, Color color, String text) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 80),
          const SizedBox(height: 12),
          Text(text, style: const TextStyle(fontSize: 18)),
          const SizedBox(height: 20),
          OutlinedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Back to Home'),
          ),
        ],
      ),
    );
  }
}
