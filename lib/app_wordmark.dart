import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'app_theme.dart';

/// The UTHM Hub brand lockup.
///
/// Follows the myBCA wordmark idea: the first word in a light weight, the
/// second in a heavy weight, so the name reads as a logo rather than plain
/// text. A rounded logo badge sits to the left.
///
/// Swap [logoAsset] to change the badge image; the app falls back to a
/// lettermark tile if the image is missing, so it never crashes.
class AppWordmark extends StatelessWidget {
  /// Colours tuned for a dark background (the blue header).
  final bool onDark;

  /// Cap height of the wordmark text. Everything scales from this.
  final double size;

  /// Show the leading logo badge.
  final bool showBadge;

  /// Logo image for the badge.
  final String? logoAsset;

  const AppWordmark({
    super.key,
    this.onDark = true,
    this.size = 22,
    this.showBadge = true,
    this.logoAsset = 'assets/images/logo.png',
  });

  @override
  Widget build(BuildContext context) {
    final Color primary = onDark ? Colors.white : BrandColors.blueDark;

    // Two typefaces, two weights: "UTHM" in Poppins Medium reads clean
    // without looking thin, "HUB" in Montserrat ExtraBold lands heavier and
    // squarer so it closes the wordmark.
    final light = GoogleFonts.poppins(
      fontSize: size,
      height: 1,
      fontWeight: FontWeight.w500,
      letterSpacing: 0.3,
      color: primary,
    );
    final heavy = GoogleFonts.montserrat(
      fontSize: size,
      height: 1,
      fontWeight: FontWeight.w800,
      letterSpacing: 0.3,
      color: primary,
    );

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (showBadge) ...[
          _LogoBadge(size: size * 1.42, logoAsset: logoAsset),
          SizedBox(width: size * 0.34),
        ],
        // Baseline-aligned so the two weights sit perfectly level.
        Text.rich(
          TextSpan(children: [
            TextSpan(text: 'UTHM ', style: light),
            TextSpan(text: 'HUB', style: heavy),
          ]),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );
  }
}

/// White rounded tile holding the app logo, with a safe lettermark fallback.
class _LogoBadge extends StatelessWidget {
  final double size;
  final String? logoAsset;
  const _LogoBadge({required this.size, this.logoAsset});

  @override
  Widget build(BuildContext context) {
    final radius = size * 0.28;

    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: BrandColors.blueDark,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Text(
        'U',
        style: GoogleFonts.poppins(
          fontSize: size * 0.52,
          height: 1,
          fontWeight: FontWeight.w800,
          color: Colors.white,
        ),
      ),
    );

    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Padding(
          padding: EdgeInsets.all(size * 0.12),
          child: logoAsset == null
              ? fallback
              : Image.asset(
                  logoAsset!,
                  fit: BoxFit.contain,
                  errorBuilder: (c, e, s) => fallback,
                ),
        ),
      ),
    );
  }
}
