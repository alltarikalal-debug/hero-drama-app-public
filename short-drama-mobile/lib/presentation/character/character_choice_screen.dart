import '../../widgets/hero_logo_safe_zone.dart';
import 'package:flutter/material.dart';
import '../../widgets/character_peek.dart';
import 'package:provider/provider.dart';

import '../../services/character_service.dart';
import '../../widgets/character_companion.dart';

/// Launch choice: 5 companions + Classic. The real Hero Drama logo is fixed
/// and never restyled. Reachable again from Profile > Companion.
class CharacterChoiceScreen extends StatefulWidget {
  const CharacterChoiceScreen({super.key});

  @override
  State<CharacterChoiceScreen> createState() => _CharacterChoiceScreenState();
}

class _CharacterChoiceScreenState extends State<CharacterChoiceScreen> {
  late final PageController _page;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    final cur = context.read<CharacterService>().current;
    if (cur != null) {
      final i = CharacterService.all.indexWhere((c) => c.id == cur.id);
      if (i >= 0) _index = i;
    }
    _page = PageController(viewportFraction: 0.82, initialPage: _index);
  }

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  Future<void> _pick(String id) async {
    await context.read<CharacterService>().choose(id);
    if (mounted) {
      Navigator.of(context)
          .pushNamedAndRemoveUntil('/home', (route) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final chars = CharacterService.all;
    final ch = chars[_index];
    return Scaffold(
      backgroundColor: Colors.black,
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 450),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.lerp(ch.accent, Colors.black, 0.35)!,
              Color.lerp(ch.accent, Colors.black, 0.9)!,
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 8),
              Row(children: const [
                SmartBackButton(color: Colors.white),
                Spacer(),
                HeroLogoSafeZone(height: 64),
                Spacer(),
                SizedBox(width: 48),
              ]),
              const SizedBox(height: 6),
              const Text('Choose your companion',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800)),
              const SizedBox(height: 2),
              Text('Same app, same dramas. Change anytime in Profile.',
                  style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.7),
                      fontSize: 12.5)),
              Expanded(
                child: PageView.builder(
                  controller: _page,
                  itemCount: chars.length,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemBuilder: (_, i) {
                    final c = chars[i];
                    return Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 14),
                      child: GestureDetector(
                        onTap: () => _page.animateToPage(i,
                            duration: const Duration(milliseconds: 300),
                            curve: Curves.easeOut),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(26),
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                c.accent.withValues(alpha: 0.55),
                                Colors.black.withValues(alpha: 0.55),
                              ],
                            ),
                            border: Border.all(
                                color: c.accent2.withValues(alpha: 0.6),
                                width: i == _index ? 2 : 1),
                          ),
                          child: Column(
                            children: [
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: LayoutBuilder(
                                    builder: (_, cs) => Center(
                                      child: AnimatedCharacter(
                                          character: c,
                                          pose: 'greeting',
                                          height: cs.maxHeight),
                                    ),
                                  ),
                                ),
                              ),
                              Text(c.name,
                                  style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 22,
                                      fontWeight: FontWeight.w800)),
                              const SizedBox(height: 2),
                              Text(c.tagline,
                                  style: TextStyle(
                                      color: c.accent2,
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600)),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                                child: Text(c.subtitle,
                                    textAlign: TextAlign.center,
                                    style: TextStyle(
                                        color:
                                            Colors.white.withValues(alpha: 0.75),
                                        fontSize: 12.5)),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: ch.accent,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                    ),
                    onPressed: () => _pick(ch.id),
                    child: Text('Continue with ${ch.name}',
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => _pick(CharacterService.classicId),
                child: Text('Classic mode (no companion)',
                    style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.85),
                        fontSize: 14)),
              ),
              const SizedBox(height: 6),
            ],
          ),
        ),
      ),
    );
  }
}
