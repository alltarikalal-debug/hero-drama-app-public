import '../../core/zt.dart';
import 'dart:math' as math;

import 'package:shared_preferences/shared_preferences.dart';

import '../character/character_service.dart';

/// Offline demo Arena social layer. No free text, no network. Players are
/// generated; follows, likes, emotes and gifts are stored on the device.
/// A server-backed version replaces [ArenaSocialStore] later.

// Getters, not top-level finals: zt() reads a global that only carries the
// locale after the first frame, so a final built with zt() froze in English
// on a zh build (item 132). Each access resolves against the live locale.
List<String> get kFriendNames => [
  zt('云舒', 'Yunshu'), zt('清河', 'Qinghe'), zt('落霞', 'Luoxia'), zt('星野', 'Xingye'), zt('听雪', 'Tingxue'), zt('晚风', 'Wanfeng'), zt('青梧', 'Qingwu'), zt('墨竹', 'Mozhu'), zt('流萤', 'Liuying'), zt('临风', 'Linfeng'), zt('南乔', 'Nanqiao'), zt('锦瑟', 'Jinse'),
];
List<String> get kEmotes => [zt('加油', 'Go'), zt('好看', 'Great'), zt('佩服', 'Respect'), zt('赞', 'Nice')];
List<(String, String)> get kGifts => [('star', zt('星星', 'Star')), ('lantern', zt('灯笼', 'Lantern'))];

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
  if (points >= 1500) return zt('玉', 'Jade');
  if (points >= 800) return zt('金', 'Gold');
  if (points >= 300) return zt('银', 'Silver');
  return zt('铜', 'Bronze');
}

/// A room and a theme. `members` and `weeklyEpisodes` are not reported as
/// activity anywhere the viewer can see: the house has no real members yet, so
/// the only week it can honestly show is the viewer's own.
class TeaHouse {
  const TeaHouse(this.id, this.emblem, this.name, this.members, this.weeklyEpisodes);
  final String id, emblem, name;
  final int members, weeklyEpisodes;
  static final goal = 500;
  static final maxMembers = 30;
}

/// Resolved per access, for the same reason as [kFriendNames].
List<TeaHouse> get kTeaHouses => [
  TeaHouse('t1', '🏮', zt('红灯茶馆', 'Red Lantern Tea House'), 24, 310),
  TeaHouse('t2', '🌙', zt('月下茶馆', 'Moonlit Tea House'), 18, 220),
  TeaHouse('t3', '🍃', zt('清风茶馆', 'Breeze Tea House'), 27, 405),
  TeaHouse('t4', '❄️', zt('雪岭茶馆', 'Snow Ridge Tea House'), 12, 140),
];

/// Group milestone label from pooled episodes.
String houseMilestone(int episodes) {
  if (episodes >= TeaHouse.goal) return zt('目标达成', 'Goal reached');
  if (episodes >= 250) return zt('已过半', 'Over halfway');
  return zt('进行中', 'In progress');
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
  /// The round keys one flow has settled, kept as a set rather than a
  /// single latest key: the lobby counts every slot of the day against
  /// this store, and with only the most recent key kept, a slot settled
  /// earlier in the day read as unspent and the rounds-left count
  /// over-counted. The set rides the same string pref, newline-joined —
  /// a value written by the single-key form still reads back as a
  /// one-element set. A round key embeds its day (`yyyy-M-d-<slot>`), so
  /// each mark prunes the stored set to the incoming key's day and
  /// yesterday's keys can never read as settled today.
  Set<String> _settledKeys(String pref) {
    final raw = _p.getString(pref);
    if (raw == null || raw.isEmpty) return <String>{};
    return raw.split('\n').where((k) => k.isNotEmpty).toSet();
  }

  Future<void> _markSettled(String pref, String key) {
    final day = key.substring(0, key.lastIndexOf('-'));
    final keys = _settledKeys(pref)
      ..removeWhere((k) => !k.startsWith('$day-'))
      ..add(key);
    return _p.setString(pref, keys.join('\n'));
  }

  bool roundPaid(String key) => _settledKeys('soc_round_paid').contains(key);
  Future<void> markRoundPaid(String key) =>
      _markSettled('soc_round_paid', key);

  /// The main match's own settled marker for a round slot, deliberately a
  /// different key from the social challenge's [roundPaid]. The two flows
  /// settle different things — the social challenge pays XP, the match notes
  /// the ladder factor and pays the shared-pot coins — and sharing one
  /// marker let whichever settled first silently consume the other's
  /// settlement for the same slot.
  bool matchRoundPaid(String key) =>
      _settledKeys('soc_match_round_paid').contains(key);
  Future<void> markMatchRoundPaid(String key) =>
      _markSettled('soc_match_round_paid', key);
}
