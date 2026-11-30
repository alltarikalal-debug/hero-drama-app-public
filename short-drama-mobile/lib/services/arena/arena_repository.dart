import 'dart:math';
import 'dart:ui' as ui;


import '../character_service.dart';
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
  String get countryName => countryNames[country] ?? country;
  String get title {
    for (final c in CharacterService.all) {
      if (c.id == charId) return c.tagline;
    }
    return 'Viewer';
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

  List<ArenaPlayer> _seed() {
    final r = Random(42);
    final chars = CharacterService.all;
    return [
      for (var i = 0; i < 60; i++)
        ArenaPlayer(
          id: 'p$i',
          name: _names[i % _names.length],
          charId: chars[r.nextInt(chars.length)].id,
          level: 8 + r.nextInt(91),
          bond: r.nextInt(101),
          country: _countries[r.nextInt(_countries.length)],
          weeklyPoints: r.nextInt(900),
        ),
    ];
  }

  @override
  Future<ArenaStanding> standing(ArenaTab tab, {String? charId}) async {
    final lv = levels == null ? null : await levels!.current();
    final me = ArenaPlayer(
      id: 'me',
      name: 'You',
      charId: characterId,
      level: lv?.level ?? 1,
      bond: lv == null ? 0 : (lv.watching % 101),
      country: _country(),
      weeklyPoints: lv?.watching ?? 0,
      isMe: true,
    );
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
