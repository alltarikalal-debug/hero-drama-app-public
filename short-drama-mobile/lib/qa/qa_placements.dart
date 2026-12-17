import 'dart:async';

import 'package:flutter/material.dart';

import '../services/character/pack_characters.dart';
import '../presentation/character/widgets/character_companion.dart';
import '../presentation/character/widgets/character_peek.dart';
import '../presentation/character/widgets/pack_character.dart';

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
  int _c = 0;
  bool _blank = false;
  static const _chars = ['thunder', 'viper', 'frost', 'blaze', 'luna'];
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
    PackCharacters.qaOverride = _chars[0];
    _t = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted) return;
      // One blank frame first so the previous animation releases its claim.
      setState(() => _blank = true);
      Future.delayed(const Duration(milliseconds: 150), () {
        if (!mounted) return;
        setState(() {
          _blank = false;
          _i = (_i + 1) % _titles.length;
          if (_i == 0) _c = (_c + 1) % _chars.length;
          PackCharacters.qaOverride = _chars[_c];
        });
      });
    });
  }

  @override
  void dispose() {
    PackCharacters.qaOverride = null;
    _t?.cancel();
    super.dispose();
  }

  Widget _body() {
    if (_blank) return const SizedBox(height: 300);
    switch (_i) {
      case 0:
        return CharacterBanner(key: ValueKey('b$_c'), pose: 'greeting', height: 140);
      case 1:
        return CharacterBanner(
            key: ValueKey('r$_c'),
            pose: 'celebrate',
            height: 140,
            message: 'Keep your streak going to open the chest.');
      case 2:
        return SizedBox(
          height: 300,
          child: Stack(children: [
            Positioned(
              left: 0,
              bottom: 0,
              child: CharacterPeek(
                  key: ValueKey('p$_c'),
                  line: 'Welcome back', pose: 'greeting', height: 150),
            ),
          ]),
        );
      default:
        return Column(children: [
          PackCharacterView(key: ValueKey('s$_c'), moment: PackMoment.sad, height: 200),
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
            child: Text('QA ${_chars[_c]} ${_i + 1}/4: ${_titles[_i]}',
                style: const TextStyle(color: Colors.white70, fontSize: 12)),
          ),
          Expanded(child: Center(child: SingleChildScrollView(child: _body()))),
        ]),
      ),
    );
  }
}
