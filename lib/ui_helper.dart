import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firestore_service.dart';
import 'edit_profile_screen.dart';

/// Animasi masuk: fade + naik sedikit.
class FadeSlideIn extends StatefulWidget {
  final Widget child;
  final int delayMs;
  const FadeSlideIn({super.key, required this.child, this.delayMs = 0});
  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 500));
  late final Animation<double> _fade =
      CurvedAnimation(parent: _c, curve: Curves.easeOut);
  late final Animation<Offset> _slide =
      Tween<Offset>(begin: const Offset(0, 0.08), end: Offset.zero)
          .animate(CurvedAnimation(parent: _c, curve: Curves.easeOut));

  @override
  void initState() {
    super.initState();
    Future.delayed(Duration(milliseconds: widget.delayMs), () {
      if (mounted) _c.forward();
    });
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
      opacity: _fade,
      child: SlideTransition(position: _slide, child: widget.child));
}

/// Transisi pindah halaman yang halus (fade + slide ringan).
Route<T> fadeRoute<T>(Widget page) {
  return PageRouteBuilder<T>(
    transitionDuration: const Duration(milliseconds: 350),
    pageBuilder: (_, __, ___) => page,
    transitionsBuilder: (_, anim, __, child) => FadeTransition(
      opacity: anim,
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.04), end: Offset.zero)
            .animate(CurvedAnimation(parent: anim, curve: Curves.easeOut)),
        child: child,
      ),
    ),
  );
}

/// Tombol "Continue with Google".
class GoogleSignInButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final String label;
  const GoogleSignInButton(
      {super.key,
      required this.onPressed,
      this.label = 'Continue with Google'});

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Image.asset('assets/images/google.webp', height: 22, width: 22),
          const SizedBox(width: 12),
          Text(label),
        ],
      ),
    );
  }
}

/// Logo + wordmark di pojok kiri atas.
class BrandHeader extends StatelessWidget {
  const BrandHeader({super.key});
  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.asset('assets/images/logo.jpeg',
              height: 36, width: 36, fit: BoxFit.cover),
        ),
        const SizedBox(width: 10),
        const Text('UTHM Hub',
            style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 18,
                color: Color(0xFF0A2B4E))),
      ],
    );
  }
}

/// PROFILE GUARD
/// Returns true if the user's profile (name, faculty, year) is complete.
/// Otherwise shows a dialog and offers to open EditProfileScreen.
Future<bool> requireCompleteProfile(BuildContext context) async {
  final uid = FirebaseAuth.instance.currentUser?.uid;
  if (uid == null) return false;

  final user = await FirestoreService().getUser(uid);
  final complete = user != null &&
      user.name.trim().isNotEmpty &&
      user.faculty.trim().isNotEmpty &&
      user.yearOfStudy.trim().isNotEmpty;
  if (complete) return true;

  if (!context.mounted) return false;
  final go = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Complete Your Profile'),
      content:
          const Text('Please complete your profile first (Name, Faculty, Year) '
              'before using chat or posting items.'),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Later')),
        ElevatedButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Complete Now')),
      ],
    ),
  );

  if (go == true && context.mounted && user != null) {
    Navigator.push(context,
        MaterialPageRoute(builder: (_) => EditProfileScreen(user: user)));
  }
  return false;
}

/// Primary action button with a subtle blue gradient.
class GradientButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool loading;
  final IconData? icon;
  final String? iconAsset; // PNG hitam akan di-tint putih otomatis
  const GradientButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
    this.icon,
    this.iconAsset,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !loading;
    return Container(
      height: 54,
      decoration: BoxDecoration(
        gradient: enabled
            ? const LinearGradient(
                colors: [Color(0xFF1E88E5), Color(0xFF1565C0)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        color: enabled ? null : Colors.grey.shade300,
        borderRadius: BorderRadius.circular(16),
        boxShadow: enabled
            ? [
                BoxShadow(
                  color: const Color(0xFF1E88E5).withValues(alpha: 0.35),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: enabled ? onPressed : null,
          child: Center(
            child: loading
                ? const SizedBox(
                    height: 22,
                    width: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (iconAsset != null) ...[
                        Image.asset(iconAsset!,
                            height: 19,
                            width: 19,
                            color: Colors.white,
                            errorBuilder: (c, e, st) => icon != null
                                ? Icon(icon, color: Colors.white, size: 19)
                                : const SizedBox.shrink()),
                        const SizedBox(width: 8),
                      ] else if (icon != null) ...[
                        Icon(icon, color: Colors.white, size: 19),
                        const SizedBox(width: 8),
                      ],
                      Text(
                        label,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
