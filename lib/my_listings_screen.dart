import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax/iconsax.dart';
import 'app_theme.dart';
import 'firestore_service.dart';
import 'product_detail_screen.dart';
import 'add_product_screen.dart';
import 'ui_helper.dart';
import 'app_bottom_bar.dart';

/// Manage the current user's own marketplace listings: mark sold/available,
/// delete, or open the full detail page.
class MyListingsScreen extends StatelessWidget {
  const MyListingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = FirestoreService();
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return Scaffold(
      bottomNavigationBar: const AppBottomBar(current: AppTab.none),
      backgroundColor: AppColors.bg,
      appBar: AppBar(title: const Text('My Listings')),
      body: StreamBuilder<QuerySnapshot>(
        stream: store.getMyProducts(uid),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final docs = snap.data?.docs.toList() ?? [];
          // Newest first (client-side sort avoids a composite index).
          docs.sort((a, b) {
            final ta = (a.data() as Map)['createdAt'] as Timestamp?;
            final tb = (b.data() as Map)['createdAt'] as Timestamp?;
            return (tb?.millisecondsSinceEpoch ?? 0)
                .compareTo(ta?.millisecondsSinceEpoch ?? 0);
          });
          if (docs.isEmpty) return _emptyState();

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 90),
            itemCount: docs.length,
            itemBuilder: (context, i) => _tile(context, store, docs[i].id,
                docs[i].data() as Map<String, dynamic>),
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.accent,
        foregroundColor: Colors.white,
        icon: const Icon(Iconsax.add),
        label: Text('Sell',
            style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w700, fontSize: 14.5)),
        onPressed: () async {
          if (!await requireCompleteProfile(context)) return;
          if (!context.mounted) return;
          Navigator.push(context,
              MaterialPageRoute(builder: (_) => const AddProductScreen()));
        },
      ),
    );
  }

  Widget _tile(BuildContext context, FirestoreService store, String id,
      Map<String, dynamic> d) {
    final img = (d['imageUrl'] ?? '').toString();
    final isSold = d['sold'] == true;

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
                builder: (_) => ProductDetailScreen(productId: id, data: d)),
          ),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 64,
                    height: 64,
                    child: img.isEmpty
                        ? Container(
                            color: AppColors.accent.withValues(alpha: 0.08),
                            child: const Icon(Iconsax.box,
                                color: AppColors.accent))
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
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(d['title'] ?? 'No Title',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                              fontWeight: FontWeight.w700, fontSize: 14.5)),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          Text('RM ${d['price'] ?? '0'}',
                              style: GoogleFonts.plusJakartaSans(
                                  color:
                                      isSold ? Colors.grey : AppColors.accent,
                                  decoration: isSold
                                      ? TextDecoration.lineThrough
                                      : null,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 14)),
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
                // mark sold / available
                IconButton(
                  tooltip: isSold ? 'Mark available' : 'Mark as sold',
                  icon: Icon(isSold ? Iconsax.refresh : Iconsax.tick_circle,
                      color: isSold ? Colors.green : Colors.orange, size: 22),
                  onPressed: () async {
                    try {
                      await store.markProductSold(id, !isSold);
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Failed: $e')));
                      }
                    }
                  },
                ),
                IconButton(
                  tooltip: 'Delete',
                  icon: const Icon(Iconsax.trash, color: Colors.red, size: 20),
                  onPressed: () => _confirmDelete(context, store, id),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context, FirestoreService store, String id) {
    showDialog(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete Listing'),
        content: const Text('Remove this item from the marketplace?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              await store.deleteProduct(id);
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
              color: AppColors.accent.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: const Icon(Iconsax.shopping_bag,
                size: 44, color: AppColors.accent),
          ),
          const SizedBox(height: 16),
          Text('No listings yet',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text)),
          const SizedBox(height: 6),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 50),
            child: Text('Tap Sell to post your first item to the marketplace.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppColors.grey)),
          ),
        ],
      ),
    );
  }
}
