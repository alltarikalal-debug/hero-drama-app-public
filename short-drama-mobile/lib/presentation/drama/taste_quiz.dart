import '../../core/zt.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/character_service.dart';
import '../../services/engagement.dart';
import '../../services/pack_characters.dart';
import '../../widgets/pack_character.dart';

/// 5-question taste quiz. Each answer votes for a character; the winner is
/// offered as the user's world. Stored only on the device.
class TasteQuizScreen extends StatefulWidget {
  const TasteQuizScreen({super.key});
  @override
  State<TasteQuizScreen> createState() => _TasteQuizScreenState();
}

class _TasteQuizScreenState extends State<TasteQuizScreen> {
  final List<String> _votes = [];

  @override
  Widget build(BuildContext context) {
    final done = _votes.length >= kQuizQuestions.length;
    return Scaffold(
      appBar: AppBar(title: Text(zt('品味测试  Taste quiz', 'Taste quiz'))),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: done ? _result(context) : _question(),
      ),
    );
  }

  Widget _question() {
    final q = kQuizQuestions[_votes.length];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('${_votes.length + 1} / ${kQuizQuestions.length}',
          style: const TextStyle(color: Colors.white54)),
      const SizedBox(height: 10),
      Text(q.$1,
          key: const Key('quiz_question'),
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700)),
      const SizedBox(height: 18),
      for (final a in q.$2)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton(
              key: Key('quiz_${a.$2}_${_votes.length}'),
              onPressed: () => setState(() => _votes.add(a.$2)),
              child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Text(a.$1, style: const TextStyle(fontSize: 16))),
            ),
          ),
        ),
    ]);
  }

  Widget _result(BuildContext context) {
    final id = CharacterService.migrate(quizResult(_votes)) ?? '';
    final c = CharacterService.all.where((x) => x.id == id).firstOrNull;
    // Full width and centred: the block used to hug the left third.
    final figureHeight = (MediaQuery.of(context).size.height * 0.4).clamp(220.0, 420.0);
    return SizedBox(
        width: double.infinity,
        child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
      if (PackCharacters.byIdOrNull(id) != null) ...[
        PackCharacterView(
            key: ValueKey('quiz-char-$id'),
            characterId: id,
            moment: PackMoment.greeting,
            priority: true,
            height: figureHeight),
        const SizedBox(height: 10),
      ],
      Text(zt('你的世界', 'Your world'), style: TextStyle(color: c?.accent2 ?? Colors.white70)),
      const SizedBox(height: 8),
      Text(c?.name ?? id,
          key: const Key('quiz_result'),
          style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      if (c != null) Text(c.tagline, textAlign: TextAlign.center),
      const SizedBox(height: 22),
      FilledButton(
        key: const Key('quiz_choose'),
        onPressed: () async {
          try {
            await context.read<CharacterService>().choose(id);
          } catch (_) {}
          if (context.mounted) Navigator.of(context).pop();
        },
        child: const Text('Choose this world'),
      ),
      TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Keep my current world')),
    ]));
  }
}
