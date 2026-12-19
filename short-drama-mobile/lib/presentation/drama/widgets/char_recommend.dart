import '../../../core/zt.dart';
import '../../../l10n/app_localizations.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../services/character/character_service.dart';
import '../../../services/drama/drama_service.dart';
import '../../../services/recommend.dart';
import '../../../widgets/gold_seal.dart';
import '../../../widgets/top_toast.dart';
import '../drama_navigation.dart';

/// Long-press on a poster: your character suggests something to watch next,
/// from the local seals and the demo catalogue. No network profile.
Future<void> showCharacterRecommendation(BuildContext context) async {
  String? cid;
  try {
    cid = context.read<CharacterService>().current?.id;
  } catch (_) {}
  // Defect 172b: this used to return here when no character was chosen, which
  // is the whole of Classic mode - the control looked pressable and did
  // nothing. It now picks either way: the sheet drops the character's name but
  // still opens on a series.
  final l10n = (AppLocalizations.of(context) ??
      lookupAppLocalizations(const Locale('en')));
  // A failed feed yields no recommendation, so say so rather than doing
  // nothing at all (the fallback is chosen here, at the call site).
  final list =
      (await DramaService.instance.fetchForYou(limit: 30)).valueOr(const []);
  if (!context.mounted) return;
  if (list.isEmpty) {
    showAppToastInfo(context, l10n.discoverNothingToPlay);
    return;
  }
  final finished = (await SealBook.all()).toSet();
  final pick = pickForViewer(
    items: [for (final s in list) RecItem(s.id.toString(), s.genreName)],
    characterId: cid,
    finished: finished,
  );
  if (pick == null || !context.mounted) return;
  final chosen = list.where((s) => s.id.toString() == pick.id).firstOrNull;
  if (chosen == null) return;
  await showModalBottomSheet<void>(
      isScrollControlled: true,
    context: context,
    backgroundColor: const Color(0xFF2B2118),
    builder: (ctx) {
      final l10n = AppLocalizations.of(ctx) ??
          lookupAppLocalizations(const Locale('en'));
      return Padding(
        padding: const EdgeInsets.all(20),
      child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(
            cid == null
                ? l10n.charRecommendPicksForYou
                : l10n.charRecommendByName(charName(cid)),
            style: const TextStyle(
                color: Color(0xFFE8C65A),
                fontSize: 16,
                fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text(chosen.title,
            key: const Key('rec_title'),
            style: const TextStyle(color: Colors.white, fontSize: 20)),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () {
            Navigator.of(ctx).pop();
            DramaNav.openSeries(context, chosen);
          },
          child: Text(l10n.charRecommendTakeALook),
        ),
      ])),
      );
    });
}
