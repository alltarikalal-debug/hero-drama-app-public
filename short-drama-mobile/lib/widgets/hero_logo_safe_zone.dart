import 'package:flutter/material.dart';

/// Minimum clear padding around the fixed Hero logo, as a fraction of screen
/// width. No text, seal, emblem or character art may enter this zone.
const double kLogoSafePaddingFraction = 0.025;

double logoSafePadding(BuildContext context) =>
    MediaQuery.of(context).size.width * kLogoSafePaddingFraction;

/// The ONE place the Hero logo is shown in UI chrome. The logo asset is never
/// recolored or restyled; this widget only adds the clear padding.
class HeroLogoSafeZone extends StatelessWidget {
  const HeroLogoSafeZone({super.key, this.height = 64, this.width});

  final double height;
  final double? width;

  @override
  Widget build(BuildContext context) {
    final p = logoSafePadding(context);
    return Padding(
      padding: EdgeInsets.all(p),
      child: Image.asset(
        'assets/images/hero_logo.png',
        height: height,
        width: width,
        fit: BoxFit.contain,
        errorBuilder: (c, e, s) =>
            SizedBox(height: height, width: width ?? height),
      ),
    );
  }
}
