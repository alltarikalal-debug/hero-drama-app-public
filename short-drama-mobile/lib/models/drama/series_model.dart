import 'package:flutter/material.dart';

import '../../core/genre_names.dart';
import '../../core/media_url.dart';
import '../../core/zt.dart';

/// A short-drama series (multi-episode vertical drama).
/// PREVIEW ONLY: while the catalogue has no country data, every series gets a
/// stable pseudo-random flag (seeded by its id, so it never reshuffles) so the
/// badge can be judged visually. Flags are NOT real nationalities. Set to
/// false once real `country` data exists; explicit data always wins.
const bool kDemoRandomFlags = false;

const List<String> kDemoCountries = [
  'CN', 'IN', 'KR', 'JP', 'BR', 'MX', 'AR', 'CO', 'NG', 'ZA',
  'EG', 'KE', 'US', 'TR', 'TH', 'ID', 'CL', 'GH',
];

/// Stable (FNV-1a) pick from [kDemoCountries] for a series id.
String demoCountryFor(String id) {
  var h = 0x811c9dc5;
  for (final u in id.codeUnits) {
    h ^= u;
    h = (h * 0x01000193) & 0xFFFFFFFF;
  }
  return kDemoCountries[h % kDemoCountries.length];
}

class SeriesModel {
  final String id;
  final String slug;
  final String title;
  final String? synopsis;
  final String? tagline;

  /// ISO country of origin (e.g. CN, KR), from the catalogue's `country`
  /// field. Null when the data does not say; no flag is shown then.
  final String? country;
  final String? coverImageUrl;
  final String? heroImageUrl;

  /// Whether the catalogue has a cover for this series. The server sends it
  /// (`hasCover`) because a cover can be missing while the row still carries a
  /// stale URL; absent, it is derived from the URL so an older payload behaves
  /// exactly as it did.
  final bool hasCover;

  /// `incomplete`: true when the series has no cover or no playable episode.
  /// Muse is importing series that have episodes and no art, so a tile for one
  /// of these must draw the deliberate placeholder rather than the broken-image
  /// fallback - "art not here yet" is a different message from "this app is
  /// broken", and only one of them is true.
  final bool incomplete;
  final String? trailerUrl;
  final String? gradientStart;
  final String? gradientEnd;
  final String? genreId;
  final String? genreName;

  /// The same genre in Chinese, when the payload carries it. The catalogue's
  /// genre rows have a Chinese name (genreJson sends genreNameZh), so a tile on
  /// a Chinese screen can say 复仇 where the English name says "Revenge" - the
  /// label is the catalogue's, not a table in the app.
  final String? genreNameZh;
  final int? releaseYear;
  final int totalEpisodes;

  /// How many episode rows the catalogue actually holds for this series.
  /// `totalEpisodes` is what the series is declared to have and can legitimately
  /// run ahead of what is uploaded, so the row count travels beside it (server:
  /// seriesJson). An older payload has no such key: it reads 0, and anything
  /// that needs a real count falls back to [totalEpisodes].
  final int episodeCount;
  final int totalSeasons;
  final String language;
  final List<String> dubLanguages;

  /// The language already burned into the picture of this series' episodes
  /// ('en', 'tr', 'ru'), or null when the frame is clean. The server measures
  /// it frame by frame (docs/BURNED-IN.md). The player reads it twice: the
  /// caption band moves clear of the burned strip, and an English burn means
  /// the English track is not what the player opens with, because that would
  /// draw a second English line over the one already in the picture.
  final String? burnedInLanguage;
  final bool isVipOnly;
  final bool isExclusive;
  final bool isNew;
  final bool isHot;
  final bool isCompleted;
  final bool isDubbed;
  final int likeCount;
  final double ratingAvg;
  final int ratingCount;
  final int rankScore;
  final bool isFeatured;

  /// Trial set: a short run of real, locally bundled episodes rather than a
  /// synthetic catalogue entry. Marked plainly wherever the series appears.
  final bool trialSet;
  final int sortOrder;
  final List<String> tags;

  const SeriesModel({
    required this.id,
    required this.slug,
    required this.title,
    this.synopsis,
    this.tagline,
    this.country,
    this.coverImageUrl,
    this.heroImageUrl,
    this.hasCover = true,
    this.incomplete = false,
    this.trailerUrl,
    this.gradientStart,
    this.gradientEnd,
    this.genreId,
    this.genreName,
    this.genreNameZh,
    this.releaseYear,
    this.totalEpisodes = 0,
    this.episodeCount = 0,
    this.totalSeasons = 1,
    this.language = 'en',
    this.dubLanguages = const [],
    this.burnedInLanguage,
    this.isVipOnly = false,
    this.isExclusive = false,
    this.isNew = false,
    this.isHot = false,
    this.isCompleted = true,
    this.isDubbed = false,
    this.likeCount = 0,
    this.ratingAvg = 0,
    this.ratingCount = 0,
    this.rankScore = 0,
    this.isFeatured = false,
    this.trialSet = false,
    this.sortOrder = 0,
    this.tags = const [],
  });

  /// Interface language: 'zh' or 'en'. Anything else is treated as English.
  /// Lists show the Chinese title in the zh UI and the English title otherwise;
  /// `titleAr` stays in the data for the dashboard but is never shown here.
  static String preferredLang = 'en';

  static String _pickTitle(Map<String, dynamic> json) {
    String? v(String k) {
      final x = json[k];
      return x is String && x.trim().isNotEmpty ? x : null;
    }

    final base = (json['title'] ?? '') as String;
    if (preferredLang == 'zh') return v('titleZh') ?? v('titleEn') ?? base;
    return v('titleEn') ?? base;
  }

  /// Only the three codes the server measured are accepted. Anything else is
  /// treated as a clean frame, so a code this build does not know cannot move
  /// the caption band to a place nobody has looked at.
  static String? _burnedInLanguage(Object? raw) {
    if (raw is! String) return null;
    final v = raw.trim().toLowerCase();
    return const {'en', 'tr', 'ru'}.contains(v) ? v : null;
  }

  factory SeriesModel.fromJson(Map<String, dynamic> json) {
    // genre may arrive nested as `Genre: { name: ... }` from a join,
    // or as a flat `genreName` field from the web API.
    String? genreName;
    String? genreNameZh;
    final genre = json['Genre'] ?? json['genre'];
    if (genre is Map) {
      genreName = genre['name'] as String?;
      genreNameZh = (genre['genreNameZh'] ?? genre['nameZh'] ?? genre['name_zh']) as String?;
    }
    genreName ??= json['genreName'] as String?;
    genreNameZh ??= (json['genreNameZh'] ?? json['nameZh'] ?? json['name_zh']) as String?;

    List<String> tags = const [];
    final rawTags = json['SeriesTag'] ?? json['tags'];
    if (rawTags is List) {
      tags = rawTags
          .map((e) {
            if (e is String) return e;
            if (e is Map) return (e['tag']?.toString() ?? '');
            return e.toString();
          })
          .where((t) => t.isNotEmpty)
          .toList();
    }

    return SeriesModel(
      id: json['id'] as String,
      slug: (json['slug'] ?? '') as String,
      title: SeriesModel._pickTitle(json),
      synopsis: json['synopsis'] as String?,
      tagline: json['tagline'] as String?,
      country: ((json['country'] as String?)?.trim().toUpperCase().isNotEmpty ?? false)
          ? (json['country'] as String).trim().toUpperCase()
          : (kDemoRandomFlags ? demoCountryFor(json['id'] as String) : null),
      coverImageUrl: rewriteMediaUrl(json['coverImageUrl'] as String?),
      heroImageUrl: rewriteMediaUrl(json['heroImageUrl'] as String?),
      hasCover: (json['hasCover'] as bool?) ??
          ((rewriteMediaUrl(json['coverImageUrl'] as String?) ?? '').isNotEmpty),
      incomplete: (json['incomplete'] as bool?) ?? false,
      trailerUrl: rewriteMediaUrl(json['trailerUrl'] as String?),
      gradientStart: json['gradientStart'] as String?,
      gradientEnd: json['gradientEnd'] as String?,
      genreId: json['genreId'] as String?,
      genreName: genreName,
      genreNameZh: genreNameZh,
      releaseYear: json['releaseYear'] as int?,
      totalEpisodes: (json['totalEpisodes'] as int?) ?? 0,
      episodeCount: (json['episodeCount'] as int?) ?? 0,
      totalSeasons: (json['totalSeasons'] as int?) ?? 1,
      language: (json['language'] as String?) ?? 'en',
      burnedInLanguage: _burnedInLanguage(json['burnedInLanguage']),
      dubLanguages: (json['dubLanguages'] as List?)
              ?.map((e) => e.toString())
              .where((e) => e.isNotEmpty)
              .toList() ??
          const [],
      isVipOnly: (json['isVipOnly'] as bool?) ?? false,
      isExclusive: (json['isExclusive'] as bool?) ?? false,
      isNew: (json['isNew'] as bool?) ?? false,
      isHot: (json['isHot'] as bool?) ?? false,
      isCompleted: (json['isCompleted'] as bool?) ?? true,
      isDubbed: (json['isDubbed'] as bool?) ?? false,
      likeCount: (json['likeCount'] as num?)?.toInt() ?? 0,
      ratingAvg: (json['ratingAvg'] as num?)?.toDouble() ?? 0,
      ratingCount: (json['ratingCount'] as num?)?.toInt() ?? 0,
      rankScore: (json['rankScore'] as int?) ?? 0,
      isFeatured: (json['isFeatured'] as bool?) ?? false,
      trialSet: json['trialSet'] == true,
      sortOrder: (json['sortOrder'] as int?) ?? 0,
      tags: tags,
    );
  }

  /// Best image for a poster tile (falls back to hero).
  String? get posterUrl => coverImageUrl ?? heroImageUrl;

  /// True when a tile should draw the deliberate placeholder instead of trying
  /// to load art: the row has no cover and no hero to fall back on.
  ///
  /// This reads `hasCover` and nothing else. It must never read `incomplete`:
  /// that flag means "no cover OR no playable episode", and 85 of the 100 rows
  /// in a discover page carry it because the metadata-only catalogue has no
  /// episodes yet. A tile that badged off it would mark most of the catalogue
  /// as coming soon and the app would look empty. `incomplete` stays internal;
  /// the missing play button already says the rest.
  bool get needsPlaceholderArt => !hasCover || posterUrl == null;

  /// Best image for a wide banner (falls back to cover).
  String? get bannerUrl => heroImageUrl ?? coverImageUrl;

  /// Metadata line: "Romance · 60 EP" in English, "爱情 · 60 集" in Chinese.
  ///
  /// Both halves go through the localised helpers: the genre through the same
  /// map the Home chips read, the count through the same "集" the poster tiles
  /// use. This line used to be built here in English, which is how the detail
  /// hero printed "Werewolf · 3 EP" while the chip above it said 狼人.
  String get metaLine => metaLineIn(ZT.code == 'zh');

  /// The same line in an explicit language, for a widget that knows which one it
  /// is drawing. The getter above answers from the process-wide code, which can
  /// disagree with the screen; a caller holding a context passes the truth, and
  /// the genre comes from the catalogue's own Chinese name when it has one.
  String metaLineIn(bool zh) {
    final parts = <String>[];
    if (genreName != null && genreName!.isNotEmpty) {
      parts.add(genreLabelFrom(name: genreName, nameZh: genreNameZh, zh: zh));
    }
    if (totalEpisodes > 0) {
      parts.add(zh ? '$totalEpisodes 集' : '$totalEpisodes EP');
    }
    return parts.join(' · ');
  }

  Color? get gradientStartColor => _parseHexColor(gradientStart);
  Color? get gradientEndColor => _parseHexColor(gradientEnd);
}

/// Compact number formatting: 4_821_000 → "4.8M".
String formatCount(int value) {
  if (value >= 1000000) {
    final m = value / 1000000;
    return '${m.toStringAsFixed(m >= 10 ? 0 : 1)}M';
  }
  if (value >= 1000) {
    final k = value / 1000;
    return '${k.toStringAsFixed(k >= 10 ? 0 : 1)}K';
  }
  return '$value';
}

Color? _parseHexColor(String? hex) {
  if (hex == null || hex.isEmpty) return null;
  var value = hex.replaceFirst('#', '').trim();
  if (value.length == 6) value = 'FF$value';
  final parsed = int.tryParse(value, radix: 16);
  return parsed == null ? null : Color(parsed);
}
