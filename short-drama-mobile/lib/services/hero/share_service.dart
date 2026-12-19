import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/app_navigator.dart';
import '../../core/hero_config.dart';
import '../notification_deep_link.dart';

/// Share a series/episode to WeChat, WhatsApp or the system sheet.
/// The link is `<hero.share.baseUrl>/series/<id>[?ep=n]`; the app registers an
/// intent filter for it and for `com.shortdrama.watch://series/<id>` and opens
/// the series (see [HeroShareLinks.handle]).
class HeroShare {
  static String link(String seriesId, {int? episode}) {
    final base = HeroConfig.shareBase.replaceAll(RegExp(r'/+$'), '');
    return '$base/series/$seriesId${episode != null ? '?ep=$episode' : ''}';
  }

  static String message(String title, String seriesId,
      {int? episode, String? localeName}) {
    final what = episode != null ? '"$title" (Episode $episode)' : '"$title"';
    return '${HeroConfig.shareText(localeName: localeName)}: $what\n'
        '${link(seriesId, episode: episode)}';
  }

  static Future<void> toSystem(String text) =>
      SharePlus.instance.share(ShareParams(text: text));

  static Future<bool> toWhatsApp(String text) async {
    final u = Uri.parse('https://wa.me/?text=${Uri.encodeComponent(text)}');
    return launchUrl(u, mode: LaunchMode.externalApplication);
  }

  /// WeChat has no public text-share intent without its SDK and an app id, so
  /// this copies the message and opens WeChat to paste it. Returns false when
  /// WeChat is not installed.
  static Future<bool> toWeChat(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    try {
      return await launchUrl(Uri.parse('weixin://'), mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  static Future<void> showSheet(BuildContext context, {required String title, required String seriesId, int? episode}) {
    final text = message(title, seriesId, episode: episode);
    return showModalBottomSheet<void>(
      isScrollControlled: true,
      context: context,
      backgroundColor: const Color(0xFF1B1B22),
      builder: (ctx) {
        Widget tile(IconData i, String label, Future<void> Function() fn) => ListTile(
              leading: Icon(i, color: Colors.white),
              title: Text(label, style: const TextStyle(color: Colors.white)),
              onTap: () async {
                Navigator.of(ctx).pop();
                try {
                  await fn();
                } catch (_) {
                  final c = appNavigatorKey.currentContext;
                  if (c != null && c.mounted) {
                    ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('Could not open that app')));
                  }
                }
              },
            );
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
            tile(Icons.chat_bubble_rounded, 'WeChat (copies link, opens WeChat)', () async {
              final ok = await toWeChat(text);
              final c = appNavigatorKey.currentContext;
              if (c != null && c.mounted) {
                ScaffoldMessenger.of(c).showSnackBar(SnackBar(
                    content: Text(ok ? 'Link copied. Paste it in a WeChat chat.' : 'WeChat is not installed. Link copied.')));
              }
            }),
            tile(Icons.send_rounded, 'WhatsApp', () async {
              if (!await toWhatsApp(text)) await toSystem(text);
            }),
            tile(Icons.ios_share_rounded, 'More...', () => toSystem(text)),
          ])),
        );
      },
    );
  }
}

/// Maps an incoming share link to the notification deep-link opener.
class HeroShareLinks {
  /// Returns the series id for `.../series/<id>` or `com.shortdrama.watch://series/<id>`.
  static String? seriesIdOf(Uri u) {
    if (u.scheme == 'com.shortdrama.watch' && u.host == 'series' && u.pathSegments.isNotEmpty) {
      return u.pathSegments.first;
    }
    final i = u.pathSegments.indexOf('series');
    if ((u.scheme == 'https' || u.scheme == 'http') && i >= 0 && i + 1 < u.pathSegments.length) {
      return u.pathSegments[i + 1];
    }
    return null;
  }

  static Future<bool> handle(Uri u) async {
    final id = seriesIdOf(u);
    if (id == null || id.isEmpty) return false;
    // Links built by HeroShare.link() carry ?ep=n when shared from an
    // episode; until now the parameter was never read and every episode
    // link landed on the series page instead of the episode.
    final ep = int.tryParse(u.queryParameters['ep'] ?? '');
    await NotificationDeepLink.open('series:$id', episode: ep);
    return true;
  }
}
