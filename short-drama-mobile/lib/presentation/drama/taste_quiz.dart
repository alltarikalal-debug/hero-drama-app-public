import '../../core/zt.dart';
import '../../l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/character/character_service.dart';
import '../../services/engagement.dart';
import '../../services/character/pack_characters.dart';
import '../character/widgets/pack_character.dart';
import '../../widgets/app_bar_title.dart';

/// 5-question taste quiz. Each answer votes for a character; the winner is
/// offered as the user's world. Stored only on the device.
class TasteQuizScreen extends StatefulWidget {
  const TasteQuizScreen({super.key});
  @override
  State<TasteQuizScreen> createState() => _TasteQuizScreenState();
}

/// Neutral, readable answer chips: dark-grey surface, white label (about 15:1),
/// a gold border once pressed, focused or hovered. Reusable for any pick list.
final ButtonStyle kQuizChoiceStyle = OutlinedButton.styleFrom(
  backgroundColor: const Color(0xFF1C1C22),
  foregroundColor: Colors.white,
  alignment: Alignment.centerLeft,
  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
).copyWith(
  side: WidgetStateProperty.resolveWith((s) => BorderSide(
      color: s.contains(WidgetState.pressed) ||
              s.contains(WidgetState.focused) ||
              s.contains(WidgetState.hovered)
          ? const Color(0xFFFFC857)
          : const Color(0x66FFFFFF),
      width: s.contains(WidgetState.pressed) ? 2 : 1.2)),
  overlayColor: WidgetStatePropertyAll(const Color(0x33FFC857)),
);

class _TasteQuizScreenState extends State<TasteQuizScreen> {
  final List<String> _votes = [];

  @override
  Widget build(BuildContext context) {
    final done = _votes.length >= kQuizQuestions.length;
    return Scaffold(
      appBar: AppBar(
            toolbarHeight: appBarTitleHeight(context),title: appBarTitle(context, Text(zt('品味测试', 'Taste quiz')))),
      body: Padding(
        padding: const EdgeInsets.all(20),
        // The question is a Column and a 320 phone has room for four answers,
        // not five: the fifth was cut off by 12px and the quiz could not be
        // finished after question one (defect 127). Scroll it instead of
        // tightening the type.
        child: done
            ? _result(context)
            : SingleChildScrollView(child: _question()),
      ),
    );
  }

  Widget _question() {
    final q = kQuizQuestions[_votes.length];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text('${_votes.length + 1} / ${kQuizQuestions.length}',
          style: const TextStyle(color: Colors.white70, fontSize: 14)),
      const SizedBox(height: 4),
      Text(zt('点一个答案继续', 'Tap an answer to continue'),
          style: const TextStyle(color: Colors.white60, fontSize: 12)),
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
              style: kQuizChoiceStyle,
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
        child: Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).tasteQuizChooseWorld),
      ),
      TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).tasteQuizKeepWorld)),
    ]));
  }
}
