import 'dart:async';

import 'package:flutter/material.dart';

import '../../services/pack_characters.dart';
import '../../widgets/character_companion.dart';
import '../../widgets/character_peek.dart';
import '../../widgets/pack_character.dart';

/// QA ONLY (`--dart-define=QA_START_ROUTE=/qa-placements`, never a shipping
/// route): shows the real placement widgets one after another so the emulator
/// can record each. Same widgets and arguments the app uses, on a plain dark
/// page; it is not the full screen around them.
class QaPlacements extends StatefulWidget {
  const QaPlacements({super.key});

  @override
  State<QaPlacements> createState() => _QaPlacementsState();
}

class _QaPlacementsState extends State<QaPlacements> {
  int _i = 0;
  Timer? _t;
  static const _titles = [
    'Home banner (greeting, 140 high)',
    'Rewards banner (celebrate, 140 high)',
    'Companion peek on a tab change (greeting)',
    'Empty shelf (sad, 150 high)',
  ];

  @override
  void initState() {
    super.initState();
    _t = Timer.periodic(const Duration(seconds: 9), (_) {
      if (mounted) setState(() => _i = (_i + 1) % _titles.length);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  Widget _body() {
    switch (_i) {
      case 0:
        return const CharacterBanner(pose: 'greeting', height: 140);
      case 1:
        return const CharacterBanner(
            pose: 'celebrate',
            height: 140,
            message: 'Keep your streak going to open the chest.');
      case 2:
        return const SizedBox(
          height: 300,
          child: Stack(children: [
            Positioned(
              left: 0,
              bottom: 0,
              child: CharacterPeek(
                  line: 'Welcome back', pose: 'greeting', height: 130),
            ),
          ]),
        );
      default:
        return const Column(children: [
          PackCharacterView(moment: PackMoment.sad, height: 150),
          SizedBox(height: 8),
          Text('Nothing here yet', style: TextStyle(color: Colors.white)),
        ]);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F0D13),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Text('QA ${_i + 1}/4: ${_titles[_i]}',
                style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ),
          Expanded(child: Center(child: SingleChildScrollView(child: _body()))),
        ]),
      ),
    );
  }
}
