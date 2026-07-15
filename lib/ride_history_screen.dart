import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:iconsax/iconsax.dart';
import 'package:intl/intl.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_theme.dart';
import 'ride_service.dart';

class RideHistoryScreen extends StatelessWidget {
  const RideHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;
    final ride = RideService();

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: AppColors.bg,
        appBar: AppBar(
          title: const Text('Ride History'),
          bottom: const TabBar(
            indicatorColor: Colors.white,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white60,
            tabs: [
              Tab(icon: Icon(Iconsax.user), text: 'As Passenger'),
              Tab(icon: Icon(Iconsax.driving), text: 'As Driver'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _historyList(ride.historyAsPassenger(uid)),
            _historyList(ride.historyAsDriver(uid)),
          ],
        ),
      ),
    );
  }

  Widget _historyList(Stream<QuerySnapshot> stream) {
    return StreamBuilder<QuerySnapshot>(
      stream: stream,
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final docs = (snap.data?.docs ?? []).toList();
        if (docs.isEmpty) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                      color: AppColors.accent.withValues(alpha: 0.1),
                      shape: BoxShape.circle),
                  child: const Icon(Iconsax.clock,
                      size: 44, color: AppColors.accent),
                ),
                const SizedBox(height: 16),
                Text('No rides yet',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w700,
                        color: AppColors.text)),
                const SizedBox(height: 6),
                const Text('Your past trips will appear here.',
                    style: TextStyle(fontSize: 13, color: AppColors.grey)),
              ],
            ),
          );
        }
        // newest first (client-side, no index needed)
        docs.sort((a, b) {
          final ta = (a.data() as Map)['createdAt'] as Timestamp?;
          final tb = (b.data() as Map)['createdAt'] as Timestamp?;
          return (tb?.millisecondsSinceEpoch ?? 0)
              .compareTo(ta?.millisecondsSinceEpoch ?? 0);
        });

        return ListView.builder(
          padding: const EdgeInsets.all(12),
          itemCount: docs.length,
          itemBuilder: (context, i) {
            final m = docs[i].data() as Map<String, dynamic>;
            final status = (m['status'] ?? 'pending').toString();
            final ts = m['createdAt'] as Timestamp?;
            final dateText = ts == null
                ? '-'
                : DateFormat('d MMM yyyy, h:mm a').format(ts.toDate());
            final fare = m['fare'];
            final fareText =
                fare == null ? '-' : 'RM ${(fare as num).toStringAsFixed(2)}';

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(m['destination'] ?? '-',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 15)),
                      ),
                      _statusChip(status),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Iconsax.location,
                          size: 13, color: AppColors.grey),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text('From: ${m['pickupAddress'] ?? '-'}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.grey)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Iconsax.calendar,
                          size: 13, color: AppColors.grey),
                      const SizedBox(width: 4),
                      Text(dateText,
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.grey)),
                      const Spacer(),
                      Text(fareText,
                          style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.accent)),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _statusChip(String status) {
    Color color;
    String label;
    switch (status) {
      case 'completed':
        color = Colors.green;
        label = 'COMPLETED';
        break;
      case 'accepted':
        color = AppColors.accent;
        label = 'ONGOING';
        break;
      case 'pending':
        color = Colors.orange;
        label = 'PENDING';
        break;
      default:
        color = Colors.red;
        label = 'CANCELLED';
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(label,
          style: TextStyle(
              fontSize: 10, fontWeight: FontWeight.w800, color: color)),
    );
  }
}
