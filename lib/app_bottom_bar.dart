import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax/iconsax.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'app_theme.dart';
import 'firestore_service.dart';
import 'chat_list_screen.dart';
import 'saved_items_screen.dart';
import 'profile_screen.dart';
import 'add_product_screen.dart';
import 'add_service_screen.dart';
import 'add_lost_found_screen.dart';
import 'add_event_screen.dart';
import 'ui_helper.dart';

/// Icon slots shared by the bottom bar and the create sheet.
/// Replace any PNG below; a missing file falls back to a glyph.
class BarIcons {
  static const home = 'assets/images/home.png';
  static const chats = 'assets/images/chat.png';
  static const saved = 'assets/images/icons8-favorites-100.png';
  static const profile = 'assets/images/user.png';

  static const shape = 'assets/images/shape.png';
  static const add = 'assets/images/add.png';

  // Create-sheet icons.
  static const market = 'assets/images/marketplace.png';
  static const services = 'assets/images/services.png';
  static const lostFound = 'assets/images/search.png';
  static const events = 'assets/images/icon_events.png'; // add this file
}

/// Which tab should read as selected.
enum AppTab { home, chats, saved, profile, none }

/// The app-wide bottom navigation bar.
///
/// Pass [withCenterButton] only on screens that do NOT already have their own
/// floating action button — otherwise the two buttons collide. Screens with
/// their own FAB get the flat four-item bar instead.
class AppBottomBar extends StatelessWidget {
  final AppTab current;
  final bool withCenterButton;

  const AppBottomBar({
    super.key,
    this.current = AppTab.none,
    this.withCenterButton = false,
  });

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';

    final items = <Widget>[
      _navItem(
        context,
        asset: BarIcons.home,
        fallback: Icons.home_rounded,
        label: 'Home',
        active: current == AppTab.home,
        onTap: () {
          if (current == AppTab.home) return;
          // Back to the dashboard, whatever depth we're at.
          Navigator.of(context).popUntil((r) => r.isFirst);
        },
      ),
      _chatsItem(context, uid),
      if (withCenterButton) const SizedBox(width: 68),
      _navItem(
        context,
        asset: BarIcons.saved,
        fallback: Icons.bookmark_rounded,
        label: 'Saved',
        active: current == AppTab.saved,
        onTap: () => _go(context, const SavedItemsScreen(), AppTab.saved),
      ),
      _navItem(
        context,
        asset: BarIcons.profile,
        fallback: Iconsax.user,
        label: 'Profile',
        active: current == AppTab.profile,
        onTap: () => _go(context, const ProfileScreen(), AppTab.profile),
      ),
    ];

    return BottomAppBar(
      color: BrandColors.blueDark,
      // Only notch the bar when a centre button actually sits in it.
      shape: withCenterButton ? const CircularNotchedRectangle() : null,
      notchMargin: 9,
      elevation: 8,
      height: 64,
      padding: EdgeInsets.zero,
      child: Row(children: items),
    );
  }

  void _go(BuildContext context, Widget screen, AppTab tab) {
    if (current == tab) return;
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  Widget _chatsItem(BuildContext context, String uid) {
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
        return _navItem(
          context,
          asset: BarIcons.chats,
          fallback: Iconsax.message,
          label: 'Chats',
          active: current == AppTab.chats,
          badge: unread,
          onTap: () => _go(context, const ChatListScreen(), AppTab.chats),
        );
      },
    );
  }

  Widget _navItem(
    BuildContext context, {
    required String asset,
    required IconData fallback,
    required String label,
    required VoidCallback onTap,
    bool active = false,
    int badge = 0,
  }) {
    final color = active ? BrandColors.navActive : BrandColors.navIdle;
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                SizedBox(
                  width: 23,
                  height: 23,
                  child: Image.asset(
                    asset,
                    color: color,
                    fit: BoxFit.contain,
                    errorBuilder: (c, e, s) =>
                        Icon(fallback, color: color, size: 23),
                  ),
                ),
                if (badge > 0)
                  Positioned(
                    right: -7,
                    top: -5,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      constraints:
                          const BoxConstraints(minWidth: 15, minHeight: 15),
                      decoration: const BoxDecoration(
                          color: BrandColors.danger, shape: BoxShape.circle),
                      child: Text(badge > 9 ? '9+' : '$badge',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              color: Colors.white,
                              fontSize: 9,
                              height: 1.1,
                              fontWeight: FontWeight.bold)),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(label,
                style: GoogleFonts.poppins(
                    color: color,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600)),
          ],
        ),
      ),
    );
  }
}

/// Star-shaped centre action button. [BarIcons.shape] is the background and
/// [BarIcons.add] the glyph — swap either PNG to restyle it.
Widget appPostButton(BuildContext context) {
  return Tooltip(
    message: 'Create a post',
    child: SizedBox(
      width: 68,
      height: 68,
      child: Material(
        color: Colors.transparent,
        child: InkResponse(
          onTap: () => showPostSheet(context),
          radius: 34,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Image.asset(
                BarIcons.shape,
                width: 68,
                height: 68,
                fit: BoxFit.contain,
                color: BrandColors.fabBlue,
                errorBuilder: (c, e, s) => Container(
                  width: 58,
                  height: 58,
                  decoration: const BoxDecoration(
                    color: BrandColors.fabBlue,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
              Image.asset(
                BarIcons.add,
                width: 24,
                height: 24,
                fit: BoxFit.contain,
                color: Colors.white,
                errorBuilder: (c, e, s) =>
                    const Icon(Icons.add, color: Colors.white, size: 26),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The "create a post" sheet. Uses your own PNG icons so it matches the
/// dashboard rather than looking like a generic list.
void showPostSheet(BuildContext context) {
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
    builder: (sheetContext) {
      Widget tile(String asset, IconData fallback, String title,
          String subtitle, Widget screen) {
        return ListTile(
          leading: Container(
            width: 46,
            height: 46,
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
                color: BrandColors.tileBg,
                borderRadius: BorderRadius.circular(14)),
            child: Image.asset(
              asset,
              fit: BoxFit.contain,
              errorBuilder: (c, e, s) =>
                  Icon(fallback, color: BrandColors.blueLight, size: 22),
            ),
          ),
          title: Text(title,
              style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: BrandColors.ink)),
          subtitle: Text(subtitle,
              style: const TextStyle(
                  fontSize: 11.5, color: BrandColors.inkMuted)),
          onTap: () async {
            Navigator.pop(sheetContext);
            if (!await requireCompleteProfile(context)) return;
            if (!context.mounted) return;
            Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
          },
        );
      }

      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                  color: BrandColors.hairline,
                  borderRadius: BorderRadius.circular(2)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 2),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Create a post',
                    style: GoogleFonts.poppins(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: BrandColors.ink)),
              ),
            ),
            tile(BarIcons.market, Iconsax.shopping_bag, 'Sell an item',
                'List something on the marketplace',
                const AddProductScreen()),
            tile(BarIcons.services, Iconsax.people, 'Offer a service',
                'Tutoring, repairs, printing and more',
                const AddServiceScreen()),
            tile(BarIcons.lostFound, Icons.travel_explore,
                'Report lost & found', 'Post a lost or found item',
                const AddLostFoundScreen()),
            tile(BarIcons.events, Icons.celebration, 'Create event',
                'Share a campus happening', const AddEventScreen()),
            const SizedBox(height: 10),
          ],
        ),
      );
    },
  );
}
