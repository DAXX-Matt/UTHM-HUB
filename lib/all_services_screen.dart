import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax/iconsax.dart';
import 'app_theme.dart';
import 'app_user.dart';
import 'firestore_service.dart';
import 'service_provider_screen.dart';
import 'app_bottom_bar.dart';

class AllServicesScreen extends StatefulWidget {
  const AllServicesScreen({super.key});

  @override
  State<AllServicesScreen> createState() => _AllServicesScreenState();
}

class _AllServicesScreenState extends State<AllServicesScreen> {
  final _store = FirestoreService();
  final _search = TextEditingController();
  String _query = '';

  // a small palette so each card's icon tile feels alive
  static const _tileColors = [
    Color(0xFF1E88E5),
    Color(0xFF00897B),
    Color(0xFF8E24AA),
    Color(0xFFEF6C00),
    Color(0xFF3949AB),
    Color(0xFFD81B60),
  ];

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  // Pick a category-appropriate icon from keywords in the title/description.
  // Services have no explicit category field, so we infer it. Uses Material
  // Icons (always available) so the build never breaks on an icon name.
  IconData _iconForService(String title, String desc) {
    final t = '$title $desc'.toLowerCase();
    bool has(List<String> words) => words.any(t.contains);

    if (has(['laptop', 'computer', 'pc', 'repair', 'fix', 'install'])) {
      return Icons.laptop_mac;
    }
    if (has(['assignment', 'essay', 'report', 'thesis', 'write', 'typing'])) {
      return Icons.description_outlined;
    }
    if (has(['poster', 'design', 'logo', 'banner', 'graphic'])) {
      return Icons.brush_outlined;
    }
    if (has(['photo', 'photography', 'camera', 'shoot', 'video'])) {
      return Icons.camera_alt_outlined;
    }
    if (has(['tutor', 'teach', 'class', 'lesson', 'study', 'exam'])) {
      return Icons.school_outlined;
    }
    if (has(['food', 'cook', 'cake', 'meal', 'delivery', 'bake'])) {
      return Icons.restaurant_outlined;
    }
    if (has(['print', 'printing', 'binding', 'scan'])) {
      return Icons.print_outlined;
    }
    if (has(['hair', 'makeup', 'beauty', 'salon', 'nail'])) {
      return Icons.content_cut;
    }
    if (has(['phone', 'mobile', 'screen'])) {
      return Icons.phone_android;
    }
    if (has(['clean', 'laundry', 'wash'])) {
      return Icons.cleaning_services_outlined;
    }
    if (has(['code', 'app', 'website', 'program', 'develop'])) {
      return Icons.code;
    }
    return Icons.work_outline;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      bottomNavigationBar: const AppBottomBar(current: AppTab.none),
      backgroundColor: AppColors.bg,
      appBar: AppBar(title: const Text('Services')),
      body: Column(
        children: [
          // ---------- SEARCH ----------
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
            child: TextField(
              controller: _search,
              onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
              decoration: InputDecoration(
                hintText: 'Search services...',
                prefixIcon: const Padding(
                  padding: EdgeInsets.all(12),
                  child: ImageIcon(AssetImage('assets/images/search.png'),
                      size: 20),
                ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 0),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: _store.getServices(),
              builder: (context, snap) {
                if (snap.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                var docs = snap.data?.docs ?? [];
                if (_query.isNotEmpty) {
                  docs = docs.where((d) {
                    final m = d.data() as Map<String, dynamic>;
                    final t = (m['title'] ?? '').toString().toLowerCase();
                    final desc =
                        (m['description'] ?? '').toString().toLowerCase();
                    return t.contains(_query) || desc.contains(_query);
                  }).toList();
                }
                if (docs.isEmpty) return _emptyState();

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                  itemCount: docs.length,
                  itemBuilder: (context, i) {
                    final data = docs[i].data() as Map<String, dynamic>;
                    final providerUid = (data['providerUid'] ?? '').toString();
                    final color = _tileColors[i % _tileColors.length];
                    return _serviceCard(context, data, providerUid, color);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _serviceCard(BuildContext context, Map<String, dynamic> data,
      String providerUid, Color color) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ServiceProviderScreen(providerUid: providerUid),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ---------- icon tile ----------
                    Container(
                      height: 50,
                      width: 50,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            color.withValues(alpha: 0.20),
                            color.withValues(alpha: 0.08),
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(15),
                      ),
                      child: Icon(
                          _iconForService((data['title'] ?? '').toString(),
                              (data['description'] ?? '').toString()),
                          color: color,
                          size: 24),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            data['title'] ?? 'No Title',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w700,
                                color: AppColors.text),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            (data['description'] ?? '').toString().isEmpty
                                ? 'No description'
                                : data['description'],
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.grey,
                                height: 1.4),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      margin: const EdgeInsets.only(left: 8),
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: AppColors.bg,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.arrow_forward_ios,
                          size: 11, color: AppColors.grey),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Divider(height: 1, color: Colors.grey.shade100),
                const SizedBox(height: 10),

                // ---------- provider strip (live name, photo, rating) ----------
                StreamBuilder<AppUser?>(
                  stream: _store.userStream(providerUid),
                  builder: (context, userSnap) {
                    final u = userSnap.data;
                    final name = u != null
                        ? FirestoreService.displayName(u.name)
                        : FirestoreService.displayName(
                            data['providerName']?.toString());
                    final photo = u?.profilePictureUrl ?? '';
                    final rating = u?.rating ?? 0.0;
                    final online = u?.isReallyOnline ?? false;
                    return Row(
                      children: [
                        Stack(
                          children: [
                            CircleAvatar(
                              radius: 13,
                              backgroundColor:
                                  AppColors.accent.withValues(alpha: 0.12),
                              backgroundImage: photo.isNotEmpty
                                  ? CachedNetworkImageProvider(photo)
                                  : null,
                              child: photo.isEmpty
                                  ? const Icon(Iconsax.user,
                                      size: 13, color: AppColors.accent)
                                  : null,
                            ),
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Container(
                                width: 8,
                                height: 8,
                                decoration: BoxDecoration(
                                  color: online
                                      ? AppColors.online
                                      : Colors.grey.shade400,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: Colors.white, width: 1.5),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.text),
                          ),
                        ),
                        const Icon(Icons.star, color: Colors.amber, size: 14),
                        const SizedBox(width: 3),
                        Text(
                          rating.toStringAsFixed(1),
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: AppColors.text),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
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
            child: const Icon(Iconsax.briefcase,
                size: 44, color: AppColors.accent),
          ),
          const SizedBox(height: 16),
          Text('No services found',
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text)),
          const SizedBox(height: 6),
          const Text('Try a different keyword, or check back later.',
              style: TextStyle(fontSize: 13, color: AppColors.grey)),
        ],
      ),
    );
  }
}
