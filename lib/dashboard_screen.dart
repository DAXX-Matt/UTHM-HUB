import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax/iconsax.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'app_user.dart';
import 'firestore_service.dart';
import 'auth_service.dart';
import 'app_theme.dart';
import 'app_wordmark.dart';
import 'app_bottom_bar.dart';
import 'profile_screen.dart';
import 'marketplace_screen.dart';
import 'transport_passenger_screen.dart';
import 'driver_screen.dart';
import 'my_services_screen.dart';
import 'all_services_screen.dart';
import 'chat_screen.dart';
import 'lost_found_screen.dart';
import 'events_screen.dart';
import 'saved_items_screen.dart';
import 'my_listings_screen.dart';
import 'settings_screen.dart';
import 'add_event_screen.dart';
import 'ui_helper.dart';

class AppIcons {
  static const market = 'assets/images/marketplace.png';
  static const services = 'assets/images/services.png';
  static const transport = 'assets/images/transport.png';
  static const lostFound = 'assets/images/search.png';
  static const events = 'assets/images/icon_events.png'; // add this file
  static const driver = 'assets/images/driver_hub.png';
  static const myServices = 'assets/images/my_services.png';

  static const settings = 'assets/images/icons8-settings-100.png';
  static const logout = 'assets/images/icons8-log-out-100.png';

  static const logo = 'assets/images/logo.png';
}
// Bottom-bar and create-sheet icons live in app_bottom_bar.dart (BarIcons).

class _MenuItem {
  final String title;
  final String asset;
  final IconData fallback;
  final Widget screen;
  const _MenuItem(this.title, this.asset, this.fallback, this.screen);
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
    if (h < 12) return 'Good morning';
    if (h < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final store = FirestoreService();

    return Scaffold(
      backgroundColor: BrandColors.pageBg,
      extendBody: true,
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: appPostButton(context),
      bottomNavigationBar:
          const AppBottomBar(current: AppTab.home, withCenterButton: true),
      body: StreamBuilder<AppUser?>(
        stream: store.userStream(uid),
        builder: (context, snap) {
          final user = snap.data;

          final items = <_MenuItem>[
            const _MenuItem('Market', AppIcons.market, Iconsax.shopping_bag,
                MarketplaceScreen()),
            const _MenuItem('Services', AppIcons.services, Iconsax.people,
                AllServicesScreen()),
            const _MenuItem('Transport', AppIcons.transport, Iconsax.map,
                TransportPassengerScreen()),
            const _MenuItem('Lost & Found', AppIcons.lostFound,
                Icons.travel_explore, LostFoundScreen()),
            const _MenuItem(
                'Events', AppIcons.events, Icons.celebration, EventsScreen()),
            if (user?.isDriver ?? false)
              const _MenuItem('Driver Hub', AppIcons.driver, Iconsax.driving,
                  DriverScreen()),
            if (user?.isProvider ?? false)
              _MenuItem('My Services', AppIcons.myServices, Iconsax.document,
                  MyServicesScreen()),
          ];

          return CustomScrollView(
            // Header and the overlapping card live in ONE sliver so the card
            // always paints above the header and scrolling stays smooth.
            slivers: [
              SliverToBoxAdapter(
                child: Column(
                  children: [
                    _header(context, user),
                    Transform.translate(
                      offset: const Offset(0, -30),
                      child: Column(
                        children: [
                          _identityCard(context, uid, user),
                          const SizedBox(height: 14),
                          _eventBanner(context, store),
                          const SizedBox(height: 14),
                          _menuCard(context, items),
                          const SizedBox(height: 14),
                          _onlineNowCard(context, uid),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              // Clears the bottom bar + floating button.
              const SliverToBoxAdapter(child: SizedBox(height: 96)),
            ],
          );
        },
      ),
    );
  }

  // ============================ HEADER ============================
  Widget _header(BuildContext context, AppUser? user) {
    final name = (user?.name.isNotEmpty ?? false) ? user!.name : 'Student';

    return ClipRect(
      child: Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          // Three-stop grade: deep navy in the top-left lifting to bright
          // blue in the bottom-right, so it reads richer than a flat blend.
          gradient: LinearGradient(
            colors: [
              BrandColors.headerTop,
              BrandColors.headerMid,
              BrandColors.headerBottom,
            ],
            stops: [0.0, 0.55, 1.0],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        // The watermark and the padded content are both non-positioned, so
        // the Stack takes the height of the taller one (the content) and
        // `alignment: center` centres the watermark against the FULL header.
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            // Soft translucent circles, echoing the welcome screen artwork.
            Positioned(
              left: -46,
              bottom: -58,
              child: _softCircle(132),
            ),
            Positioned(
              right: -28,
              top: -46,
              child: _softCircle(112),
            ),
            // Soft halo so the logo stays readable against the deep navy.
            Container(
              width: 230,
              height: 230,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    Colors.white.withValues(alpha: 0.16),
                    Colors.white.withValues(alpha: 0.0),
                  ],
                  stops: const [0.35, 1.0],
                ),
              ),
            ),
            // Real logo watermark, centred behind the content.
            // No colour filter here — tinting would flatten it into a plain
            // white silhouette and lose the crest artwork.
            Opacity(
              opacity: 0.32,
              child: Image.asset(
                AppIcons.logo,
                width: 160,
                height: 160,
                fit: BoxFit.contain,
                errorBuilder: (c, e, s) => const SizedBox.shrink(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 50, 14, 50),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: AppWordmark(
                              onDark: true, size: 21, logoAsset: AppIcons.logo),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _headerIcon(
                        asset: AppIcons.settings,
                        fallback: Iconsax.setting_2,
                        tooltip: 'Settings',
                        onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                                builder: (_) => const SettingsScreen())),
                      ),
                      const SizedBox(width: 10),
                      _headerIcon(
                        asset: AppIcons.logout,
                        fallback: Iconsax.logout,
                        tooltip: 'Log out',
                        onTap: () => _confirmLogout(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '${_greeting().toUpperCase()},',
                    style: GoogleFonts.poppins(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 11,
                        letterSpacing: 0.6),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    name.toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.poppins(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        letterSpacing: 0.4),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Translucent decorative circle used behind the header content.
  Widget _softCircle(double size) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.13),
          shape: BoxShape.circle,
        ),
      );

  /// Bare white header icon — no circular background.
  Widget _headerIcon({
    required String asset,
    required IconData fallback,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkResponse(
        onTap: onTap,
        radius: 24,
        child: Padding(
          // Padding keeps the tap target comfortable without drawing a shape.
          padding: const EdgeInsets.all(6),
          child: SizedBox(
            width: 22,
            height: 22,
            child: Image.asset(
              asset,
              color: Colors.white,
              fit: BoxFit.contain,
              errorBuilder: (c, e, s) =>
                  Icon(fallback, color: Colors.white, size: 22),
            ),
          ),
        ),
      ),
    );
  }

  // ========================= IDENTITY CARD =======================
  Widget _identityCard(BuildContext context, String uid, AppUser? user) {
    final name = (user?.name.isNotEmpty ?? false) ? user!.name : 'Student';
    final detail = [
      if ((user?.faculty ?? '').isNotEmpty) user!.faculty,
      if ((user?.yearOfStudy ?? '').isNotEmpty) 'Year ${user!.yearOfStudy}',
    ].join('  ·  ');

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Material(
        elevation: 4,
        borderRadius: BorderRadius.circular(16),
        shadowColor: Colors.black.withValues(alpha: 0.14),
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            // --- coloured strip (BCA's account strip) ---
            InkWell(
              onTap: () => Navigator.push(context,
                  MaterialPageRoute(builder: (_) => const ProfileScreen())),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [BrandColors.cyan, BrandColors.teal],
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                  ),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: Colors.white.withValues(alpha: 0.30),
                      backgroundImage:
                          (user?.profilePictureUrl ?? '').isNotEmpty
                              ? NetworkImage(user!.profilePictureUrl)
                              : null,
                      child: (user?.profilePictureUrl ?? '').isEmpty
                          ? const Icon(Iconsax.user,
                              color: Colors.white, size: 20)
                          : null,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.poppins(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w600),
                          ),
                          if (detail.isNotEmpty)
                            Text(
                              detail,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.90),
                                  fontSize: 11),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    _ratingPill(user?.rating ?? 0, user?.totalRatings ?? 0),
                    const Icon(Icons.chevron_right,
                        color: Colors.white, size: 20),
                  ],
                ),
              ),
            ),
            // --- white stats section ---
            Container(
              color: Colors.white,
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
              child: Column(
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text('Your activity',
                        style: TextStyle(
                            fontSize: 11.5, color: BrandColors.inkMuted)),
                  ),
                  const SizedBox(height: 8),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _savedStat(context, uid),
                        const VerticalDivider(
                            width: 1, color: BrandColors.hairline),
                        _eventsStat(context, uid),
                        const VerticalDivider(
                            width: 1, color: BrandColors.hairline),
                        _listingsStat(context, uid),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Divider(height: 1, color: BrandColors.hairline),
                  InkWell(
                    onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const MyListingsScreen())),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      child: Row(
                        children: [
                          const Icon(Icons.receipt_long_rounded,
                              size: 17, color: BrandColors.blueDark),
                          const SizedBox(width: 8),
                          Text('My listings & history',
                              style: GoogleFonts.poppins(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w500,
                                  color: BrandColors.blueDark)),
                          const Spacer(),
                          const Icon(Icons.chevron_right,
                              size: 18, color: BrandColors.inkMuted),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ratingPill(double rating, int total) => Container(
        margin: const EdgeInsets.only(right: 2),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.star_rounded, size: 12, color: Colors.white),
            const SizedBox(width: 2),
            Text(total == 0 ? 'New' : rating.toStringAsFixed(1),
                style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white)),
          ],
        ),
      );

  Widget _statCell(String value, String label, VoidCallback onTap) => Expanded(
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(value,
                    style: GoogleFonts.poppins(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: BrandColors.ink)),
                const SizedBox(height: 1),
                Text(label,
                    style: const TextStyle(
                        fontSize: 10.5, color: BrandColors.inkMuted)),
              ],
            ),
          ),
        ),
      );

  Widget _savedStat(BuildContext context, String uid) {
    return StreamBuilder<DocumentSnapshot>(
      stream:
          FirebaseFirestore.instance.collection('users').doc(uid).snapshots(),
      builder: (context, snap) {
        final saved = ((snap.data?.data()
                    as Map<String, dynamic>?)?['savedProducts'] as List?)
                ?.length ??
            0;
        return _statCell(
          '$saved',
          'Saved',
          () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const SavedItemsScreen())),
        );
      },
    );
  }

  Widget _eventsStat(BuildContext context, String uid) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('events')
          .where('interestedUsers', arrayContains: uid)
          .snapshots(),
      builder: (context, snap) {
        final count = snap.data?.docs.length ?? 0;
        return _statCell(
          '$count',
          'Events',
          () => Navigator.push(
              context, MaterialPageRoute(builder: (_) => const EventsScreen())),
        );
      },
    );
  }

  Widget _listingsStat(BuildContext context, String uid) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('products')
          .where('sellerUid', isEqualTo: uid)
          .snapshots(),
      builder: (context, snap) {
        final count = snap.data?.docs.length ?? 0;
        return _statCell(
          '$count',
          'Listings',
          () => Navigator.push(context,
              MaterialPageRoute(builder: (_) => const MyListingsScreen())),
        );
      },
    );
  }

  // ======================== EVENT BANNER =========================
  /// Shows the next upcoming campus event. Tapping opens Events.
  /// When there are none, it becomes a "create an event" call to action.
  Widget _eventBanner(BuildContext context, FirestoreService store) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: StreamBuilder<QuerySnapshot>(
        stream: store.getEvents(),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return _bannerShell(
              onTap: null,
              child: const SizedBox(
                height: 46,
                child: Center(
                  child: SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              ),
            );
          }

          final now = DateTime.now();
          QueryDocumentSnapshot? next;
          for (final d
              in (snap.data?.docs ?? const <QueryDocumentSnapshot>[])) {
            final m = d.data() as Map<String, dynamic>;
            final dt = (m['date'] as Timestamp?)?.toDate();
            if (dt != null && dt.isAfter(now)) {
              next = d;
              break; // getEvents() is already sorted by date ascending
            }
          }

          final upcoming = next;
          if (upcoming == null) {
            return _bannerShell(
              onTap: () async {
                if (!await requireCompleteProfile(context)) return;
                if (!context.mounted) return;
                Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const AddEventScreen()));
              },
              child: Row(
                children: [
                  _bannerDateChip(null),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('No upcoming events',
                            style: GoogleFonts.poppins(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: BrandColors.ink)),
                        const SizedBox(height: 2),
                        const Text('Tap to create one for the campus',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: 11.5, color: BrandColors.inkMuted)),
                      ],
                    ),
                  ),
                  const Icon(Icons.add_circle_outline,
                      size: 20, color: BrandColors.blueDark),
                ],
              ),
            );
          }

          final m = upcoming.data() as Map<String, dynamic>;
          final title = (m['title'] ?? 'Campus event').toString();
          final location = (m['location'] ?? '').toString();
          final organizer = (m['organizerName'] ?? '').toString();
          final date = (m['date'] as Timestamp?)?.toDate();
          final subtitle = [
            if (date != null) DateFormat('EEE, d MMM · h:mm a').format(date),
            if (location.isNotEmpty) location,
          ].join('  ·  ');

          return _bannerShell(
            onTap: () => Navigator.push(context,
                MaterialPageRoute(builder: (_) => const EventsScreen())),
            child: Row(
              children: [
                _bannerDateChip(date),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: BrandColors.orange,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text('EVENT',
                                style: GoogleFonts.poppins(
                                    fontSize: 8,
                                    fontWeight: FontWeight.w600,
                                    color: BrandColors.orangeInk)),
                          ),
                          if (organizer.isNotEmpty) ...[
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text('by $organizer',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 10,
                                      color: BrandColors.inkMuted)),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: BrandColors.ink)),
                      if (subtitle.isNotEmpty) ...[
                        const SizedBox(height: 1),
                        Text(subtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 11, color: BrandColors.inkMuted)),
                      ],
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right,
                    size: 20, color: BrandColors.inkMuted),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _bannerShell({required Widget child, VoidCallback? onTap}) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.10),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          child: child,
        ),
      ),
    );
  }

  Widget _bannerDateChip(DateTime? date) {
    return Container(
      width: 44,
      height: 46,
      decoration: BoxDecoration(
        color: BrandColors.tileBg,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(date == null ? '--' : DateFormat('MMM').format(date),
              style: GoogleFonts.poppins(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: BrandColors.blueDark)),
          Text(date == null ? '·' : DateFormat('d').format(date),
              style: GoogleFonts.poppins(
                  fontSize: 16,
                  height: 1.1,
                  fontWeight: FontWeight.w700,
                  color: BrandColors.blueDark)),
        ],
      ),
    );
  }

  // ========================== MAIN MENU ==========================
  Widget _menuCard(BuildContext context, List<_MenuItem> items) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.05),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        padding: const EdgeInsets.fromLTRB(8, 14, 8, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 8, bottom: 12),
              child: Text('Main Menu',
                  style: GoogleFonts.poppins(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                      color: BrandColors.ink)),
            ),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              itemCount: items.length,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisSpacing: 16,
                crossAxisSpacing: 6,
                childAspectRatio: 0.76,
              ),
              itemBuilder: (context, i) => _menuTile(context, items[i]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _menuTile(BuildContext context, _MenuItem item) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => Navigator.push(
          context, MaterialPageRoute(builder: (_) => item.screen)),
      child: Column(
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: BrandColors.tileBg,
              borderRadius: BorderRadius.circular(17),
            ),
            padding: const EdgeInsets.all(12),
            // No colour filter: your PNG renders exactly as you drew it.
            child: Image.asset(
              item.asset,
              fit: BoxFit.contain,
              errorBuilder: (c, e, s) =>
                  Icon(item.fallback, color: BrandColors.blueDark, size: 26),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 1),
              child: Text(
                item.title,
                maxLines: 2,
                textAlign: TextAlign.center,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                    fontSize: 10.5,
                    height: 1.25,
                    fontWeight: FontWeight.w500,
                    color: BrandColors.ink),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ========================= ONLINE NOW ==========================
  Widget _onlineNowCard(BuildContext context, String myUid) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .where('isOnline', isEqualTo: true)
          .limit(15)
          .snapshots(),
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox.shrink();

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

        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.05),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                          color: AppColors.online, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 7),
                    Text('Online now',
                        style: GoogleFonts.poppins(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: BrandColors.ink)),
                    const SizedBox(width: 6),
                    Text('${users.length}',
                        style: const TextStyle(
                            fontSize: 12, color: BrandColors.inkMuted)),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 74,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: EdgeInsets.zero,
                    itemCount: users.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (context, i) {
                      final m = users[i];
                      final otherUid = (m['uid'] ?? '').toString();
                      final name =
                          FirestoreService.displayName(m['name']?.toString());
                      final photo = (m['profilePictureUrl'] ?? '').toString();

                      return SizedBox(
                        width: 54,
                        child: InkWell(
                          onTap: () async {
                            if (otherUid.isEmpty) return;
                            if (!await requireCompleteProfile(context)) return;
                            if (!context.mounted) return;
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ChatScreen(
                                  chatId: FirestoreService.directChatId(
                                      myUid, otherUid),
                                  title: name,
                                  otherUid: otherUid,
                                  otherName: name,
                                ),
                              ),
                            );
                          },
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                          color: AppColors.online, width: 2),
                                    ),
                                    child: CircleAvatar(
                                      radius: 21,
                                      backgroundColor: BrandColors.tileBg,
                                      backgroundImage: photo.isNotEmpty
                                          ? NetworkImage(photo)
                                          : null,
                                      child: photo.isEmpty
                                          ? const Icon(Iconsax.user,
                                              color: BrandColors.blueDark,
                                              size: 19)
                                          : null,
                                    ),
                                  ),
                                  Positioned(
                                    right: 1,
                                    bottom: 1,
                                    child: Container(
                                      width: 11,
                                      height: 11,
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
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w500,
                                      color: BrandColors.ink)),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmLogout(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You can sign back in anytime.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.danger),
            child: const Text('Log out'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    // AuthGate swaps back to the WelcomeScreen automatically after sign out.
    await AuthService().signOut();
  }
}
