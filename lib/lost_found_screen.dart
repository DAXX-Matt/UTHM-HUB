import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax/iconsax.dart';
import 'package:intl/intl.dart';
import 'app_theme.dart';
import 'firestore_service.dart';
import 'chat_screen.dart';
import 'ui_helper.dart';
import 'add_lost_found_screen.dart';
import 'photo_view_screen.dart';
import 'app_bottom_bar.dart';

class LostFoundScreen extends StatelessWidget {
  const LostFoundScreen({super.key});

  static const lostColor = Color(0xFFEF5350);
  static const foundColor = Color(0xFF26A69A);

  @override
  Widget build(BuildContext context) {
    final store = FirestoreService();
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        bottomNavigationBar: const AppBottomBar(current: AppTab.none),
        backgroundColor: AppColors.bg,
        appBar: AppBar(
          title: const Text('Lost & Found'),
          bottom: const TabBar(
            indicatorColor: Colors.white,
            tabs: [
              Tab(text: 'Lost'),
              Tab(text: 'Found'),
            ],
          ),
        ),
        body: StreamBuilder<QuerySnapshot>(
          stream: store.getLostFound(),
          builder: (context, snap) {
            if (snap.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            final all = snap.data?.docs ?? [];
            return TabBarView(
              children: [
                _list(context, store, all, 'lost'),
                _list(context, store, all, 'found'),
              ],
            );
          },
        ),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: AppColors.accent,
          foregroundColor: Colors.white,
          icon: const Icon(Iconsax.add),
          label: Text('Report',
              style: GoogleFonts.plusJakartaSans(
                  fontWeight: FontWeight.w700, fontSize: 14.5)),
          onPressed: () async {
            if (!await requireCompleteProfile(context)) return;
            if (!context.mounted) return;
            Navigator.push(context,
                MaterialPageRoute(builder: (_) => const AddLostFoundScreen()));
          },
        ),
      ),
    );
  }

  Widget _list(BuildContext context, FirestoreService store,
      List<QueryDocumentSnapshot> all, String type) {
    final docs = all.where((d) {
      final m = d.data() as Map<String, dynamic>;
      return (m['type'] ?? 'lost') == type;
    }).toList();
    if (docs.isEmpty) return _emptyState(type);
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 90),
      itemCount: docs.length,
      itemBuilder: (context, i) =>
          _card(context, store, docs[i].id, docs[i].data() as Map<String, dynamic>),
    );
  }

  Widget _card(BuildContext context, FirestoreService store, String id,
      Map<String, dynamic> d) {
    final myUid = FirebaseAuth.instance.currentUser!.uid;
    final type = (d['type'] ?? 'lost').toString();
    final color = type == 'lost' ? lostColor : foundColor;
    final img = (d['imageUrl'] ?? '').toString();
    final resolved = d['resolved'] == true;
    final isMine = (d['contactUid'] ?? '') == myUid;
    final poster = FirestoreService.displayName(d['contactName']?.toString());
    final ts = d['createdAt'] as Timestamp?;
    final timeText =
        ts == null ? '' : DateFormat('d MMM, h:mm a').format(ts.toDate());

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
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
            child: Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(type.toUpperCase(),
                      style: GoogleFonts.plusJakartaSans(
                          color: color,
                          fontWeight: FontWeight.w800,
                          fontSize: 11)),
                ),
                const Spacer(),
                if (resolved)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.green.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text('RESOLVED',
                        style: TextStyle(
                            color: Colors.green,
                            fontWeight: FontWeight.w800,
                            fontSize: 10)),
                  ),
              ],
            ),
          ),
          if (img.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: GestureDetector(
                onTap: () =>
                    PhotoViewScreen.open(context, img, heroTag: 'lf_$id'),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Hero(
                    tag: 'lf_$id',
                    child: CachedNetworkImage(
                      imageUrl: img,
                      height: 160,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      placeholder: (c, u) =>
                          Container(height: 160, color: Colors.grey.shade100),
                      errorWidget: (c, u, e) => Container(
                          height: 160,
                          color: Colors.grey.shade100,
                          child: const Icon(Iconsax.gallery_slash,
                              color: AppColors.grey)),
                    ),
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(d['title'] ?? 'Untitled',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Iconsax.location,
                        size: 14, color: AppColors.grey),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text(d['location'] ?? '-',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 12.5, color: AppColors.grey)),
                    ),
                  ],
                ),
                if ((d['description'] ?? '').toString().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(d['description'],
                      style: const TextStyle(
                          fontSize: 13.5, height: 1.4, color: AppColors.text)),
                ],
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Icon(Iconsax.user, size: 13, color: AppColors.grey),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Text('$poster · $timeText',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 11.5, color: AppColors.grey)),
                    ),
                    if (isMine)
                      _ownerActions(context, store, id, resolved)
                    else
                      _contactButton(context, d, color),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _contactButton(
      BuildContext context, Map<String, dynamic> d, Color color) {
    return TextButton.icon(
      style: TextButton.styleFrom(foregroundColor: color),
      icon: const Icon(Iconsax.message, size: 16),
      label: const Text('Contact'),
      onPressed: () async {
        final myUid = FirebaseAuth.instance.currentUser!.uid;
        final otherUid = (d['contactUid'] ?? '').toString();
        if (otherUid.isEmpty || otherUid == myUid) return;
        if (!await requireCompleteProfile(context)) return;
        if (!context.mounted) return;
        final name = FirestoreService.displayName(d['contactName']?.toString());
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ChatScreen(
              chatId: FirestoreService.directChatId(myUid, otherUid),
              title: name,
              otherUid: otherUid,
              otherName: name,
              initialText:
                  'Hi, about your ${d['type'] == 'found' ? 'found' : 'lost'} item: ${d['title'] ?? ''}',
            ),
          ),
        );
      },
    );
  }

  Widget _ownerActions(BuildContext context, FirestoreService store, String id,
      bool resolved) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        TextButton(
          style: TextButton.styleFrom(
              foregroundColor: resolved ? AppColors.grey : Colors.green),
          onPressed: () async {
            try {
              await store.markLostFoundResolved(id, !resolved);
            } catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text('Failed: $e')));
              }
            }
          },
          child: Text(resolved ? 'Reopen' : 'Resolve'),
        ),
        IconButton(
          tooltip: 'Delete',
          icon: const Icon(Iconsax.trash, size: 18, color: Colors.red),
          onPressed: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                title: const Text('Delete post'),
                content: const Text('Remove this Lost & Found post?'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(c, false),
                      child: const Text('Cancel')),
                  ElevatedButton(
                    style:
                        ElevatedButton.styleFrom(backgroundColor: Colors.red),
                    onPressed: () => Navigator.pop(c, true),
                    child: const Text('Delete',
                        style: TextStyle(color: Colors.white)),
                  ),
                ],
              ),
            );
            if (ok != true) return;
            try {
              await store.deleteLostFound(id);
            } catch (e) {
              if (context.mounted) {
                ScaffoldMessenger.of(context)
                    .showSnackBar(SnackBar(content: Text('Failed: $e')));
              }
            }
          },
        ),
      ],
    );
  }

  Widget _emptyState(String type) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: (type == 'lost' ? lostColor : foundColor)
                  .withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(
                type == 'lost'
                    ? Icons.search_off_rounded
                    : Icons.inventory_2_outlined,
                size: 44,
                color: type == 'lost' ? lostColor : foundColor),
          ),
          const SizedBox(height: 16),
          Text(type == 'lost' ? 'No lost items' : 'No found items',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text)),
          const SizedBox(height: 6),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 50),
            child: Text('Tap Report to post an item for the campus to see.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppColors.grey)),
          ),
        ],
      ),
    );
  }
}
