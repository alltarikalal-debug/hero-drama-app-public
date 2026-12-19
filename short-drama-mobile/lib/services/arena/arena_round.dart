/// The server's answer to `GET /arena/opponents`.
///
/// That endpoint does two jobs: it deals this round's opponent and it issues
/// the match that `POST /arena/matches/settle` will accept. The pairing is the
/// server's, not the client's - it looks for a real player in the same round
/// and level band, answers `pairKind: 'real'` when it finds one, resumes a
/// pairing made while the player was away, and only falls back to the seeded
/// cast when nobody is waiting, which it labels `pairKind: 'simulated'`.
///
/// The app used to read this payload as a loose map and pick its opponent by
/// name, which cannot work for a real pairing: the name on screen came from the
/// local cast, so a real opponent matched nothing, the round went local-only,
/// and it paid nothing. Worse, the "simulated" line was unconditional, so a
/// real player was shown as a fake one.
class ArenaRound {
  const ArenaRound({
    required this.roundKey,
    required this.pairKind,
    required this.opponents,
    this.waiting = false,
    this.resumed = false,
    this.disabled = false,
  });

  final String roundKey;

  /// 'real' or 'simulated'. Anything unrecognised reads as simulated, because
  /// the label has to err toward telling the player the opponent is not live.
  final String pairKind;

  final List<ArenaOpponent> opponents;

  /// Nobody was waiting, so the cast was dealt and a later arrival may still
  /// pair with this player in the same round.
  final bool waiting;

  /// A pairing another player made while this one was away.
  final bool resumed;

  /// The arena is switched off in the dashboard.
  final bool disabled;

  bool get isReal => pairKind == 'real';

  /// The opponent this round is played against: the first one the server sent.
  /// Null when the payload carries none, which the caller must treat as "no
  /// round" rather than inventing an opponent.
  ArenaOpponent? get opponent =>
      opponents.isEmpty ? null : opponents.first;

  /// The issued row under [name], for a screen that already showed that name.
  /// Null when the server did not deal that opponent, which means the round
  /// cannot be settled: a different opponent is a different round.
  ArenaOpponent? byName(String name) {
    final want = name.trim().toLowerCase();
    for (final o in opponents) {
      if (o.name.trim().toLowerCase() == want) return o;
    }
    return null;
  }

  static ArenaRound fromJson(Map<String, dynamic> json) {
    final raw = json['opponents'];
    final rows = <ArenaOpponent>[];
    if (raw is List) {
      for (final o in raw) {
        if (o is Map) rows.add(ArenaOpponent.fromJson(Map<String, dynamic>.from(o)));
      }
    }
    final kind = (json['pairKind'] as String?)?.trim().toLowerCase();
    return ArenaRound(
      roundKey: (json['roundKey'] as String?)?.trim() ?? '',
      pairKind: kind == 'real' ? 'real' : 'simulated',
      opponents: rows,
      waiting: json['waiting'] == true,
      resumed: json['resumed'] == true,
      disabled: json['disabled'] == true,
    );
  }
}

class ArenaOpponent {
  const ArenaOpponent({
    required this.id,
    required this.name,
    this.charId,
    this.level = 0,
    this.country,
    this.weeklyPoints = 0,
    this.simulated = true,
    this.finalPower,
  });

  final String id;
  final String name;
  final String? charId;
  final int level;
  final String? country;
  final int weeklyPoints;

  /// Whether this row is a simulated opponent. Defaults to true: a row that
  /// does not say is not evidence of a real player.
  final bool simulated;

  /// The power the round walks up to, as the server issued it.
  ///
  /// Null when the payload does not carry it. The server settles against the
  /// figure it stored when it dealt the match, so a client-side guess can end
  /// the bar on a win the payout then calls a loss: the caller must treat null
  /// as "the server did not say", not as zero.
  final int? finalPower;

  static ArenaOpponent fromJson(Map<String, dynamic> json) {
    return ArenaOpponent(
      id: '${json['id'] ?? ''}',
      name: '${json['name'] ?? ''}',
      charId: json['charId'] as String?,
      level: (json['level'] as num?)?.toInt() ?? 0,
      country: json['country'] as String?,
      weeklyPoints: (json['weeklyPoints'] as num?)?.toInt() ?? 0,
      simulated: json['simulated'] != false,
      finalPower: (json['finalPower'] as num?)?.toInt(),
    );
  }
}
