import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax/iconsax.dart';
import 'app_user.dart';
import 'firestore_service.dart';
import 'app_theme.dart';
import 'chat_screen.dart';
import 'ui_helper.dart';
import 'rate_user_dialog.dart';
import 'report_dialog.dart';

class ServiceProviderScreen extends StatelessWidget {
  final String providerUid;
  const ServiceProviderScreen({super.key, required this.providerUid});

  @override
  Widget build(BuildContext context) {
    final store = FirestoreService();
    final myUid = FirebaseAuth.instance.currentUser!.uid;

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(title: const Text('Profile')),
      body: StreamBuilder<AppUser?>(
        stream: store.userStream(providerUid),
        builder: (context, snap) {
          // Spin only while waiting; a `null` value means the provider has no
          // profile doc, which must show "not found" rather than spin forever.
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          final p = snap.data;
          if (p == null) {
            return const Center(child: Text('Provider not found'));
          }
          // Respect the "Profile visible to logged-in users" privacy toggle.
          if (!p.profileVisible && providerUid != myUid) {
            return _privateView();
          }
          final name = FirestoreService.displayName(p.name);
          final online = p.isReallyOnline;

          return ListView(
            padding: EdgeInsets.zero,
            children: [
              // ================= HEADER =================
              Container(
                padding: const EdgeInsets.fromLTRB(24, 26, 24, 56),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                      colors: [AppColors.darkBlue, Color(0xFF12407A)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight),
                  borderRadius: BorderRadius.only(
                    bottomLeft: Radius.circular(36),
                    bottomRight: Radius.circular(36),
                  ),
                ),
                child: Column(
                  children: [
                    Stack(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: Colors.white.withValues(alpha: 0.35),
                                width: 2.5),
                          ),
                          child: CircleAvatar(
                            radius: 46,
                            backgroundColor: Colors.white24,
                            backgroundImage: p.profilePictureUrl.isNotEmpty
                                ? NetworkImage(p.profilePictureUrl)
                                : null,
                            child: p.profilePictureUrl.isEmpty
                                ? const Icon(Iconsax.user,
                                    size: 42, color: Colors.white)
                                : null,
                          ),
                        ),
                        Positioned(
                          right: 6,
                          bottom: 6,
                          child: Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              color: online
                                  ? AppColors.online
                                  : Colors.grey.shade400,
                              shape: BoxShape.circle,
                              border:
                                  Border.all(color: Colors.white, width: 2.5),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(name,
                        style: GoogleFonts.plusJakartaSans(
                            color: Colors.white,
                            fontSize: 22,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    Text(online ? 'Online now' : p.lastSeenText,
                        style: TextStyle(
                            fontSize: 12,
                            color: online
                                ? const Color(0xFF7EE0A3)
                                : Colors.white60)),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _headerChip(Iconsax.teacher,
                            p.faculty.isEmpty ? '-' : p.faculty),
                        const SizedBox(width: 8),
                        _headerChip(Iconsax.calendar,
                            'Year ${p.yearOfStudy.isEmpty ? '-' : p.yearOfStudy}'),
                      ],
                    ),
                  ],
                ),
              ),

              // ============ STATS CARD (overlaps header) ============
              Transform.translate(
                offset: const Offset(0, -32),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 24),
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.07),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      _stat(
                          '${p.rating.toStringAsFixed(1)} ★', 'Rating'),
                      _statDivider(),
                      _stat('${p.totalRatings}', 'Reviews'),
                      _statDivider(),
                      Expanded(
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _FavoriteButton(
                                    myUid: myUid,
                                    providerUid: providerUid,
                                    store: store),
                                if (myUid != providerUid)
                                  IconButton(
                                    tooltip: 'Rate this user',
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                    icon: const Icon(
                                        Icons.star_border_rounded,
                                        color: Colors.amber,
                                        size: 27),
                                    onPressed: () => showRatingDialog(
                                        context,
                                        targetUid: providerUid,
                                        targetName: name),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            const Text('Actions',
                                style: TextStyle(
                                    fontSize: 10.5, color: AppColors.grey)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // ================= BODY =================
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _sectionTitle('About'),
                    const SizedBox(height: 8),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Text(
                        p.bio.isEmpty
                            ? 'This user hasn\'t written a bio yet.'
                            : p.bio,
                        style: const TextStyle(
                            fontSize: 14,
                            height: 1.5,
                            color: AppColors.text),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        _sectionTitle('Reviews'),
                        const Spacer(),
                        GestureDetector(
                          onTap: () => showReportDialog(context,
                              targetUid: providerUid, targetName: name),
                          child: Row(
                            children: [
                              const Icon(Iconsax.flag,
                                  size: 13, color: Colors.red),
                              const SizedBox(width: 4),
                              Text('Report',
                                  style: GoogleFonts.plusJakartaSans(
                                      color: Colors.red,
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _reviewsList(store),
                  ],
                ),
              ),
            ],
          );
        },
      ),
      // Hide the chat button entirely when the profile is private.
      bottomNavigationBar: StreamBuilder<AppUser?>(
        stream: store.userStream(providerUid),
        builder: (context, snap) {
          final p = snap.data;
          final isPrivate =
              p != null && !p.profileVisible && providerUid != myUid;
          if (isPrivate) return const SizedBox.shrink();
          return SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 14),
              child: GradientButton(
                label: 'Chat with this user',
                icon: Iconsax.message,
                onPressed: () => _openChat(context, myUid),
              ),
            ),
          );
        },
      ),
    );
  }

  // Shown when a user has turned their profile visibility OFF.
  Widget _privateView() => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(22),
                decoration: BoxDecoration(
                  color: AppColors.accent.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Iconsax.lock_1,
                    size: 44, color: AppColors.accent),
              ),
              const SizedBox(height: 18),
              Text('This profile is private',
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: AppColors.text)),
              const SizedBox(height: 6),
              const Text(
                'This user has chosen to hide their profile from other users.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: AppColors.grey),
              ),
            ],
          ),
        ),
      );

  // ---------- small building blocks ----------
  Widget _headerChip(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: Colors.white70),
            const SizedBox(width: 6),
            Text(text,
                style: const TextStyle(color: Colors.white, fontSize: 12)),
          ],
        ),
      );

  Widget _stat(String value, String label) => Expanded(
        child: Column(
          children: [
            Text(value,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.darkBlue)),
            const SizedBox(height: 2),
            Text(label,
                style:
                    const TextStyle(fontSize: 10.5, color: AppColors.grey)),
          ],
        ),
      );

  Widget _statDivider() =>
      Container(width: 1, height: 34, color: Colors.grey.shade200);

  Widget _sectionTitle(String text) => Row(
        children: [
          Container(
            width: 4,
            height: 15,
            decoration: BoxDecoration(
              color: AppColors.accent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 8),
          Text(text,
              style: GoogleFonts.plusJakartaSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.text)),
        ],
      );

  Widget _reviewsList(FirestoreService store) {
    return StreamBuilder<QuerySnapshot>(
      stream: store.reviewsFor(providerUid),
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox.shrink();
        final docs = snap.data!.docs.toList();
        if (docs.isEmpty) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              children: const [
                Icon(Icons.star_border_rounded,
                    size: 30, color: Colors.amber),
                SizedBox(height: 6),
                Text('No reviews yet. Be the first to rate!',
                    style: TextStyle(color: AppColors.grey, fontSize: 13)),
              ],
            ),
          );
        }
        docs.sort((a, b) {
          final ta = (a.data() as Map)['createdAt'] as Timestamp?;
          final tb = (b.data() as Map)['createdAt'] as Timestamp?;
          return (tb?.millisecondsSinceEpoch ?? 0)
              .compareTo(ta?.millisecondsSinceEpoch ?? 0);
        });
        return Column(
          children: docs.take(10).map((d) {
            final m = d.data() as Map<String, dynamic>;
            final stars = ((m['rating'] ?? 0) as num).toDouble();
            final comment = (m['comment'] ?? '').toString();
            final reviewer =
                FirestoreService.displayName(m['reviewerName']?.toString());
            return Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 13,
                        backgroundColor:
                            AppColors.accent.withValues(alpha: 0.12),
                        child: Text(
                          reviewer.isNotEmpty
                              ? reviewer[0].toUpperCase()
                              : '?',
                          style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              color: AppColors.accent),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(reviewer,
                            style: GoogleFonts.plusJakartaSans(
                                fontWeight: FontWeight.w700,
                                fontSize: 13)),
                      ),
                      ...List.generate(
                          5,
                          (i) => Icon(
                              i < stars.round()
                                  ? Icons.star
                                  : Icons.star_border,
                              color: Colors.amber,
                              size: 14)),
                    ],
                  ),
                  if (comment.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(comment,
                        style: const TextStyle(
                            fontSize: 13,
                            height: 1.4,
                            color: AppColors.text)),
                  ],
                ],
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Future<void> _openChat(BuildContext context, String myUid) async {
    if (providerUid.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Provider information is missing.')));
      return;
    }
    if (!await requireCompleteProfile(context)) return;
    if (!context.mounted) return;

    final provider = await FirestoreService().getUser(providerUid);
    final providerName = provider != null
        ? FirestoreService.displayName(provider.name)
        : 'Provider';
    if (!context.mounted) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ChatScreen(
          chatId: FirestoreService.directChatId(myUid, providerUid),
          title: providerName,
          otherUid: providerUid,
          otherName: providerName,
        ),
      ),
    );
  }

}

class _FavoriteButton extends StatelessWidget {
  final String myUid;
  final String providerUid;
  final FirestoreService store;
  const _FavoriteButton(
      {required this.myUid, required this.providerUid, required this.store});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<DocumentSnapshot>(
      stream:
          FirebaseFirestore.instance.collection('users').doc(myUid).snapshots(),
      builder: (context, snap) {
        final favs = List<String>.from(
            (snap.data?.data() as Map<String, dynamic>?)?['favorites'] ?? []);
        final isFav = favs.contains(providerUid);
        return IconButton(
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(),
          icon: Icon(isFav ? Icons.favorite : Icons.favorite_border,
              color: Colors.red, size: 25),
          onPressed: () => store.toggleFavorite(providerUid, !isFav),
        );
      },
    );
  }
}
