import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:iconsax/iconsax.dart';
import 'app_theme.dart';
import 'login_screen.dart';
import 'sign_up_screen.dart';
import 'phone_login_screen.dart';
import 'ui_helper.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Stack(
        children: [
          // ================= background image (optional) =================
          // Drop your art at assets/images/bg_welcome.png. If it's missing,
          // this falls back to the plain white background automatically.
          Positioned.fill(
            child: Image.asset(
              'assets/images/bg_welcome.png',
              fit: BoxFit.cover,
              errorBuilder: (c, e, s) => const SizedBox.shrink(),
            ),
          ),
          // Soft white scrim keeps the logo, text and buttons readable.
          Positioned.fill(
            child: Container(color: Colors.white.withValues(alpha: 0.80)),
          ),

          // ================= decorative background =================
          Positioned(
            top: -110,
            right: -80,
            child: _blob(260, AppColors.accent.withValues(alpha: 0.08)),
          ),
          Positioned(
            top: 130,
            left: -110,
            child: _blob(200, AppColors.darkBlue.withValues(alpha: 0.05)),
          ),
          Positioned(
            bottom: -140,
            left: -70,
            child: _blob(300, AppColors.accent.withValues(alpha: 0.06)),
          ),
          Positioned(
            bottom: 180,
            right: -60,
            child: _blob(150, AppColors.darkBlue.withValues(alpha: 0.04)),
          ),

          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                children: [
                  const Spacer(flex: 2),

                  // ============ logo + floating mini cards ============
                  FadeSlideIn(
                    child: SizedBox(
                      height: 190,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          // glow ring behind the logo
                          Container(
                            width: 185,
                            height: 185,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              gradient: RadialGradient(
                                colors: [
                                  AppColors.accent.withValues(alpha: 0.14),
                                  AppColors.accent.withValues(alpha: 0.0),
                                ],
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.all(18),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(32),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.darkBlue
                                      .withValues(alpha: 0.12),
                                  blurRadius: 30,
                                  offset: const Offset(0, 14),
                                ),
                              ],
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(18),
                              child: Image.asset('assets/images/logo.jpeg',
                                  height: 96, width: 96, fit: BoxFit.cover),
                            ),
                          ),
                          // floating mini cards
                          Positioned(
                            left: 12,
                            top: 18,
                            child: _floatCard(Iconsax.shopping_bag,
                                const Color(0xFF1E88E5), -0.12),
                          ),
                          Positioned(
                            right: 10,
                            bottom: 22,
                            child: _floatCard(
                                Iconsax.car, const Color(0xFFEF6C00), 0.12),
                          ),
                          Positioned(
                            right: 26,
                            top: 8,
                            child: _floatCard(
                                Iconsax.people, const Color(0xFF00897B), 0.08,
                                small: true),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 26),

                  // ================= wordmark =================
                  FadeSlideIn(
                    delayMs: 120,
                    child: Column(
                      children: [
                        RichText(
                          text: TextSpan(children: [
                            TextSpan(
                              text: 'UTHM ',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 34,
                                fontWeight: FontWeight.w800,
                                color: AppColors.darkBlue,
                                letterSpacing: 1.5,
                              ),
                            ),
                            TextSpan(
                              text: 'HUB',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 34,
                                fontWeight: FontWeight.w800,
                                color: AppColors.accent,
                                letterSpacing: 1.5,
                              ),
                            ),
                          ]),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Everything campus life needs,\nin one app.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              color: AppColors.grey,
                              fontSize: 14.5,
                              height: 1.55),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 22),

                  // ================= feature pills =================
                  FadeSlideIn(
                    delayMs: 240,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _featurePill(Iconsax.shopping_bag, 'Shop',
                            const Color(0xFF1E88E5)),
                        const SizedBox(width: 10),
                        _featurePill(Iconsax.people, 'Services',
                            const Color(0xFF00897B)),
                        const SizedBox(width: 10),
                        _featurePill(
                            Iconsax.car, 'Rides', const Color(0xFFEF6C00)),
                      ],
                    ),
                  ),

                  const Spacer(flex: 3),

                  // ================= actions =================
                  FadeSlideIn(
                    delayMs: 360,
                    child: Column(
                      children: [
                        GradientButton(
                          label: 'Login with Email',
                          icon: Iconsax.sms,
                          iconAsset: 'assets/images/email_logo.png',
                          onPressed: () => Navigator.push(
                              context, fadeRoute(const LoginScreen())),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          icon: Image.asset('assets/images/phone_logo.png',
                              height: 19,
                              width: 19,
                              color: AppColors.text,
                              errorBuilder: (c, e, st) =>
                                  const Icon(Iconsax.mobile, size: 19)),
                          label: const Text('Login with Phone Number'),
                          onPressed: () => Navigator.push(
                              context, fadeRoute(const PhoneLoginScreen())),
                        ),
                        const SizedBox(height: 20),
                        GestureDetector(
                          onTap: () => Navigator.push(
                              context, fadeRoute(const SignupScreen())),
                          child: RichText(
                            text: TextSpan(
                              style: const TextStyle(
                                  color: AppColors.grey, fontSize: 14),
                              children: [
                                const TextSpan(text: 'First time here?  '),
                                TextSpan(
                                  text: 'Create Account',
                                  style: GoogleFonts.plusJakartaSans(
                                    color: AppColors.accent,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'v1.5.6 · Universiti Tun Hussein Onn Malaysia',
                          style: TextStyle(
                              fontSize: 10.5, color: Colors.grey.shade400),
                        ),
                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _blob(double size, Color color) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );

  Widget _floatCard(IconData icon, Color color, double angle,
      {bool small = false}) {
    final s = small ? 34.0 : 44.0;
    return Transform.rotate(
      angle: angle,
      child: Container(
        width: s,
        height: s,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(small ? 11 : 14),
          boxShadow: [
            BoxShadow(
              color: color.withValues(alpha: 0.25),
              blurRadius: 12,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Icon(icon, color: color, size: small ? 17 : 22),
      ),
    );
  }

  Widget _featurePill(IconData icon, String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.09),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withValues(alpha: 0.22)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 6),
            Text(label,
                style: GoogleFonts.plusJakartaSans(
                    fontSize: 12.5, fontWeight: FontWeight.w700, color: color)),
          ],
        ),
      );
}
