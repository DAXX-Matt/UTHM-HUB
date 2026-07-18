import 'dart:async';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:iconsax/iconsax.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_theme.dart';
import 'ride_service.dart';
import 'ride_history_screen.dart';
import 'chat_screen.dart';
import 'app_bottom_bar.dart';

class DriverScreen extends StatefulWidget {
  const DriverScreen({super.key});

  @override
  State<DriverScreen> createState() => _DriverScreenState();
}

class _DriverScreenState extends State<DriverScreen> {
  final _ride = RideService();
  StreamSubscription<QuerySnapshot>? _acceptedSub;
  StreamSubscription<Position>? _posSub;
  List<String> _activeRideIds = [];

  @override
  void initState() {
    super.initState();
    final myUid = FirebaseAuth.instance.currentUser!.uid;
    // Track my active rides; while I have at least one, stream my GPS
    // position into those ride documents (passenger sees me move live).
    _acceptedSub = _ride.myAcceptedRides(myUid).listen((snap) {
      _activeRideIds = snap.docs.map((d) => d.id).toList();
      if (_activeRideIds.isNotEmpty) {
        _startLocationStream();
      } else {
        _stopLocationStream();
      }
    }, onError: (_) {});
  }

  Future<void> _startLocationStream() async {
    if (_posSub != null) return; // already streaming
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        return;
      }
      _posSub = Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          distanceFilter: 20, // update every ~20 meters
        ),
      ).listen((pos) {
        for (final id in _activeRideIds) {
          _ride.updateDriverLocation(id, pos.latitude, pos.longitude);
        }
      }, onError: (_) {});
    } catch (_) {}
  }

  void _stopLocationStream() {
    _posSub?.cancel();
    _posSub = null;
  }

  @override
  void dispose() {
    _acceptedSub?.cancel();
    _stopLocationStream();
    super.dispose();
  }

  Future<void> _launchMaps(GeoPoint g) async {
    final url = Uri.parse(
        'https://www.google.com/maps/search/?api=1&query=${RideService.latLngString(g)}');
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  void _openChat(
      BuildContext context, String rideId, Map<String, dynamic> data) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          chatId: 'ride_$rideId',
          title: data['passengerName'] ?? 'Passenger',
          otherUid: data['passengerUid'] ?? '',
          otherName: data['passengerName'] ?? 'Passenger',
        ),
      ),
    );
  }

  // ---------- modern building blocks ----------
  Widget _rideCard({
    required BuildContext context,
    required Map<String, dynamic> data,
    required dynamic fare,
    required List<Widget> children,
  }) {
    final name = (data['passengerName'] ?? 'Passenger').toString();
    final initial = name.isNotEmpty ? name[0].toUpperCase() : 'P';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: AppColors.accent.withValues(alpha: 0.12),
                  child: Text(initial,
                      style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.w800,
                          color: AppColors.accent)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.text)),
                      const Text('Passenger',
                          style:
                              TextStyle(fontSize: 11.5, color: AppColors.grey)),
                    ],
                  ),
                ),
                if (fare != null)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.accent.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text('RM ${(fare as num).toStringAsFixed(2)}',
                        style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                            color: AppColors.accent)),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            _routeRow(Iconsax.location, AppColors.online, 'Pickup',
                (data['pickupAddress'] ?? '-').toString()),
            Padding(
              padding: const EdgeInsets.only(left: 9),
              child: Container(width: 2, height: 14, color: AppColors.border),
            ),
            _routeRow(Iconsax.flag, Colors.red, 'Destination',
                (data['destination'] ?? '-').toString()),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _routeRow(IconData icon, Color color, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
          child: Icon(icon, size: 12, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style:
                      const TextStyle(fontSize: 10.5, color: AppColors.grey)),
              Text(value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.text)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _chatButton(VoidCallback onTap) {
    return Material(
      color: AppColors.accent.withValues(alpha: 0.1),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: const Padding(
          padding: EdgeInsets.all(11),
          child: Icon(Iconsax.message, color: AppColors.accent, size: 20),
        ),
      ),
    );
  }

  Widget _emptyRides(IconData icon, String title, String subtitle) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
                color: AppColors.accent.withValues(alpha: 0.1),
                shape: BoxShape.circle),
            child: Icon(icon, size: 44, color: AppColors.accent),
          ),
          const SizedBox(height: 16),
          Text(title,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text)),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 50),
            child: Text(subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: AppColors.grey)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final myUid = FirebaseAuth.instance.currentUser!.uid;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        bottomNavigationBar: const AppBottomBar(current: AppTab.none),
        backgroundColor: AppColors.bg,
        appBar: AppBar(
          title: const Text('Driver Hub'),
          actions: [
            IconButton(
              tooltip: 'Ride History',
              icon: const Icon(Iconsax.clock),
              onPressed: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const RideHistoryScreen())),
            ),
          ],
          bottom: const TabBar(
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white60,
            tabs: [
              Tab(icon: Icon(Iconsax.notification), text: 'Requests'),
              Tab(icon: Icon(Iconsax.car), text: 'My Rides'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _pendingTab(myUid),
            _acceptedTab(myUid),
          ],
        ),
      ),
    );
  }

  // ---------- TAB 1: pending requests ----------
  Widget _pendingTab(String myUid) {
    return StreamBuilder<QuerySnapshot>(
      stream: _ride.pendingRides(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final rides = (snap.data?.docs ?? []).where((d) {
          final m = d.data() as Map<String, dynamic>;
          final rejected = List<String>.from(m['rejectedBy'] ?? []);
          return !rejected.contains(myUid);
        }).toList();
        if (rides.isEmpty) {
          return _emptyRides(Iconsax.notification, 'No ride requests',
              'New passenger requests will appear here.');
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
          itemCount: rides.length,
          itemBuilder: (context, i) {
            final doc = rides[i];
            final data = doc.data() as Map<String, dynamic>;
            final pickup = data['pickup'] as GeoPoint?;
            final fare = data['fare'];
            return _rideCard(
              context: context,
              data: data,
              fare: fare,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.online,
                            minimumSize: const Size.fromHeight(44)),
                        icon: const Icon(Iconsax.tick_circle, size: 18),
                        label: const Text('Accept'),
                        onPressed: () async {
                          await _ride.acceptRide(doc.id);
                          if (pickup != null) await _launchMaps(pickup);
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.red,
                            minimumSize: const Size.fromHeight(44),
                            side: const BorderSide(color: Colors.red)),
                        icon: const Icon(Icons.cancel_outlined, size: 18),
                        label: const Text('Reject'),
                        onPressed: () => _ride.rejectRide(doc.id),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _chatButton(() => _openChat(context, doc.id, data)),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }

  // ---------- TAB 2: rides I accepted ----------
  Widget _acceptedTab(String myUid) {
    return StreamBuilder<QuerySnapshot>(
      stream: _ride.myAcceptedRides(myUid),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final rides = snap.data?.docs ?? [];
        if (rides.isEmpty) {
          return _emptyRides(Iconsax.car, 'No active rides',
              'Rides you accept will show up here.');
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
          itemCount: rides.length,
          itemBuilder: (context, i) {
            final doc = rides[i];
            final data = doc.data() as Map<String, dynamic>;
            final pickup = data['pickup'] as GeoPoint?;
            final fare = data['fare'];
            final live = _posSub != null;
            return _rideCard(
              context: context,
              data: data,
              fare: fare,
              children: [
                // live location status chip
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: (live ? AppColors.online : AppColors.grey)
                        .withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(live ? Iconsax.location : Icons.location_off,
                          size: 14,
                          color: live ? AppColors.online : AppColors.grey),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                            live
                                ? 'Sharing live location with passenger'
                                : 'Live location off — allow GPS permission',
                            style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color:
                                    live ? AppColors.online : AppColors.grey)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(44)),
                        icon: const Icon(Iconsax.map, size: 18),
                        label: const Text('Navigate'),
                        onPressed:
                            pickup == null ? null : () => _launchMaps(pickup),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.online,
                            minimumSize: const Size.fromHeight(44)),
                        icon: const Icon(Iconsax.tick_circle, size: 18),
                        label: const Text('Complete'),
                        onPressed: () =>
                            _ride.updateStatus(doc.id, 'completed'),
                      ),
                    ),
                    const SizedBox(width: 6),
                    _chatButton(() => _openChat(context, doc.id, data)),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }
}
