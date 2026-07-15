import 'package:flutter/material.dart';

/// A full-screen background image with a readable scrim and a safe fallback.
///
/// Drop an image at [asset] (declared in pubspec) and it fills the screen
/// behind [child]. If the file is missing or fails to load, it simply shows
/// [fallbackColor] instead of a broken-image box, so screens never crash or
/// look broken while you are still choosing artwork.
///
/// [scrim] is a translucent layer painted over the image so foreground text
/// and cards stay readable (e.g. Colors.white.withValues(alpha: 0.85) for a
/// light, subtle look, or a dark scrim for white text on a photo).
class AppBackground extends StatelessWidget {
  final String asset;
  final Widget child;
  final Color scrim;
  final Color fallbackColor;
  final BoxFit fit;
  final Alignment alignment;

  const AppBackground({
    super.key,
    required this.asset,
    required this.child,
    this.scrim = Colors.transparent,
    this.fallbackColor = Colors.white,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: Image.asset(
            asset,
            fit: fit,
            alignment: alignment,
            errorBuilder: (context, error, stackTrace) =>
                Container(color: fallbackColor),
          ),
        ),
        // Readability layer (transparent by default = no visual change).
        Positioned.fill(child: Container(color: scrim)),
        child,
      ],
    );
  }
}
