import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:iconsax/iconsax.dart';

/// Full-screen, pinch-to-zoom image viewer with a Hero transition.
/// Used for chat photos and product images. Tap anywhere (or the X) to close.
class PhotoViewScreen extends StatelessWidget {
  final String imageUrl;
  final String heroTag;
  const PhotoViewScreen({
    super.key,
    required this.imageUrl,
    required this.heroTag,
  });

  /// Convenience opener so callers don't repeat the MaterialPageRoute.
  static void open(BuildContext context, String imageUrl, {String? heroTag}) {
    if (imageUrl.isEmpty) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) =>
            PhotoViewScreen(imageUrl: imageUrl, heroTag: heroTag ?? imageUrl),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: GestureDetector(
        onTap: () => Navigator.pop(context),
        child: Center(
          child: Hero(
            tag: heroTag,
            child: InteractiveViewer(
              minScale: 0.8,
              maxScale: 4,
              child: CachedNetworkImage(
                imageUrl: imageUrl,
                fit: BoxFit.contain,
                placeholder: (c, u) => const Center(
                    child: CircularProgressIndicator(color: Colors.white)),
                errorWidget: (c, u, e) => const Icon(Iconsax.gallery_slash,
                    color: Colors.white54, size: 60),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
