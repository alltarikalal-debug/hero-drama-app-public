import 'package:flutter/widgets.dart';

/// A sponsor / supporting brand configured in the dashboard.
class SponsorModel {
  const SponsorModel({
    required this.id,
    required this.name,
    this.logoUrl,
    this.linkUrl,
    this.area = 'both',
    this.seriesId,
    this.sortOrder = 0,
    this.body,
    this.episodeNumber,
    this.atSeconds = 0,
    this.position = 'bottom-right',
  });

  final String id;
  final String name;
  final String? logoUrl;
  final String? linkUrl;
  final String area;
  final String? seriesId;
  final int sortOrder;
  final String? body;
  final int? episodeNumber;
  final int atSeconds;
  final String position;

  factory SponsorModel.fromJson(Map<String, dynamic> j) => SponsorModel(
        id: '${j['id'] ?? ''}',
        name: '${j['name'] ?? ''}',
        logoUrl: j['logoUrl'] as String?,
        linkUrl: j['linkUrl'] as String?,
        area: '${j['area'] ?? 'both'}',
        seriesId: j['seriesId'] as String?,
        sortOrder: (j['sortOrder'] as num?)?.toInt() ?? 0,
        body: j['body'] as String?,
        episodeNumber: (j['episodeNumber'] as num?)?.toInt(),
        atSeconds: (j['atSeconds'] as num?)?.toInt() ?? 0,
        position: '${j['position'] ?? 'bottom-right'}',
      );

  /// The link as a launchable web URI (adds https:// when missing),
  /// or null when no valid http(s) link is set.
  Uri? get launchUri {
    var l = (linkUrl ?? '').trim();
    if (l.isEmpty) return null;
    if (!l.contains('://')) l = 'https://$l';
    final u = Uri.tryParse(l);
    if (u == null ||
        !(u.scheme == 'http' || u.scheme == 'https') ||
        u.host.isEmpty) {
      return null;
    }
    return u;
  }
}

/// Logo image: 'asset:path' loads from the bundle, anything else from network.
Widget sponsorLogoImage(String url,
    {BoxFit fit = BoxFit.contain,
    Widget Function(BuildContext, Object, StackTrace?)? errorBuilder}) {
  if (url.startsWith('asset:')) {
    return Image.asset(url.substring(6), fit: fit, errorBuilder: errorBuilder);
  }
  return Image.network(url, fit: fit, errorBuilder: errorBuilder);
}
