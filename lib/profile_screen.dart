import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax/iconsax.dart';
import 'app_user.dart';
import 'auth_service.dart';
import 'firestore_service.dart';
import 'app_theme.dart';
import 'edit_profile_screen.dart';
import 'settings_screen.dart';
import 'favorites_screen.dart';
import 'user_management_screen.dart';
import 'ride_history_screen.dart';
import 'my_listings_screen.dart';
import 'app_bottom_bar.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? '';
    final store = FirestoreService();

    return Scaffold(
      bottomNavigationBar: const AppBottomBar(current: AppTab.profile),
      backgroundColor: AppColors.bg,
      body: StreamBuilder<AppUser?>(
        stream: store.userStream(uid),
        builder: (context, snap) {
          // Only spin while genuinely waiting for the first event. A `null`
          // value means "no profile doc yet" (NOT still loading), so it must
          // not be treated as a loading state — that was the infinite spinner.
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(
                child: CircularProgressIndicator(color: AppColors.accent));
          }
          final user = snap.data;
          if (user == null) {
            // Common right after a Google sign-in: the doc hasn't been created
            // yet. Create it on the fly; the live stream re-emits once it
            // exists and this screen rebuilds with real data.
            return _ProfileSelfHeal(store: store);
          }
          final online = user.isReallyOnline;

          // Profile completeness: photo, faculty, year, bio, phone.
          final profileFilled = <bool>[
            user.profilePictureUrl.isNotEmpty,
            user.faculty.isNotEmpty,
            user.yearOfStudy.isNotEmpty,
            user.bio.isNotEmpty,
            user.phoneNumber.isNotEmpty,
          ];
          final filledCount = profileFilled.where((b) => b).length;
          final completeness = filledCount / profileFilled.length;

          return ListView(
            padding: EdgeInsets.zero,
            children: [
              // ===================== HEADER =====================
              Container(
                padding: const EdgeInsets.fromLTRB(20, 50, 20, 58),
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
                    // top bar: back + title + edit shortcut
                    Row(
                      children: [
                        _circleBtn(
                          icon: Icons.arrow_back,
                          onTap: () => Navigator.pop(context),
                        ),
                        Expanded(
                          child: Text(
                            'My Profile',
                            textAlign: TextAlign.center,
                            style: GoogleFonts.plusJakartaSans(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w700),
                          ),
                        ),
                        _circleBtn(
                          icon: Iconsax.edit,
                          onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                  builder: (_) =>
                                      EditProfileScreen(user: user))),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),

                    // avatar with ring + online dot
                    Stack(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [
                                AppColors.accent,
                                AppColors.accent.withValues(alpha: 0.3),
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: const BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.darkBlue,
                            ),
                            child: CircleAvatar(
                              radius: 48,
                              backgroundColor: Colors.white24,
                              backgroundImage: user.profilePictureUrl.isNotEmpty
                                  ? NetworkImage(user.profilePictureUrl)
                                  : null,
                              child: user.profilePictureUrl.isEmpty
                                  ? const Icon(Iconsax.user,
                                      size: 44, color: Colors.white)
                                  : null,
                            ),
                          ),
                        ),
                        Positioned(
                          right: 8,
                          bottom: 8,
                          child: Container(
                            width: 17,
                            height: 17,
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
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(user.name.isEmpty ? 'Student' : user.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.plusJakartaSans(
                                  color: Colors.white,
                                  fontSize: 23,
                                  fontWeight: FontWeight.w800)),
                        ),
                        if (FirebaseAuth.instance.currentUser?.emailVerified ??
                            false) ...[
                          const SizedBox(width: 6),
                          const Icon(Icons.verified,
                              color: Color(0xFF7EE0A3), size: 20),
                        ],
                      ],
                    ),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 5),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        user.email.isEmpty ? user.phoneNumber : user.email,
                        style: const TextStyle(
                            color: Colors.white70, fontSize: 12.5),
                      ),
                    ),
                    if (user.faculty.isNotEmpty ||
                        user.yearOfStudy.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (user.faculty.isNotEmpty)
                            _headerChip(Iconsax.teacher, user.faculty),
                          if (user.faculty.isNotEmpty &&
                              user.yearOfStudy.isNotEmpty)
                            const SizedBox(width: 8),
                          if (user.yearOfStudy.isNotEmpty)
                            _headerChip(
                                Iconsax.calendar, 'Year ${user.yearOfStudy}'),
                        ],
                      ),
                    ],
                  ],
                ),
              ),

              // ============ STATS CARD (overlaps header) ============
              Transform.translate(
                offset: const Offset(0, -34),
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
                      _stat('${user.rating.toStringAsFixed(1)} ★', 'Rating'),
                      _statDivider(),
                      _stat('${user.totalRatings}', 'Reviews'),
                      _statDivider(),
                      _stat(online ? 'Online' : 'Offline', 'Status',
                          valueColor:
                              online ? AppColors.online : Colors.grey.shade500),
                    ],
                  ),
                ),
              ),

              // ===================== BODY =====================
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (completeness < 1.0) ...[
                      _completenessCard(
                          context, user, completeness, filledCount,
                          profileFilled.length),
                      const SizedBox(height: 20),
                    ],
                    _sectionLabel('MY ROLES'),
                    _card(
                      child: Column(children: [
                        SwitchListTile(
                          secondary: _iconTile(
                              Iconsax.driving,
                              const Color(0xFFEF6C00),
                              'assets/images/transport.png'),
                          title: Text('I am a Driver',
                              style: GoogleFonts.plusJakartaSans(
                                  fontWeight: FontWeight.w600, fontSize: 14.5)),
                          subtitle: const Text(
                              'Accept ride requests from students',
                              style: TextStyle(
                                  fontSize: 11.5, color: AppColors.grey)),
                          value: user.isDriver,
                          onChanged: (v) =>
                              store.updateUserRole(uid, isDriver: v),
                        ),
                        Divider(height: 1, color: Colors.grey.shade100),
                        SwitchListTile(
                          secondary: _iconTile(
                              Iconsax.briefcase,
                              const Color(0xFF00897B),
                              'assets/images/my_services.png'),
                          title: Text('I am a Service Provider',
                              style: GoogleFonts.plusJakartaSans(
                                  fontWeight: FontWeight.w600, fontSize: 14.5)),
                          subtitle: const Text(
                              'Offer services to other students',
                              style: TextStyle(
                                  fontSize: 11.5, color: AppColors.grey)),
                          value: user.isProvider,
                          onChanged: (v) =>
                              store.updateUserRole(uid, isProvider: v),
                        ),
                      ]),
                    ),
                    const SizedBox(height: 20),
                    _sectionLabel('ACCOUNT'),
                    _card(
                      child: Column(children: [
                        _tile(
                            context,
                            Iconsax.setting_2,
                            const Color(0xFF1E88E5),
                            'Settings',
                            'Notifications, phone & language',
                            asset: 'assets/images/icons8-settings-100.png',
                            () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => const SettingsScreen()))),
                        Divider(height: 1, color: Colors.grey.shade100),
                        _tile(
                            context,
                            Iconsax.heart,
                            const Color(0xFFE53935),
                            'My Favorites',
                            'People you saved',
                            asset: 'assets/images/icons8-favorites-100.png',
                            () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => const FavoritesScreen()))),
                        Divider(height: 1, color: Colors.grey.shade100),
                        _tile(
                            context,
                            Iconsax.shopping_bag,
                            const Color(0xFF1E88E5),
                            'My Listings',
                            'Manage items you sell',
                            () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) => const MyListingsScreen())),
                            asset: 'assets/images/marketplace.png'),
                        Divider(height: 1, color: Colors.grey.shade100),
                        _tile(
                            context,
                            Iconsax.clock,
                            const Color(0xFFEF6C00),
                            'Ride History',
                            'Your trips as passenger & driver',
                            asset:
                                'assets/images/icons8-activity-history-100.png',
                            () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        const RideHistoryScreen()))),
                        Divider(height: 1, color: Colors.grey.shade100),
                        _tile(
                            context,
                            Iconsax.profile_2user,
                            const Color(0xFF8E24AA),
                            'User Management',
                            'Password, privacy & account',
                            () => Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        const UserManagementScreen())),
                            asset: 'assets/images/icons8-management-100.png'),
                      ]),
                    ),
                    const SizedBox(height: 20),
                    _card(
                      child: _tile(
                          context,
                          Iconsax.logout,
                          BrandColors.danger,
                          'Logout',
                          'Sign out from this device',
                          () => _logout(context),
                          titleColor: BrandColors.danger,
                          // Only this tile keeps a colour wash, so signing
                          // out stays visually distinct from the rest.
                          tint: true,
                          asset: 'assets/images/icons8-log-out-100.png'),
                    ),
                    const SizedBox(height: 22),
                    Center(
                      child: Text(
                        'UTHM Hub v1.5.6',
                        style: TextStyle(
                            fontSize: 11, color: Colors.grey.shade400),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // Nudge users to finish their profile. Hidden once everything is filled.
  Widget _completenessCard(BuildContext context, AppUser user, double pct,
      int done, int total) {
    final percentText = '${(pct * 100).round()}%';
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            AppColors.accent.withValues(alpha: 0.12),
            AppColors.darkBlue.withValues(alpha: 0.06),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.workspace_premium,
                  color: AppColors.accent, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Complete your profile',
                    style: GoogleFonts.plusJakartaSans(
                        fontSize: 15, fontWeight: FontWeight.w800)),
              ),
              Text(percentText,
                  style: GoogleFonts.plusJakartaSans(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.accent)),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 8,
              backgroundColor: Colors.white,
              valueColor:
                  const AlwaysStoppedAnimation<Color>(AppColors.accent),
            ),
          ),
          const SizedBox(height: 8),
          Text('$done of $total done · add a photo, faculty, year & bio',
              style: const TextStyle(fontSize: 12, color: AppColors.grey)),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) => EditProfileScreen(user: user))),
              child: const Text('Complete now'),
            ),
          ),
        ],
      ),
    );
  }

  // ---------- building blocks ----------
  Widget _circleBtn({required IconData icon, required VoidCallback onTap}) =>
      Material(
        color: Colors.white.withValues(alpha: 0.12),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(9),
            child: Icon(icon, color: Colors.white, size: 19),
          ),
        ),
      );

  Widget _headerChip(IconData icon, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 12, color: Colors.white70),
            const SizedBox(width: 5),
            Text(text,
                style: const TextStyle(color: Colors.white, fontSize: 11.5)),
          ],
        ),
      );

  Widget _stat(String value, String label, {Color? valueColor}) => Expanded(
        child: Column(
          children: [
            Text(value,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w800,
                    color: valueColor ?? AppColors.darkBlue)),
            const SizedBox(height: 2),
            Text(label,
                style: const TextStyle(fontSize: 10.5, color: AppColors.grey)),
          ],
        ),
      );

  Widget _statDivider() =>
      Container(width: 1, height: 34, color: Colors.grey.shade200);

  Widget _sectionLabel(String text) => Padding(
        padding: const EdgeInsets.only(left: 6, bottom: 10),
        child: Text(text,
            style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                letterSpacing: 1.2,
                fontWeight: FontWeight.w700,
                color: Colors.grey.shade600)),
      );

  Widget _card({required Widget child}) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withValues(alpha: 0.04),
                blurRadius: 10,
                offset: const Offset(0, 4)),
          ],
        ),
        child: child,
      );

  /// Matches the dashboard main menu: a soft blue tile with the PNG shown in
  /// its natural colours. Set [tint] for destructive actions (logout), which
  /// keeps the red wash so it stays visually distinct.
  Widget _iconTile(IconData icon, Color color,
          [String? asset, bool tint = false]) =>
      Container(
        height: 40,
        width: 40,
        decoration: BoxDecoration(
          color: tint
              ? color.withValues(alpha: 0.12)
              : BrandColors.tileBg,
          borderRadius: BorderRadius.circular(12),
        ),
        child: asset == null
            ? Icon(icon, color: tint ? color : BrandColors.blueLight, size: 20)
            : Padding(
                padding: const EdgeInsets.all(9),
                child: Image.asset(asset,
                    color: tint ? color : null,
                    fit: BoxFit.contain,
                    errorBuilder: (c, e, st) => Icon(icon,
                        color: tint ? color : BrandColors.blueLight,
                        size: 20)),
              ),
      );

  Widget _tile(BuildContext context, IconData icon, Color color, String title,
          String subtitle, VoidCallback onTap,
          {Color? titleColor, String? asset, bool tint = false}) =>
      ListTile(
        leading: _iconTile(icon, color, asset, tint),
        title: Text(title,
            style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.w600,
                fontSize: 14.5,
                color: titleColor ?? AppColors.text)),
        subtitle: Text(subtitle,
            style: const TextStyle(fontSize: 11.5, color: AppColors.grey)),
        trailing:
            const Icon(Icons.arrow_forward_ios, size: 13, color: Colors.grey),
        onTap: onTap,
      );

  void _logout(BuildContext context) async {
    try {
      await AuthService().signOut();
      if (context.mounted) {
        Navigator.of(context).pushNamedAndRemoveUntil('/', (route) => false);
      }
    } catch (e) {
      debugPrint("Logout error: $e");
    }
  }
}

/// Shown when the signed-in user has no profile document yet (e.g. just after
/// a Google sign-in). It creates the missing doc once; the parent StreamBuilder
/// is still listening, so it rebuilds automatically when the doc appears.
/// If creation fails (e.g. blocked by Firestore rules), it shows a retry button
/// instead of spinning forever.
class _ProfileSelfHeal extends StatefulWidget {
  final FirestoreService store;
  const _ProfileSelfHeal({required this.store});

  @override
  State<_ProfileSelfHeal> createState() => _ProfileSelfHealState();
}

class _ProfileSelfHealState extends State<_ProfileSelfHeal> {
  Object? _error;

  @override
  void initState() {
    super.initState();
    _heal();
  }

  Future<void> _heal() async {
    setState(() => _error = null);
    try {
      await widget.store.ensureCurrentUserDoc();
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_error == null) {
      return const Center(
          child: CircularProgressIndicator(color: AppColors.accent));
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, size: 40, color: AppColors.grey),
            const SizedBox(height: 12),
            const Text(
              'Could not load your profile.\nPlease check your connection and try again.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.grey),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _heal,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }
}
