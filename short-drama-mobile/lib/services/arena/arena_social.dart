import 'dart:math' as math;

import 'package:shared_preferences/shared_preferences.dart';

import '../character_service.dart';

/// Offline demo Arena social layer. No free text, no network. Players are
/// generated; follows, likes, emotes and gifts are stored on the device.
/// A server-backed version replaces [ArenaSocialStore] later.

const kFriendNames = [
  '云舒', '清河', '落霞', '星野', '听雪', '晚风', '青梧', '墨竹', '流萤', '临风', '南乔', '锦瑟',
];
const kEmotes = ['加油', '好看', '佩服', '赞'];
const kGifts = [('star', '星星'), ('lantern', '灯笼')];

class SocialPlayer {
  const SocialPlayer(this.id, this.name, this.charId, this.power, this.streak, this.followsMe);
  final String id, name, charId;
  final int power, streak;
  final bool followsMe;
}

List<SocialPlayer> seedSocialPlayers() {
  final r = math.Random(7);
  final chars = CharacterService.all;
  return [
    for (var i = 0; i < kFriendNames.length; i++)
      SocialPlayer('f$i', kFriendNames[i], chars[r.nextInt(chars.length)].id,
          80 + r.nextInt(220), 1 + r.nextInt(30), i.isEven),
  ];
}

/// Challenge power, capped per day so it cannot be farmed.
int challengePower({required int minutes, required int episodes, required int streak, int cap = 300}) =>
    (minutes + episodes * 5 + streak * 2).clamp(0, cap);

/// Three rounds a day: 0-8h, 8-16h, 16-24h.
int roundIndex(DateTime t) => t.hour ~/ 8;
String roundKey(DateTime t) => '${t.year}-${t.month}-${t.day}-${roundIndex(t)}';

/// Opponent power for a round, deterministic.
int opponentPower(String key) => 90 + math.Random(key.hashCode & 0x7fffffff).nextInt(200);

/// Season ladder tier by points.
String seasonTier(int points) {
  if (points >= 1500) return '玉';
  if (points >= 800) return '金';
  if (points >= 300) return '银';
  return '铜';
}

class TeaHouse {
  const TeaHouse(this.id, this.emblem, this.name, this.members, this.weeklyEpisodes);
  final String id, emblem, name;
  final int members, weeklyEpisodes;
  static const goal = 500;
  static const maxMembers = 30;
}

const kTeaHouses = [
  TeaHouse('t1', '🏮', '红灯茶馆', 24, 310),
  TeaHouse('t2', '🌙', '月下茶馆', 18, 220),
  TeaHouse('t3', '🍃', '清风茶馆', 27, 405),
  TeaHouse('t4', '❄️', '雪岭茶馆', 12, 140),
];

/// Group milestone label from pooled episodes.
String houseMilestone(int episodes) {
  if (episodes >= TeaHouse.goal) return '目标达成';
  if (episodes >= 250) return '已过半';
  return '进行中';
}

/// Daily duo quest: a demo friend (picked by day) and you each finish 1 episode.
/// The friend's side is simulated offline: it counts as done from 12:00.
SocialPlayer duoPartner(DateTime day) {
  final ps = seedSocialPlayers();
  return ps[(day.day + day.month) % ps.length];
}

bool duoReady({required int myEpisodesToday, required DateTime now}) =>
    myEpisodesToday >= 1 && now.hour >= 12;

/// Co-watch bonus: XP when you finish an episode on a day a friend also did
/// (simulated). Small and capped by the caller.
const kDuoXp = 15;

class ArenaSocialStore {
  ArenaSocialStore(this._p);
  final SharedPreferences _p;
  static Future<ArenaSocialStore> open() async => ArenaSocialStore(await SharedPreferences.getInstance());

  static String dayStr(DateTime d) => '${d.year}-${d.month}-${d.day}';

  Set<String> get follows => (_p.getStringList('soc_follows') ?? []).toSet();
  Set<String> get likes => (_p.getStringList('soc_likes') ?? []).toSet();

  Future<void> toggleFollow(String id) async {
    final s = follows;
    s.contains(id) ? s.remove(id) : s.add(id);
    await _p.setStringList('soc_follows', s.toList());
  }

  Future<void> like(String id) async {
    final s = likes..add(id);
    await _p.setStringList('soc_likes', s.toList());
  }

  /// Friend = I follow them and they follow me.
  bool isFriend(SocialPlayer p) => follows.contains(p.id) && p.followsMe;

  bool _usedToday(String kind, String id, DateTime now) =>
      _p.getString('soc_${kind}_$id') == dayStr(now);

  bool canEmote(String id, DateTime now) => !_usedToday('emote', id, now);
  Future<bool> sendEmote(String id, DateTime now) async {
    if (!canEmote(id, now)) return false;
    await _p.setString('soc_emote_$id', dayStr(now));
    return true;
  }

  bool canGift(String id, DateTime now) => !_usedToday('gift', id, now);
  Future<bool> sendGift(String id, DateTime now) async {
    if (!canGift(id, now)) return false;
    await _p.setString('soc_gift_$id', dayStr(now));
    return true;
  }

  bool duoClaimed(DateTime now) => _p.getString('soc_duo') == dayStr(now);
  Future<void> claimDuo(DateTime now) => _p.setString('soc_duo', dayStr(now));

  String? get house => _p.getString('soc_house');
  Future<void> joinHouse(String? id) async =>
      id == null ? _p.remove('soc_house') : _p.setString('soc_house', id);

  String? joinedRound() => _p.getString('soc_round');
  Future<void> joinRound(String key) => _p.setString('soc_round', key);
  int get seasonPoints => _p.getInt('soc_season') ?? 0;
  Future<void> addSeason(int n) => _p.setInt('soc_season', seasonPoints + n);
  bool roundPaid(String key) => _p.getString('soc_round_paid') == key;
  Future<void> markRoundPaid(String key) => _p.setString('soc_round_paid', key);
}
