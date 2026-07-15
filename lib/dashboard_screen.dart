import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax/iconsax.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'app_user.dart';
import 'firestore_service.dart';
import 'app_theme.dart';
import 'profile_screen.dart';
import 'marketplace_screen.dart';
import 'transport_passenger_screen.dart';
import 'driver_screen.dart';
import 'my_services_screen.dart';
import 'all_services_screen.dart';
import 'chat_list_screen.dart';
import 'chat_screen.dart';
import 'lost_found_screen.dart';
import 'events_screen.dart';
import 'saved_items_screen.dart';
import 'responsive.dart';
import 'ui_helper.dart';

/// No-op handler so a missing header texture never throws.
void _ignoreImageError(Object error, StackTrace? stackTrace) {}

class _MenuItem {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final Widget screen;
  final String imageAsset; // custom PNG in assets/icons/ (optional)
  _MenuItem(this.title, this.subtitle, this.icon, this.color, this.screen,
      this.imageAsset);
}

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  Timer? _presenceTicker;
  Set<String> _blocked = {};
  StreamSubscription<Set<String>>? _blockSub;

  @override
  void initState() {
    super.initState();
    _presenceTicker = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
    // Keep the blocked list live so blocked people don't show in Online Now.
    _blockSub = FirestoreService().myBlockedUsers().listen((s) {
      if (mounted) setState(() => _blocked = s);
    });
  }

  @override
  void dispose() {
    _presenceTicker?.cancel();
    _blockSub?.cancel();
    super.dispose();
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 12) return 'Good Morning';
    if (h < 17) return 'Good Afternoon';
    return 'Good Evening';
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final store = FirestoreService();

    return Scaffold(
      backgroundColor: AppColors.bg,
      body: StreamBuilder<AppUser?>(
        stream: store.userStream(uid),
        builder: (context, snap) {
          final user = snap.data;

          final items = <_MenuItem>[
            _MenuItem(
                'Marketplace',
                'Buy & sell goods',
                Iconsax.shopping_bag,
                const Color(0xFF1E88E5),
                const MarketplaceScreen(),
                'assets/images/marketplace.png'),
            _MenuItem(
                'Services',
                'Find & offer help',
                Iconsax.people,
                const Color(0xFF00897B),
                const AllServicesScreen(),
                'assets/images/services.png'),
            _MenuItem(
                'Transport',
                'Book a ride',
                Iconsax.map,
                const Color(0xFFEF6C00),
                const TransportPassengerScreen(),
                'assets/images/transport.png'),
            _MenuItem(
                'Lost & Found',
                'Report or find items',
                Icons.travel_explore,
                const Color(0xFFD81B60),
                const LostFoundScreen(),
                'assets/images/lost_found.png'),
            _MenuItem(
                'Events',
                'Campus happenings',
                Icons.celebration,
                const Color(0xFF7B1FA2),
                const EventsScreen(),
                'assets/images/events.png'),
            if (user?.isDriver ?? false)
              _MenuItem(
                  'Driver Hub',
                  'Accept rides',
                  Iconsax.driving,
                  const Color(0xFF8E24AA),
                  const DriverScreen(),
                  'assets/images/driver_hub.png'),
            if (user?.isProvider ?? false)
              _MenuItem(
                  'My Services',
                  'Manage services',
                  Iconsax.document,
                  const Color(0xFF3949AB),
                  MyServicesScreen(),
                  'assets/images/my_services.png'),
          ];

          return ListView(
            padding: EdgeInsets.zero,
            children: [
              _header(context, uid, user),
              const SizedBox(height: 20),
              _onlineNowSection(context, uid),
              const SizedBox(height: 8),
              _quickStats(context, uid),
              const SizedBox(height: 8),
              _sectionTitle('Explore'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: items.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: responsiveColumns(context.screenWidth,
                        phone: 2, tablet: 3, desktop: 4),
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                    childAspectRatio: 1.05,
                  ),
                  itemBuilder: (context, i) => _gridCard(context, items[i]),
                ),
              ),
              const SizedBox(height: 28),
            ],
          );
        },
      ),
    );
  }

  // ============================ HEADER ============================
  Widget _header(BuildContext context, String uid, AppUser? user) {
    final name = (user?.name.isNotEmpty ?? false) ? user!.name : 'Student';
    final photo = user?.profilePictureUrl ?? '';
    final online = user?.isReallyOnline ?? false;
    final dateText = DateFormat('EEEE, d MMMM').format(DateTime.now());

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 50, 20, 26),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
            colors: [AppColors.darkBlue, Color(0xFF12407A)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight),
        borderRadius: const BorderRadius.only(
            bottomLeft: Radius.circular(30), bottomRight: Radius.circular(30)),
        // Faint texture over the gradient. Safe to leave the file absent —
        // onError just skips it and the plain gradient shows.
        image: const DecorationImage(
          image: AssetImage('assets/images/bg_header.png'),
          fit: BoxFit.cover,
          opacity: 0.18,
          onError: _ignoreImageError,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: const [
                    BoxShadow(
                        color: Colors.black26,
                        blurRadius: 8,
                        offset: Offset(0, 3)),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Image.asset(
                    'assets/images/logo.png',
                    height: 36,
                    width: 36,
                    fit: BoxFit.cover,
                    errorBuilder: (c, e, s) => const Icon(Iconsax.bag_2,
                        color: AppColors.darkBlue, size: 30),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              RichText(
                text: TextSpan(children: [
                  TextSpan(
                      text: 'UTHM ',
                      style: GoogleFonts.bebasNeue(
                          color: Colors.white, fontSize: 30, letterSpacing: 2)),
                  TextSpan(
                      text: 'HUB',
                      style: GoogleFonts.bebasNeue(
                          color: const Color(0xFF4FC3F7),
                          fontSize: 30,
                          letterSpacing: 2)),
                ]),
              ),
              const Spacer(),
              _chatIconWithBadge(context, uid),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Stack(
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                          color: Colors.white.withValues(alpha: 0.35),
                          width: 2),
                    ),
                    child: CircleAvatar(
                      radius: 26,
                      backgroundColor: Colors.white24,
                      backgroundImage:
                          photo.isNotEmpty ? NetworkImage(photo) : null,
                      child: photo.isEmpty
                          ? const Icon(Iconsax.user, color: Colors.white)
                          : null,
                    ),
                  ),
                  Positioned(
                    right: 2,
                    bottom: 2,
                    child: Container(
                      width: 14,
                      height: 14,
                      decoration: BoxDecoration(
                        color: online ? AppColors.online : Colors.grey,
                        shape: BoxShape.circle,
                        border: Border.all(color: AppColors.darkBlue, width: 2),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${_greeting()},',
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 13)),
                    Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                            color: Colors.white,
                            fontSize: 19,
                            fontWeight: FontWeight.w700)),
                    Text(dateText,
                        style: const TextStyle(
                            color: Colors.white54, fontSize: 11)),
                  ],
                ),
              ),
              Material(
                color: Colors.white.withValues(alpha: 0.12),
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const ProfileScreen())),
                  child: Padding(
                    padding: const EdgeInsets.all(10),
                    child: Image.asset('assets/images/user.png',
                        height: 22,
                        width: 22,
                        color: Colors.white,
                        errorBuilder: (c, e, st) => const Icon(Iconsax.user,
                            color: Colors.white, size: 22)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ========================= QUICK STATS =========================
  Widget _quickStats(BuildContext context, String uid) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
      child: Row(
        children: [
          Expanded(
            child: StreamBuilder<DocumentSnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('users')
                  .doc(uid)
                  .snapshots(),
              builder: (context, snap) {
                final saved = ((snap.data?.data()
                            as Map<String, dynamic>?)?['savedProducts']
                        as List?)
                    ?.length ??
                    0;
                return _statChip(
                  icon: Icons.bookmark,
                  color: const Color(0xFF1E88E5),
                  value: '$saved',
                  label: 'Saved items',
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const SavedItemsScreen())),
                );
              },
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance
                  .collection('events')
                  .where('interestedUsers', arrayContains: uid)
                  .snapshots(),
              builder: (context, snap) {
                final count = snap.data?.docs.length ?? 0;
                return _statChip(
                  icon: Icons.star_rounded,
                  color: const Color(0xFF7B1FA2),
                  value: '$count',
                  label: 'Interested events',
                  onTap: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const EventsScreen())),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _statChip({
    required IconData icon,
    required Color color,
    required String value,
    required String label,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(value,
                        style: GoogleFonts.plusJakartaSans(
                            fontSize: 18, fontWeight: FontWeight.w800)),
                    Text(label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: 11, color: AppColors.grey)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ========================= ONLINE NOW ==========================
  Widget _onlineNowSection(BuildContext context, String myUid) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .where('isOnline', isEqualTo: true)
          .limit(15)
          .snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox.shrink();

        // exclude myself + respect privacy + only FRESH heartbeats (< 5 min)
        final users = snap.data!.docs
            .map((d) => d.data() as Map<String, dynamic>)
            .where((m) {
          if ((m['uid'] ?? '') == myUid) return false;
          if (_blocked.contains(m['uid'])) return false;
          final privacy = Map<String, dynamic>.from(m['privacy'] ?? {});
          if (privacy['showOnline'] == false) return false;
          final ts = m['lastSeen'] as Timestamp?;
          if (ts == null) return false;
          return DateTime.now().difference(ts.toDate()).inMinutes < 5;
        }).toList();

        if (users.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle('Online Now'),
            SizedBox(
              height: 92,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: users.length,
                itemBuilder: (context, i) {
                  final m = users[i];
                  final otherUid = (m['uid'] ?? '').toString();
                  final name =
                      FirestoreService.displayName(m['name']?.toString());
                  final photo = (m['profilePictureUrl'] ?? '').toString();

                  return GestureDetector(
                    onTap: () async {
                      if (otherUid.isEmpty) return;
                      if (!await requireCompleteProfile(context)) return;
                      if (!context.mounted) return;
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ChatScreen(
                            chatId:
                                FirestoreService.directChatId(myUid, otherUid),
                            title: name,
                            otherUid: otherUid,
                            otherName: name,
                          ),
                        ),
                      );
                    },
                    child: Container(
                      width: 66,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      child: Column(
                        children: [
                          Stack(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(2),
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                      color: AppColors.online, width: 2),
                                ),
                                child: CircleAvatar(
                                  radius: 26,
                                  backgroundColor:
                                      AppColors.accent.withValues(alpha: 0.12),
                                  backgroundImage: photo.isNotEmpty
                                      ? NetworkImage(photo)
                                      : null,
                                  child: photo.isEmpty
                                      ? const Icon(Iconsax.user,
                                          color: AppColors.accent, size: 22)
                                      : null,
                                ),
                              ),
                              Positioned(
                                right: 2,
                                bottom: 2,
                                child: Container(
                                  width: 13,
                                  height: 13,
                                  decoration: BoxDecoration(
                                    color: AppColors.online,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                        color: Colors.white, width: 2),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Text(name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.text)),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 8),
          ],
        );
      },
    );
  }

  // ======================= SECTION TITLE =========================
  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 16,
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
        ),
      );

  // ======================= CHAT ICON BADGE =======================
  Widget _chatIconWithBadge(BuildContext context, String uid) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirestoreService().myChats(uid),
      builder: (context, snap) {
        int unread = 0;
        if (snap.hasData) {
          for (final d in snap.data!.docs) {
            final m = d.data() as Map<String, dynamic>;
            final uc = Map<String, dynamic>.from(m['unreadCount'] ?? {});
            unread += ((uc[uid] ?? 0) as num).toInt();
          }
        }
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Material(
              color: Colors.white.withValues(alpha: 0.12),
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const ChatListScreen())),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Image.asset('assets/images/chat.png',
                      height: 22,
                      width: 22,
                      color: Colors.white,
                      errorBuilder: (c, e, st) => const Icon(Iconsax.message,
                          color: Colors.white, size: 22)),
                ),
              ),
            ),
            if (unread > 0)
              Positioned(
                right: 0,
                top: 0,
                child: Container(
                  padding: const EdgeInsets.all(4),
                  constraints:
                      const BoxConstraints(minWidth: 18, minHeight: 18),
                  decoration: const BoxDecoration(
                      color: Colors.red, shape: BoxShape.circle),
                  child: Text(unread > 9 ? '9+' : '$unread',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold)),
                ),
              ),
          ],
        );
      },
    );
  }

  // ========================== MENU CARD ==========================
  Widget _gridCard(BuildContext context, _MenuItem item) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(22),
      elevation: 0,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => Navigator.push(
            context, MaterialPageRoute(builder: (_) => item.screen)),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppColors.border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.03),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    height: 52,
                    width: 52,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          item.color.withValues(alpha: 0.18),
                          item.color.withValues(alpha: 0.08),
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(10),
                      child: Image.asset(
                        item.imageAsset,
                        fit: BoxFit.contain,
                        color: item.color, // tint glyph hitam ke warna kartu
                        errorBuilder: (c, e, st) =>
                            Icon(item.icon, color: item.color, size: 26),
                      ),
                    ),
                  ),
                  Icon(Icons.arrow_forward_ios,
                      size: 13, color: Colors.grey.shade400),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.title,
                      style: GoogleFonts.plusJakartaSans(
                          fontSize: 15.5, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 2),
                  Text(item.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: AppColors.grey, fontSize: 11.5)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
