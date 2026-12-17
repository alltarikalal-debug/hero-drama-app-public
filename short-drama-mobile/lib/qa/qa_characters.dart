import 'dart:async';

import 'package:flutter/material.dart';

import '../services/character/pack_characters.dart';
import '../presentation/character/widgets/pack_character.dart';

/// QA ONLY (`QA_START_ROUTE=/qa-characters`, never a shipping route): plays
/// every pack character through all ten moments, 3 s each, with the name of
/// the character and moment on screen, so each can be recorded as its own
/// video (5 characters x 10 moments = 150 s).
class QaCharacters extends StatefulWidget {
  const QaCharacters({super.key});

  @override
  State<QaCharacters> createState() => _QaCharactersState();
}

class _QaCharactersState extends State<QaCharacters> {
  static const _chars = ['thunder', 'viper', 'frost', 'blaze', 'luna'];
  int _n = 0;
  bool _blank = false;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    PackCharacters.qaOverride = _chars[0];
    _t = Timer.periodic(const Duration(seconds: 3), (_) {
      if (!mounted) return;
      setState(() => _blank = true);
      Future.delayed(const Duration(milliseconds: 150), () {
        if (!mounted) return;
        setState(() {
          _blank = false;
          _n = (_n + 1) % (_chars.length * PackMoment.values.length);
          PackCharacters.qaOverride = _chars[_n ~/ PackMoment.values.length];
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

  @override
  Widget build(BuildContext context) {
    final c = _chars[_n ~/ PackMoment.values.length];
    final m = PackMoment.values[_n % PackMoment.values.length];
    return Scaffold(
      backgroundColor: const Color(0xFF0F0D13),
      body: SafeArea(
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.all(14),
            child: Text('${c.toUpperCase()}  /  ${m.name}  (${_n % 10 + 1}/10)',
                style: const TextStyle(color: Colors.white, fontSize: 16)),
          ),
          Expanded(
            child: Center(
              child: _blank
                  ? const SizedBox.shrink()
                  : PackCharacterView(
                      key: ValueKey('c$_n'),
                      moment: m,
                      characterId: c,
                      height: 420,
                    ),
            ),
          ),
        ]),
      ),
    );
  }
}
