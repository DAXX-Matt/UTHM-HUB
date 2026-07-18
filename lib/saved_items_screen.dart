import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax/iconsax.dart';
import 'app_theme.dart';
import 'firestore_service.dart';
import 'product_detail_screen.dart';
import 'app_bottom_bar.dart';

/// Lists the products the current user has bookmarked from the Marketplace.
/// Reads the `savedProducts` array on the user document, then streams each
/// product live so price / SOLD status stay accurate and deleted items drop.
class SavedItemsScreen extends StatelessWidget {
  const SavedItemsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final myUid = FirebaseAuth.instance.currentUser!.uid;
    final store = FirestoreService();

    return Scaffold(
      bottomNavigationBar: const AppBottomBar(current: AppTab.saved),
      backgroundColor: AppColors.bg,
      appBar: AppBar(title: const Text('Saved Items')),
      body: StreamBuilder<DocumentSnapshot>(
        stream: FirebaseFirestore.instance
            .collection('users')
            .doc(myUid)
            .snapshots(),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snap.data!.data() as Map<String, dynamic>? ?? {};
          final saved = List<String>.from(data['savedProducts'] ?? []);
          if (saved.isEmpty) return _emptyState();

          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: saved.length,
            itemBuilder: (context, i) {
              final id = saved[i];
              return StreamBuilder<DocumentSnapshot>(
                stream: store.productStream(id),
                builder: (context, pSnap) {
                  // Still loading, or the product was deleted by its seller:
                  // hide the row rather than showing a broken card.
                  if (!pSnap.hasData || !pSnap.data!.exists) {
                    return const SizedBox.shrink();
                  }
                  final d = pSnap.data!.data() as Map<String, dynamic>;
                  return _SavedTile(store: store, id: id, data: d);
                },
              );
            },
          );
        },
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
              color: AppColors.accent.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.bookmark_border,
                size: 48, color: AppColors.accent),
          ),
          const SizedBox(height: 16),
          const Text('No saved items yet',
              style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text)),
          const SizedBox(height: 6),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              'Tap the bookmark on any item in the Marketplace to save it here.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppColors.grey),
            ),
          ),
        ],
      ),
    );
  }
}

class _SavedTile extends StatelessWidget {
  final FirestoreService store;
  final String id;
  final Map<String, dynamic> data;
  const _SavedTile(
      {required this.store, required this.id, required this.data});

  @override
  Widget build(BuildContext context) {
    final img = (data['imageUrl'] ?? '').toString();
    final isSold = data['sold'] == true;
    final title = (data['title'] ?? 'No Title').toString();
    final category = (data['category'] ?? 'Others').toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => ProductDetailScreen(productId: id, data: data)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                // ---------- thumbnail ----------
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 64,
                    height: 64,
                    child: img.isEmpty
                        ? Container(
                            color: AppColors.accent.withValues(alpha: 0.08),
                            child: const Icon(Iconsax.box,
                                color: AppColors.accent),
                          )
                        : CachedNetworkImage(
                            imageUrl: img,
                            fit: BoxFit.cover,
                            placeholder: (c, u) =>
                                Container(color: Colors.grey.shade100),
                            errorWidget: (c, u, e) => Container(
                                color: Colors.grey.shade100,
                                child: const Icon(Iconsax.gallery_slash,
                                    color: AppColors.grey)),
                          ),
                  ),
                ),
                const SizedBox(width: 12),
                // ---------- title / price ----------
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w700, fontSize: 14.5)),
                      const SizedBox(height: 2),
                      Text(category,
                          style: const TextStyle(
                              fontSize: 11.5, color: AppColors.grey)),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          Text('RM ${data['price'] ?? '0'}',
                              style: GoogleFonts.plusJakartaSans(
                                  color:
                                      isSold ? Colors.grey : AppColors.accent,
                                  decoration: isSold
                                      ? TextDecoration.lineThrough
                                      : null,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14.5)),
                          if (isSold) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.red.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text('SOLD',
                                  style: TextStyle(
                                      color: Colors.red,
                                      fontWeight: FontWeight.w800,
                                      fontSize: 10)),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                // ---------- remove bookmark ----------
                IconButton(
                  tooltip: 'Remove from saved',
                  icon: const Icon(Icons.bookmark, color: AppColors.accent),
                  onPressed: () async {
                    await store.toggleSavedProduct(id, false);
                    if (!context.mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      duration: Duration(milliseconds: 900),
                      content: Text('Removed from saved'),
                    ));
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
