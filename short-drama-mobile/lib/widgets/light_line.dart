import 'package:flutter/material.dart';

import '../services/media/weather_service.dart';

/// A hairline with a soft highlight that glides along it every few seconds
/// (the site's rule between the top bar and the page).
/// Static (no controller) under reduce-motion or calm mode.
class LightLine extends StatefulWidget {
  const LightLine({super.key});

  @override
  State<LightLine> createState() => _LightLineState();
}

class _LightLineState extends State<LightLine> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 6));

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = (MediaQuery.maybeOf(context)?.disableAnimations ?? false) ||
        WeatherService.instance.calm;
    if (still) {
      if (_c.isAnimating) _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
    return IgnorePointer(
      child: SizedBox(
        height: 1.5,
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, __) => DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment(-1.6 + 3.2 * _c.value, 0),
                end: Alignment(-0.6 + 3.2 * _c.value, 0),
                colors: const [
                  Color(0x0FEFE9E1),
                  Color(0x8CEFE9E1),
                  Color(0x0FEFE9E1),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
