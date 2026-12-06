import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/character/character_service.dart';
import 'bubble_layer.dart';
import '../theme/world_theme.dart';

/// The series poster bubbles, mounted for every viewer.
///
/// They used to be part of the Worlds layer: Classic mode skipped them
/// entirely. The layer reads the catalogue, not the character - its only tie to
/// the character system is CharacterPeek.visible, which pauses bubbles while a
/// character overlay is on screen - so there was nothing character-specific to
/// default and Classic now gets the same bubbles (owner report).
///
/// The world colour still follows the chosen character; Classic keeps the
/// neutral palette, because WorldTheme.set(null, null) is what Classic already
/// did before this widget existed.
class PosterBubbles extends StatelessWidget {
  const PosterBubbles({super.key});

  @override
  Widget build(BuildContext context) {
    final chars = context.watch<CharacterService>();
    final ch = chars.isClassic ? null : chars.current;
    WorldTheme.set(ch?.id, ch?.accent);
    return const BubbleLayer();
  }
}
