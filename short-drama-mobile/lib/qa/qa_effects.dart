import 'dart:async';

import 'package:flutter/material.dart';

import '../core/hero_config.dart';
import '../services/media/weather_service.dart';
import '../presentation/weather/widgets/pack_clouds.dart';
import '../presentation/weather/widgets/pack_weather_layer.dart';
import '../presentation/weather/widgets/weather_layer.dart';

/// QA ONLY (`QA_START_ROUTE=/qa-effects`, never a shipping route): one scene
/// per weather effect the app can show, 7 s each, titled, over dark cards, so
/// each effect can be cut into its own video.
class QaEffects extends StatefulWidget {
  const QaEffects({super.key});

  @override
  State<QaEffects> createState() => _QaEffectsState();
}

class _QaEffectsState extends State<QaEffects>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 7))
        ..repeat();
  int _i = 0;
  Timer? _t;

  // title, kinds drawn, owner cloud, muse clouds, lightning, fog
  static const _scenes = <List<Object>>[
    ['Rain (drawn)', [WxKind.rain], false, false, false, false],
    ['Storm (drawn)', [WxKind.storm], false, false, false, false],
    ['Storm + Muse lightning', [WxKind.storm], false, false, true, false],
    ['Clouds: the owner cloud', <WxKind>[], true, false, false, false],
    ['Clouds: Muse variants', <WxKind>[], false, true, false, false],
    ['Clouds (drawn)', [WxKind.clouds], false, false, false, false],
    ['Fog (Muse) + clouds', <WxKind>[], false, true, false, true],
    ['Snow (drawn)', [WxKind.snow], false, false, false, false],
    ['Petals (drawn)', [WxKind.petals], false, false, false, false],
    ['Sparks / embers (drawn)', [WxKind.sparks], false, false, false, false],
  ];

  void _apply() {
    final s = _scenes[_i];
    final owner = s[2] as bool, muse = s[3] as bool;
    HeroConfig.apply({
      'weather': {
        'art': 'pack',
        'clouds': {'art': muse ? 'muse' : 'pack', 'count': 4},
        'fog': {'enabled': s[5] as bool},
      },
    });
    assert(owner || muse || true);
  }

  @override
  void initState() {
    super.initState();
    _apply();
    _t = Timer.periodic(const Duration(seconds: 7), (_) {
      if (!mounted) return;
      setState(() {
        _i = (_i + 1) % _scenes.length;
        _apply();
      });
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    _c.dispose();
    HeroConfig.apply(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = _scenes[_i];
    final kinds = s[1] as List<WxKind>;
    final cloudsOn = (s[2] as bool) || (s[3] as bool);
    return Scaffold(
      backgroundColor: const Color(0xFF0F0D13),
      body: SafeArea(
        child: Stack(children: [
          ListView(
            padding: const EdgeInsets.fromLTRB(16, 56, 16, 16),
            children: [
              for (var i = 0; i < 4; i++)
                Container(
                  height: 120,
                  margin: const EdgeInsets.only(bottom: 14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1B26),
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
            ],
          ),
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _c,
                builder: (_, __) => Stack(children: [
                  if (cloudsOn)
                    Positioned.fill(child: PackCloudDrift(env: 1, seed: 1)),
                  for (final k in kinds)
                    Positioned.fill(
                      child: CustomPaint(
                          painter: WeatherPainter(k, _c.value, 1.0, 3)),
                    ),
                  if (s[4] as bool)
                    Positioned.fill(
                        child:
                            PackWeatherOverlay(kind: WxKind.storm, env: 1)),
                  if (s[5] as bool) Positioned.fill(child: PackFog(env: 1)),
                ]),
              ),
            ),
          ),
          Positioned(
            left: 12,
            top: 12,
            child: Text('${_i + 1}/${_scenes.length}: ${s[0]}',
                style: const TextStyle(color: Colors.white, fontSize: 14)),
          ),
        ]),
      ),
    );
  }
}
