import '../../../core/zt.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../services/character/character_service.dart';
import '../../../services/drama/drama_service.dart';
import '../../../services/recommend.dart';
import '../../../widgets/gold_seal.dart';
import '../drama_navigation.dart';

/// Long-press on a poster: your character suggests something to watch next,
/// from the local seals and the demo catalogue. No network profile.
Future<void> showCharacterRecommendation(BuildContext context) async {
  String? cid;
  try {
    cid = context.read<CharacterService>().current?.id;
  } catch (_) {}
  if (cid == null) return;
  // A failed feed simply yields no recommendation (the sheet never opens);
  // the fallback is chosen here, at the call site, not inside the service.
  final list =
      (await DramaService.instance.fetchForYou(limit: 30)).valueOr(const []);
  final finished = (await SealBook.all()).toSet();
  final id = recommendFor(cid,
      [for (final s in list) RecItem(s.id.toString(), s.genreName)], finished);
  final pick = list.where((s) => s.id.toString() == id).firstOrNull;
  if (pick == null || !context.mounted) return;
  await showModalBottomSheet<void>(
      isScrollControlled: true,
    context: context,
    backgroundColor: const Color(0xFF2B2118),
    builder: (ctx) => Padding(
      padding: const EdgeInsets.all(20),
      child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(zt('${charName(cid ?? '')}推荐', '${charName(cid ?? '')} recommends'),
            style: const TextStyle(
                color: Color(0xFFE8C65A),
                fontSize: 16,
                fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Text(pick.title,
            key: const Key('rec_title'),
            style: const TextStyle(color: Colors.white, fontSize: 20)),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () {
            Navigator.of(ctx).pop();
            DramaNav.openSeries(context, pick);
          },
          child: Text(zt('去看看', 'Take a look')),
        ),
      ])),
    ),
  );
}
