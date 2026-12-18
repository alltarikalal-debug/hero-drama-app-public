import 'dart:math';
import 'dart:ui' as ui;

import '../api/api_client.dart';


import '../character/character_service.dart';
import '../character/pack_characters.dart';
import '../level_service.dart';

class ArenaPlayer {
  const ArenaPlayer({
    required this.id,
    required this.name,
    required this.charId,
    required this.level,
    required this.bond,
    required this.country,
    required this.weeklyPoints,
    this.isMe = false,
  });
  final String id, name;
  final String? charId; // null = Classic user without a character
  final int level, bond, weeklyPoints;
  final String country; // ISO 3166 alpha-2
  final bool isMe;

  String get flag => countryFlag(country);

  /// The country as the app can name it, or null when it cannot. The payload
  /// carries an ISO code and no name of its own, and the app keeps one map of
  /// names, in English: under any other interface language the honest answer is
  /// no name at all rather than an English one in the middle of a Chinese row.
  String? countryNameFor(String languageCode) =>
      languageCode == 'en' ? countryNames[country] : null;

  /// The character's own tagline, or null when this player has none. The word
  /// shown in its place is the interface's, so it is chosen at the row, in the
  /// interface language, and never baked in here.
  String? get characterTitle {
    // The title belongs to the character actually drawn for this player.
    final pack = PackCharacters.taglineOf(charId);
    if (pack != null) return pack;
    for (final c in CharacterService.all) {
      if (c.id == charId) return c.tagline;
    }
    return null;
  }
}

class ArenaStanding {
  const ArenaStanding(this.top, this.me, this.myRank, this.total);
  final List<ArenaPlayer> top;
  final ArenaPlayer me;
  final int myRank, total;
}

enum ArenaTab { weekly, overall, character }

String countryFlag(String iso) {
  if (iso.length != 2) return '';
  final a = iso.toUpperCase().codeUnits;
  return String.fromCharCodes([0x1F1E6 + a[0] - 65, 0x1F1E6 + a[1] - 65]);
}

const Map<String, String> countryNames = {
  'EG': 'Egypt', 'SA': 'Saudi Arabia', 'AE': 'UAE', 'US': 'United States',
  'BR': 'Brazil', 'IN': 'India', 'ID': 'Indonesia', 'TR': 'Turkey',
  'FR': 'France', 'DE': 'Germany', 'JP': 'Japan', 'KR': 'South Korea',
  'MX': 'Mexico', 'NG': 'Nigeria', 'MA': 'Morocco', 'CN': 'China',
  'JO': 'Jordan', 'DZ': 'Algeria', 'GB': 'United Kingdom', 'ES': 'Spain',
};

/// Abstract so a server-backed repository can replace the local one later.
abstract class ArenaRepository {
  Future<ArenaStanding> standing(ArenaTab tab, {String? charId});
}

/// Local seeded data. STUB: no server, players are generated. Replace with a
/// network repository in the backend phase.
class LocalArenaRepository implements ArenaRepository {
  LocalArenaRepository({this.levels, this.characterId, this.myCountry});
  final LevelService? levels;
  final String? characterId;
  final String? myCountry;

  static const _names = [
    'Kairo', 'Layla', 'Yassine', 'Omar', 'Rami', 'Sara', 'Hana', 'Ali',
    'Mona', 'Zaid', 'Noor', 'Karim', 'Dina', 'Tariq', 'Lina', 'Sami',
    'Maya', 'Adel', 'Reem', 'Fadi', 'Aya', 'Hadi', 'Salma', 'Walid',
    'Jana', 'Ziad', 'Rana', 'Bassem', 'Lubna', 'Ehab', 'Nada', 'Majid',
    'Dalia', 'Hazem', 'Yara', 'Nabil', 'Farah', 'Idris', 'Mira', 'Osama',
  ];
  static const _countries = [
    'EG', 'SA', 'AE', 'US', 'BR', 'IN', 'ID', 'TR', 'FR', 'DE', 'JP', 'KR',
    'MX', 'NG', 'MA', 'CN', 'JO', 'DZ',
  ];

  String _country() {
    if (myCountry != null && myCountry!.length == 2) return myCountry!.toUpperCase();
    final cc = ui.PlatformDispatcher.instance.locale.countryCode;
    return (cc != null && cc.length == 2) ? cc.toUpperCase() : 'EG';
  }

  static List<ArenaPlayer> _seed() {
    final r = Random(42);
    final chars = CharacterService.all;
    return [
      for (var i = 0; i < 60; i++)
        ArenaPlayer(
          id: 'p$i',
          name: _names[i % _names.length],
          charId: chars[r.nextInt(chars.length)].id,
          // Points, level and bond fall together with rank. Drawn
          // independently, the board read as a bug: #1 at Lv 8 above #16 at
          // Lv 93. The jitter never exceeds the step, so the order holds.
          weeklyPoints: 900 - i * 14 - r.nextInt(6),
          level: (95 - i).clamp(8, 99),
          bond: (100 - i).clamp(0, 100),
          country: _countries[r.nextInt(_countries.length)],
        ),
    ];
  }

  @override
  Future<ArenaStanding> standing(ArenaTab tab, {String? charId}) async {
    final lv = levels == null ? null : await levels!.current();
    final me = ArenaPlayer(
      id: 'me',
      // The row prints the interface's word for "you" when isMe is set, so the
      // payload carries no English word of its own.
      name: '',
      charId: characterId,
      level: lv?.level ?? 1,
      bond: lv == null ? 0 : (lv.watching % 101),
      country: _country(),
      weeklyPoints: lv?.watching ?? 0,
      isMe: true,
    );
    return rank(tab, charId, me);
  }

  /// Pure ranking over the seeded players plus [me] (also used by the offline API).
  static ArenaStanding rank(ArenaTab tab, String? charId, ArenaPlayer me) {
    var all = [..._seed(), me];
    if (tab == ArenaTab.character) {
      all = all.where((p) => p.charId == charId).toList();
      if (!all.contains(me)) all.add(me);
    }
    int score(ArenaPlayer p) =>
        tab == ArenaTab.weekly ? p.weeklyPoints : p.level * 1000 + p.bond;
    all.sort((a, b) => score(b).compareTo(score(a)));
    return ArenaStanding(all, me, all.indexOf(me) + 1, all.length);
  }
}

extension ArenaPlayerJson on ArenaPlayer {
  /// Server response shape for one leaderboard row.
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'charId': charId,
        'level': level,
        'bond': bond,
        'country': country,
        'weeklyPoints': weeklyPoints,
        'isMe': isMe,
      };

  static ArenaPlayer fromJson(Map<String, dynamic> j) => ArenaPlayer(
        id: '${j['id']}',
        name: '${j['name'] ?? 'Player'}',
        charId: j['charId'] as String?,
        level: (j['level'] as num?)?.toInt() ?? 1,
        bond: (j['bond'] as num?)?.toInt() ?? 0,
        country: '${j['country'] ?? 'EG'}',
        weeklyPoints: (j['weeklyPoints'] as num?)?.toInt() ?? 0,
        isMe: j['isMe'] == true,
      );
}

/// The Arena data source the screen uses. All network goes through
/// [ApiClient]: GET /arena/standing?tab=&charId=. With no server address (or
/// no such route on the server) the offline layer answers with the same shape
/// from [LocalArenaRepository]'s seeded players, so the screen never changes.
/// The `me*` query values only feed that offline layer; a real server knows
/// the player from the auth token.
class ApiArenaRepository implements ArenaRepository {
  ApiArenaRepository({this.levels, this.characterId, this.myCountry});
  final LevelService? levels;
  final String? characterId;
  final String? myCountry;

  @override
  Future<ArenaStanding> standing(ArenaTab tab, {String? charId}) async {
    final lv = levels == null ? null : await levels!.current();
    try {
      final d = await ApiClient.instance.get('/arena/standing', query: {
        'tab': tab.name,
        if (charId != null) 'charId': charId,
        'meChar': characterId ?? '',
        'meLevel': lv?.level ?? 1,
        'meWatching': lv?.watching ?? 0,
        if (myCountry != null) 'meCountry': myCountry,
      });
      final top = [for (final r in (d['top'] as List? ?? const [])) ArenaPlayerJson.fromJson(Map<String, dynamic>.from(r as Map))];
      final me = ArenaPlayerJson.fromJson(Map<String, dynamic>.from(d['me'] as Map));
      return ArenaStanding(top, me, (d['myRank'] as num?)?.toInt() ?? 1, (d['total'] as num?)?.toInt() ?? top.length);
    } catch (_) {
      // Last resort so the screen is never empty or red.
      return LocalArenaRepository(levels: levels, characterId: characterId, myCountry: myCountry).standing(tab, charId: charId);
    }
  }
}
