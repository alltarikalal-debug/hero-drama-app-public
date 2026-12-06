import 'dart:async';

import 'package:flutter/material.dart';

import '../core/hero_config.dart';
import '../services/media/weather_service.dart';
import '../presentation/weather/widgets/pack_clouds.dart';
import '../presentation/weather/widgets/pack_weather_layer.dart';
import '../presentation/weather/widgets/weather_layer.dart';

/// QA ONLY (`QA_START_ROUTE=/qa-weather`, never a shipping route): shows the
/// weather combinations over a plain dark page with a few cards behind them,
/// so the emulator can record how clouds, rain, lightning and fog layer. It
/// uses the same widgets and dashboard keys the app does.
class QaWeather extends StatefulWidget {
  const QaWeather({super.key});

  @override
  State<QaWeather> createState() => _QaWeatherState();
}

class _QaWeatherState extends State<QaWeather>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(seconds: 12))
        ..repeat();
  int _i = 0;
  Timer? _t;

  static const _scenes = [
    'Muse clouds (4 variants)',
    'Muse clouds + drawn rain',
    'Muse clouds + lightning storm',
    'Muse fog + clouds',
    "Owner's cloud (default) + drawn rain",
  ];

  void _apply() {
    final muse = _i < 4;
    HeroConfig.apply({
      'weather': {
        'art': 'pack',
        'clouds': {'art': muse ? 'muse' : 'pack', 'count': 4},
        'fog': {'enabled': _i == 3},
      },
    });
  }

  @override
  void initState() {
    super.initState();
    _apply();
    _t = Timer.periodic(const Duration(seconds: 8), (_) {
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

  Widget _layers(double env) {
    final kinds = <List<WxKind>>[
      [WxKind.clouds],
      [WxKind.clouds, WxKind.rain],
      [WxKind.clouds, WxKind.storm],
      [WxKind.clouds],
      [WxKind.clouds, WxKind.rain],
    ][_i];
    return Stack(children: [
      for (final k in kinds)
        if (k == WxKind.clouds)
          Positioned.fill(child: PackCloudDrift(env: env, seed: 1))
        else
          Positioned.fill(
            child: CustomPaint(painter: WeatherPainter(k, _c.value, env, 3)),
          ),
      if (_i == 2)
        Positioned.fill(
            child: PackWeatherOverlay(kind: WxKind.storm, env: env)),
      if (_i == 3) Positioned.fill(child: PackFog(env: env)),
    ]);
  }

  @override
  Widget build(BuildContext context) {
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
                builder: (_, __) => _layers(1.0),
              ),
            ),
          ),
          Positioned(
            left: 12,
            top: 12,
            child: Text('QA ${_i + 1}/${_scenes.length}: ${_scenes[_i]}',
                style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ),
        ]),
      ),
    );
  }
}
