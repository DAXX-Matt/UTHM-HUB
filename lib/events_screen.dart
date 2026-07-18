import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax/iconsax.dart';
import 'package:intl/intl.dart';
import 'app_theme.dart';
import 'firestore_service.dart';
import 'ui_helper.dart';
import 'add_event_screen.dart';
import 'photo_view_screen.dart';
import 'app_bottom_bar.dart';

class EventsScreen extends StatelessWidget {
  const EventsScreen({super.key});

  static const _accent = Color(0xFF7B1FA2);

  @override
  Widget build(BuildContext context) {
    final store = FirestoreService();
    return Scaffold(
      bottomNavigationBar: const AppBottomBar(current: AppTab.none),
      backgroundColor: AppColors.bg,
      appBar: AppBar(title: const Text('Campus Events')),
      body: StreamBuilder<QuerySnapshot>(
        stream: store.getEvents(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snap.data?.docs ?? [];
          if (docs.isEmpty) return _emptyState();
          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 90),
            itemCount: docs.length,
            itemBuilder: (context, i) => _card(
                context, store, docs[i].id, docs[i].data() as Map<String, dynamic>),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _accent,
        foregroundColor: Colors.white,
        icon: const Icon(Iconsax.add),
        label: Text('Create',
            style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w700, fontSize: 14.5)),
        onPressed: () async {
          if (!await requireCompleteProfile(context)) return;
          if (!context.mounted) return;
          Navigator.push(context,
              MaterialPageRoute(builder: (_) => const AddEventScreen()));
        },
      ),
    );
  }

  Widget _card(BuildContext context, FirestoreService store, String id,
      Map<String, dynamic> d) {
    final myUid = FirebaseAuth.instance.currentUser!.uid;
    final isMine = (d['organizerUid'] ?? '') == myUid;
    final organizer =
        FirestoreService.displayName(d['organizerName']?.toString());
    final img = (d['imageUrl'] ?? '').toString();
    final date = (d['date'] as Timestamp?)?.toDate();
    final isPast = date != null && date.isBefore(DateTime.now());
    final interested = List<String>.from(d['interestedUsers'] ?? []);
    final iAmInterested = interested.contains(myUid);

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (img.isNotEmpty)
            GestureDetector(
              onTap: () =>
                  PhotoViewScreen.open(context, img, heroTag: 'event_$id'),
              child: ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(18)),
                child: Hero(
                  tag: 'event_$id',
                  child: CachedNetworkImage(
                    imageUrl: img,
                    height: 150,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    placeholder: (c, u) =>
                        Container(height: 150, color: Colors.grey.shade100),
                    errorWidget: (c, u, e) => Container(
                        height: 150,
                        color: Colors.grey.shade100,
                        child: const Icon(Iconsax.gallery_slash,
                            color: AppColors.grey)),
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ---------- date chip ----------
                Container(
                  width: 56,
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        _accent.withValues(alpha: 0.18),
                        _accent.withValues(alpha: 0.08),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      Text(date == null ? '--' : DateFormat('MMM').format(date),
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: _accent)),
                      Text(date == null ? '--' : DateFormat('d').format(date),
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 20,
                              fontWeight: FontWeight.w800,
                              color: _accent)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(d['title'] ?? 'Untitled',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.plusJakartaSans(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w800)),
                          ),
                          if (isPast)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.grey.withValues(alpha: 0.18),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text('PAST',
                                  style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.grey)),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      _iconLine(Iconsax.clock,
                          date == null ? '-' : DateFormat('h:mm a').format(date)),
                      _iconLine(Iconsax.location, (d['location'] ?? '-').toString()),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if ((d['description'] ?? '').toString().isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              child: Text(d['description'],
                  style: const TextStyle(
                      fontSize: 13.5, height: 1.4, color: AppColors.text)),
            ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
            child: Row(
              children: [
                const Icon(Iconsax.user, size: 13, color: AppColors.grey),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                      '$organizer · ${interested.length} interested',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 11.5, color: AppColors.grey)),
                ),
                if (isMine)
                  IconButton(
                    tooltip: 'Delete event',
                    icon: const Icon(Iconsax.trash, size: 18, color: Colors.red),
                    onPressed: () => _confirmDelete(context, store, id),
                  )
                else
                  TextButton.icon(
                    style: TextButton.styleFrom(
                        foregroundColor: iAmInterested ? _accent : AppColors.grey),
                    icon: Icon(
                        iAmInterested ? Icons.star_rounded : Icons.star_border_rounded,
                        size: 18),
                    label: Text(iAmInterested ? 'Interested' : 'Interest'),
                    onPressed: () async {
                      try {
                        await store.toggleEventInterest(id, !iAmInterested);
                      } catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Failed: $e')));
                        }
                      }
                    },
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconLine(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(
          children: [
            Icon(icon, size: 13, color: AppColors.grey),
            const SizedBox(width: 4),
            Expanded(
              child: Text(text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: AppColors.grey)),
            ),
          ],
        ),
      );

  void _confirmDelete(BuildContext context, FirestoreService store, String id) {
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete event'),
        content: const Text('Remove this event?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              await store.deleteEvent(id);
              if (c.mounted) Navigator.pop(c);
            },
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: _accent.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.celebration_outlined,
                size: 44, color: _accent),
          ),
          const SizedBox(height: 16),
          Text('No events yet',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text)),
          const SizedBox(height: 6),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 50),
            child: Text('Be the first to share a campus event!',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppColors.grey)),
          ),
        ],
      ),
    );
  }
}
