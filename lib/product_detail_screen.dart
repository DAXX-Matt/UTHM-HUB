import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:iconsax/iconsax.dart';
import 'app_theme.dart';
import 'app_user.dart';
import 'chat_screen.dart';
import 'firestore_service.dart';
import 'photo_view_screen.dart';
import 'rate_user_dialog.dart';
import 'ui_helper.dart';

class ProductDetailScreen extends StatelessWidget {
  final String productId;
  final Map<String, dynamic> data;
  const ProductDetailScreen(
      {super.key, required this.productId, required this.data});

  @override
  Widget build(BuildContext context) {
    final myUid = FirebaseAuth.instance.currentUser!.uid;
    final store = FirestoreService();
    final img = (data['imageUrl'] ?? '').toString();
    // Gallery: prefer the imageUrls list, fall back to the single imageUrl
    // so older listings (single photo) still display correctly.
    final imgs = <String>[];
    final rawList = data['imageUrls'];
    if (rawList is List) {
      imgs.addAll(rawList.map((e) => e.toString()).where((s) => s.isNotEmpty));
    }
    if (imgs.isEmpty && img.isNotEmpty) imgs.add(img);
    final sellerUid = (data['sellerUid'] ?? '').toString();
    final isMine = sellerUid == myUid;
    final isSold = data['sold'] == true;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(title: const Text('Product Detail')),
      body: ListView(
        children: [
          _ProductGallery(
              images: imgs, heroPrefix: 'product_$productId', isSold: isSold),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                          color: AppColors.accent.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8)),
                      child: Text(data['category'] ?? 'Others',
                          style: const TextStyle(
                              color: AppColors.accent,
                              fontWeight: FontWeight.w600,
                              fontSize: 12)),
                    ),
                    if (isSold) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                            color: Colors.red.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(8)),
                        child: const Text('SOLD',
                            style: TextStyle(
                                color: Colors.red,
                                fontWeight: FontWeight.w800,
                                fontSize: 12)),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 12),
                Text(data['title'] ?? 'No Title',
                    style: const TextStyle(
                        fontSize: 22, fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text('RM ${data['price'] ?? '0'}',
                    style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                        color: AppColors.accent)),
                const SizedBox(height: 16),
                const Text('Description',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 6),
                Text((data['description'] ?? '').toString().isEmpty
                    ? 'No description.'
                    : data['description']),
                const SizedBox(height: 16),
                const Divider(),
                // Seller info: live name/rating/photo from users collection.
                StreamBuilder<AppUser?>(
                  stream: store.userStream(sellerUid),
                  builder: (context, snap) {
                    final sellerName = snap.data != null
                        ? FirestoreService.displayName(snap.data!.name)
                        : FirestoreService.displayName(
                            data['sellerName']?.toString());
                    final photo = snap.data?.profilePictureUrl ?? '';
                    final rating = snap.data?.rating ?? 0.0;
                    final totalRatings = snap.data?.totalRatings ?? 0;
                    return ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundImage:
                            photo.isNotEmpty ? NetworkImage(photo) : null,
                        child:
                            photo.isEmpty ? const Icon(Iconsax.user) : null,
                      ),
                      title: Text(sellerName,
                          style:
                              const TextStyle(fontWeight: FontWeight.w600)),
                      subtitle: Row(
                        children: [
                          const Icon(Icons.star,
                              color: Colors.amber, size: 14),
                          const SizedBox(width: 3),
                          Text(
                              '${rating.toStringAsFixed(1)} ($totalRatings reviews)',
                              style: const TextStyle(fontSize: 12)),
                        ],
                      ),
                      trailing: isMine
                          ? null
                          : TextButton.icon(
                              icon: const Icon(Icons.star_border_rounded,
                                  size: 18),
                              label: const Text('Rate'),
                              onPressed: () => showRatingDialog(context,
                                  targetUid: sellerUid,
                                  targetName: sellerName),
                            ),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: Padding(
        padding: const EdgeInsets.all(16),
        child: isMine
            ? Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                          backgroundColor:
                              isSold ? Colors.green : Colors.orange),
                      icon: Icon(
                          isSold ? Iconsax.refresh : Iconsax.tick_circle,
                          size: 18),
                      label: Text(isSold ? 'Mark Available' : 'Mark as Sold'),
                      onPressed: () => _toggleSold(context, !isSold),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red),
                      icon: const Icon(Iconsax.trash, size: 18),
                      label: const Text('Delete'),
                      onPressed: () => _confirmDelete(context),
                    ),
                  ),
                ],
              )
            : isSold
                ? ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.grey.shade400),
                    icon: const Icon(Iconsax.slash),
                    label: const Text('SOLD — No Longer Available'),
                    onPressed: null,
                  )
                : ElevatedButton.icon(
                    icon: const Icon(Iconsax.message),
                    label: const Text('Chat with Seller'),
                    onPressed: () =>
                        _chatWithSeller(context, myUid, sellerUid),
                  ),
      ),
    );
  }

  Future<void> _toggleSold(BuildContext context, bool sold) async {
    try {
      await FirestoreService().markProductSold(productId, sold);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(sold
                ? 'Marked as SOLD.'
                : 'Listing is available again.')));
        Navigator.pop(context); // back to marketplace (live data there)
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Failed: $e')));
      }
    }
  }

  Future<void> _chatWithSeller(
      BuildContext context, String myUid, String sellerUid) async {
    if (sellerUid.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Seller information is missing for this item.')));
      return;
    }
    if (!await requireCompleteProfile(context)) return;
    if (!context.mounted) return;

    final seller = await FirestoreService().getUser(sellerUid);
    final sellerName =
        seller != null ? FirestoreService.displayName(seller.name) : 'Seller';
    if (!context.mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          chatId: FirestoreService.directChatId(myUid, sellerUid),
          title: sellerName,
          otherUid: sellerUid,
          otherName: sellerName,
          initialText: "Hi, I'm interested in ${data['title'] ?? 'your item'}",
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context) {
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
              await FirestoreService().deleteProduct(productId);
              if (c.mounted) Navigator.pop(c);
              if (context.mounted) Navigator.pop(context);
            },
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }
}

/// Swipeable product photo gallery with page dots and tap-to-zoom.
/// Falls back to a placeholder box when there are no images.
class _ProductGallery extends StatefulWidget {
  final List<String> images;
  final String heroPrefix;
  final bool isSold;
  const _ProductGallery({
    required this.images,
    required this.heroPrefix,
    required this.isSold,
  });

  @override
  State<_ProductGallery> createState() => _ProductGalleryState();
}

class _ProductGalleryState extends State<_ProductGallery> {
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final imgs = widget.images;
    return Stack(
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: imgs.isEmpty
              ? Container(
                  color: Colors.grey.shade200,
                  child: const Icon(Iconsax.box, size: 80, color: Colors.grey))
              : PageView.builder(
                  controller: _controller,
                  itemCount: imgs.length,
                  onPageChanged: (i) => setState(() => _page = i),
                  itemBuilder: (context, i) {
                    final url = imgs[i];
                    final tag = '${widget.heroPrefix}_$i';
                    return GestureDetector(
                      onTap: () =>
                          PhotoViewScreen.open(context, url, heroTag: tag),
                      child: Hero(
                        tag: tag,
                        child: CachedNetworkImage(
                          imageUrl: url,
                          fit: BoxFit.cover,
                          placeholder: (c, u) =>
                              Container(color: Colors.grey.shade200),
                          errorWidget: (c, u, e) => Container(
                              color: Colors.grey.shade200,
                              child: const Icon(Iconsax.gallery_slash)),
                        ),
                      ),
                    );
                  },
                ),
        ),
        // page dots
        if (imgs.length > 1)
          Positioned(
            bottom: 12,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                imgs.length,
                (i) => AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: _page == i ? 18 : 7,
                  height: 7,
                  decoration: BoxDecoration(
                    color: _page == i ? Colors.white : Colors.white60,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
            ),
          ),
        // photo count badge
        if (imgs.length > 1)
          Positioned(
            top: 12,
            right: 12,
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.55),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text('${_page + 1}/${imgs.length}',
                  style: const TextStyle(color: Colors.white, fontSize: 12)),
            ),
          ),
        if (widget.isSold)
          Positioned.fill(
            child: Container(
              color: Colors.black.withValues(alpha: 0.45),
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 26, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.red,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text('SOLD',
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 4)),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
