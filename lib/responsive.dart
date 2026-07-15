import 'package:flutter/material.dart';

/// Simple responsive helpers so the app adapts to phones of different sizes,
/// foldables, tablets, and the web (where windows can be very wide).
class Breakpoints {
  static const double tablet = 600;
  static const double desktop = 1024;
}

extension ResponsiveContext on BuildContext {
  double get screenWidth => MediaQuery.sizeOf(this).width;
  bool get isTablet => screenWidth >= Breakpoints.tablet;
  bool get isDesktop => screenWidth >= Breakpoints.desktop;
}

/// Grid column count based on the available width.
int responsiveColumns(double width,
    {int phone = 2, int tablet = 3, int desktop = 4}) {
  if (width >= Breakpoints.desktop) return desktop;
  if (width >= Breakpoints.tablet) return tablet;
  return phone;
}

/// Centers content and caps its width on large screens so lists and forms
/// don't stretch awkwardly across a wide tablet or browser window.
class MaxWidth extends StatelessWidget {
  final Widget child;
  final double maxWidth;
  const MaxWidth({super.key, required this.child, this.maxWidth = 760});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: child,
      ),
    );
  }
}
