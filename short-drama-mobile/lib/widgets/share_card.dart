import '../l10n/app_localizations.dart';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Share card: a red and gold poster image (no login, WeChat friendly).
/// Uses the Hero logo and the user's own poster only.
class ShareCard extends StatelessWidget {
  const ShareCard({super.key, required this.title, required this.line, this.posterAsset, this.boundaryKey});
  final String title, line;
  final String? posterAsset;
  final GlobalKey? boundaryKey;

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF2B1B10);
    return RepaintBoundary(
      key: boundaryKey,
      child: SizedBox(
        width: 320,
        height: 480,
        child: Stack(fit: StackFit.expand, children: [
          Image.asset('assets/art/share_frame.webp',
              key: const ValueKey('share-frame'),
              fit: BoxFit.fill,
              errorBuilder: (_, __, ___) =>
                  const ColoredBox(color: Color(0xFFB3261E))),
          Padding(
            padding: const EdgeInsets.fromLTRB(40, 40, 40, 38),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Image.asset('assets/images/hero_logo.png', height: 30),
              const SizedBox(height: 8),
              if (posterAsset != null)
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.asset(posterAsset!, height: 200, width: 150, fit: BoxFit.cover),
                ),
              const SizedBox(height: 8),
              Text(title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: ink, fontSize: 21, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(line,
                  textAlign: TextAlign.center,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: ink, fontSize: 13)),
              const SizedBox(height: 8),
              const Text('www.herodramaapp.com',
                  style: TextStyle(color: Color(0xFF8A1C14), fontSize: 11, fontWeight: FontWeight.w700)),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// Renders the card behind [key] to a PNG and opens the share sheet.
Future<void> shareCardImage(GlobalKey key, {String text = ''}) async {
  final b = key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
  if (b == null) return;
  final img = await b.toImage(pixelRatio: 3);
  final data = await img.toByteData(format: ui.ImageByteFormat.png);
  if (data == null) return;
  final dir = await getTemporaryDirectory();
  final f = File('${dir.path}/hero_share_card.png');
  await f.writeAsBytes(data.buffer.asUint8List());
  await SharePlus.instance.share(ShareParams(files: [XFile(f.path)], text: text));
}

/// Preview dialog: shows the card and shares it as an image.
Future<void> showShareCardDialog(BuildContext context,
    {required String title, required String line, String? poster}) {
  final key = GlobalKey();
  final asset = (poster != null && poster.startsWith('asset:')) ? poster.substring(6) : null;
  return showDialog<void>(
    context: context,
    builder: (ctx) {
      final l10n =
          AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'));
      return Dialog(
        backgroundColor: Colors.transparent,
        child: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            // The card is a fixed 320x480 poster: that is the shape the
            // exported PNG is designed at, and the RepaintBoundary has to keep
            // it. On a 320-wide phone the dialog's default inset leaves 240,
            // and a bare SizedBox was clamped to 240 wide with its 480 height
            // intact, so BoxFit.fill squashed the frame art to 0.75x across.
            // FittedBox scales the whole card down uniformly instead, so the
            // art keeps its proportions at every width and the capture is
            // still 320x480.
            FittedBox(
              fit: BoxFit.contain,
              child: ShareCard(
                  title: title, line: line, posterAsset: asset, boundaryKey: key),
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: () async {
                await shareCardImage(key, text: '$title www.herodramaapp.com');
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: Text(l10n.shareImage),
            ),
          ]),
        ),
      );
    },
  );
}
