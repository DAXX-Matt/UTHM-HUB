import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax/iconsax.dart';
import 'app_theme.dart';
import 'firestore_service.dart';
import 'add_product_screen.dart';
import 'product_detail_screen.dart';
import 'saved_items_screen.dart';
import 'responsive.dart';
import 'ui_helper.dart';
import 'app_bottom_bar.dart';

class MarketplaceScreen extends StatefulWidget {
  const MarketplaceScreen({super.key});
  @override
  State<MarketplaceScreen> createState() => _MarketplaceScreenState();
}

class _MarketplaceScreenState extends State<MarketplaceScreen> {
  final _store = FirestoreService();
  final _me = FirebaseAuth.instance.currentUser!.uid;
  final _search = TextEditingController();
  final categories = [
    'All',
    'Books',
    'Electronics',
    'Clothes',
    'Stationery',
    'Others'
  ];
  String _selected = 'All';
  String _query = '';
  String _sort = 'Newest';

  IconData _categoryIcon(String c) {
    switch (c) {
      case 'Books':
        return Iconsax.book;
      case 'Electronics':
        return Iconsax.cpu;
      case 'Clothes':
        return Iconsax.shopping_bag;
      case 'Stationery':
        return Iconsax.pen_tool;
      default:
        return Iconsax.box;
    }
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: const AppBottomBar(current: AppTab.none),
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Text('Marketplace'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Sort',
            icon: const Icon(Icons.sort),
            onSelected: (v) => setState(() => _sort = v),
            itemBuilder: (c) => const [
              PopupMenuItem(value: 'Newest', child: Text('Newest')),
              PopupMenuItem(
                  value: 'Price: Low to High',
                  child: Text('Price: Low to High')),
              PopupMenuItem(
                  value: 'Price: High to Low',
                  child: Text('Price: High to Low')),
            ],
          ),
          IconButton(
            tooltip: 'Saved items',
            icon: const Icon(Icons.bookmark_border),
            onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const SavedItemsScreen())),
          ),
        ],
      ),
      body: Column(
        children: [
          // ---------- SEARCH ----------
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: TextField(
              controller: _search,
              onChanged: (v) => setState(() => _query = v.toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Search items...',
                prefixIcon: const Padding(
                  padding: EdgeInsets.all(12),
                  child: ImageIcon(
                      AssetImage('assets/images/search.png'),
                      size: 20),
                ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(30),
                    borderSide: BorderSide.none),
              ),
            ),
          ),

          // ---------- CATEGORY CHIPS ----------
          SizedBox(
            height: 42,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              itemCount: categories.length,
              itemBuilder: (c, i) {
                final cat = categories[i];
                final selected = _selected == cat;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: GestureDetector(
                    onTap: () => setState(() => _selected = cat),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 9),
                      decoration: BoxDecoration(
                        color: selected ? AppColors.accent : Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                            color: selected
                                ? AppColors.accent
                                : AppColors.border),
                        boxShadow: selected
                            ? [
                                BoxShadow(
                                  color: AppColors.accent
                                      .withValues(alpha: 0.30),
                                  blurRadius: 8,
                                  offset: const Offset(0, 3),
                                ),
                              ]
                            : null,
                      ),
                      child: Text(
                        cat,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 13,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          color: selected ? Colors.white : AppColors.grey,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 4),

          // ---------- PRODUCT GRID ----------
          Expanded(
            // Outer stream = which products THIS user has bookmarked.
            child: StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(_me)
                  .snapshots(),
              builder: (context, userSnap) {
                final saved = Set<String>.from(
                    (userSnap.data?.data() as Map<String, dynamic>?)?[
                            'savedProducts'] ??
                        []);
                return StreamBuilder<QuerySnapshot>(
                  stream: _store.getProducts(),
                  builder: (context, snap) {
                    if (!snap.hasData) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final docs = snap.data!.docs.where((d) {
                      final m = d.data() as Map<String, dynamic>;
                      final catOk =
                          _selected == 'All' || m['category'] == _selected;
                      final qOk = _query.isEmpty ||
                          (m['title'] ?? '')
                              .toString()
                              .toLowerCase()
                              .contains(_query);
                      return catOk && qOk;
                    }).toList();

                    // Sorting (getProducts already returns newest first).
                    double priceOf(QueryDocumentSnapshot d) => double.tryParse(
                            ((d.data() as Map<String, dynamic>)['price'] ?? '')
                                .toString()
                                .replaceAll(RegExp(r'[^0-9.]'), '')) ??
                        0;
                    if (_sort == 'Price: Low to High') {
                      docs.sort((a, b) => priceOf(a).compareTo(priceOf(b)));
                    } else if (_sort == 'Price: High to Low') {
                      docs.sort((a, b) => priceOf(b).compareTo(priceOf(a)));
                    }

                    if (docs.isEmpty) return _emptyState();

                    return GridView.builder(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 90),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: responsiveColumns(context.screenWidth,
                            phone: 2, tablet: 3, desktop: 5),
                        crossAxisSpacing: 12,
                        mainAxisSpacing: 12,
                        childAspectRatio: 0.70,
                      ),
                      itemCount: docs.length,
                      itemBuilder: (context, i) => _card(
                          context,
                          docs[i].id,
                          docs[i].data() as Map<String, dynamic>,
                          saved.contains(docs[i].id)),
                    );
                  },
                );
              },
            ),
          ),
        ],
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

  Widget _card(BuildContext context, String id, Map<String, dynamic> d,
      bool isSaved) {
    final img = (d['imageUrl'] ?? '').toString();
    final isSold = d['sold'] == true;
    final category = (d['category'] ?? 'Others').toString();
    final sellerName =
        FirestoreService.displayName(d['sellerName']?.toString());

    return GestureDetector(
      onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) => ProductDetailScreen(productId: id, data: d))),
      child: Container(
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
            // ---------- image ----------
            ClipRRect(
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(18)),
              child: AspectRatio(
                aspectRatio: 1.15,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    img.isEmpty
                        ? Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  AppColors.accent.withValues(alpha: 0.10),
                                  AppColors.darkBlue.withValues(alpha: 0.06),
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                            child: Icon(_categoryIcon(category),
                                size: 38,
                                color:
                                    AppColors.accent.withValues(alpha: 0.45)),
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
                    // category tag
                    Positioned(
                      top: 8,
                      left: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.92),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          category,
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.darkBlue),
                        ),
                      ),
                    ),
                    if (isSold)
                      Container(
                        color: Colors.black.withValues(alpha: 0.45),
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 5),
                            decoration: BoxDecoration(
                              color: Colors.red,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text('SOLD',
                                style: GoogleFonts.plusJakartaSans(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 2,
                                    fontSize: 13)),
                          ),
                        ),
                      ),
                    // ---------- bookmark / save ----------
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Material(
                        color: Colors.white.withValues(alpha: 0.92),
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: () => _toggleSaved(context, id, isSaved),
                          child: Padding(
                            padding: const EdgeInsets.all(6),
                            child: Icon(
                              isSaved
                                  ? Icons.bookmark
                                  : Icons.bookmark_border,
                              size: 18,
                              color: AppColors.accent,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ---------- info ----------
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(11, 9, 11, 9),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(d['title'] ?? 'No Title',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.w700, fontSize: 13.5)),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'RM ${d['price'] ?? '0'}',
                            style: GoogleFonts.plusJakartaSans(
                              color: isSold
                                  ? Colors.grey
                                  : AppColors.accent,
                              decoration: isSold
                                  ? TextDecoration.lineThrough
                                  : null,
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                            ),
                          ),
                        ),
                        const Icon(Iconsax.user,
                            size: 10, color: AppColors.grey),
                        const SizedBox(width: 3),
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 56),
                          child: Text(
                            sellerName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 10, color: AppColors.grey),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _toggleSaved(
      BuildContext context, String id, bool isSaved) async {
    try {
      await _store.toggleSavedProduct(id, !isSaved);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        duration: const Duration(milliseconds: 900),
        content: Text(isSaved ? 'Removed from saved' : 'Saved to your items'),
      ));
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update saved items: $e')));
    }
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
          Text('Nothing here yet',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text)),
          const SizedBox(height: 6),
          const Text('Be the first to sell something!',
              style: TextStyle(fontSize: 13, color: AppColors.grey)),
        ],
      ),
    );
  }
}
