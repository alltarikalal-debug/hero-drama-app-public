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
    return RepaintBoundary(
      key: boundaryKey,
      child: Container(
        width: 300,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFB3261E), Color(0xFF6E1410)]),
          border: Border.all(color: const Color(0xFFD9A441), width: 3),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          if (posterAsset != null)
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: Image.asset(posterAsset!, height: 320, width: 272, fit: BoxFit.cover),
            ),
          const SizedBox(height: 12),
          Text(title,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFFFFE7A8), fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(line, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 14)),
          const SizedBox(height: 10),
          Image.asset('assets/images/hero_logo.png', height: 28),
          const SizedBox(height: 4),
          const Text('www.herodramaapp.com', style: TextStyle(color: Color(0xFFFFE7A8), fontSize: 11)),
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
    builder: (ctx) => Dialog(
      backgroundColor: Colors.transparent,
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ShareCard(title: title, line: line, posterAsset: asset, boundaryKey: key),
          const SizedBox(height: 10),
          FilledButton(
            onPressed: () async {
              await shareCardImage(key, text: '$title www.herodramaapp.com');
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('分享图片'),
          ),
        ]),
      ),
    ),
  );
}
