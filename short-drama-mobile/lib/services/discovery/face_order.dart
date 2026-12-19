import '../../models/drama/home_section_model.dart';
import '../../models/drama/series_model.dart';

/// The owner's rule for the home/Discover face, in his own numbers: complete
/// series lead it, the ones around ten episodes follow, and a series with three
/// episodes or fewer is not on the face at all.
///
/// It is a rule about the face only. The catalogue, search, the genre lists and
/// the series pages keep every series they had, including the three-episode
/// ones. And the count is read off the series row (`episodeCount`), so a series
/// that gains episodes moves up by itself on the next fetch - there is no list
/// to edit, and nothing here names a series.
const int kFaceLeadMinEpisodes = 40;
const int kFaceMiddleMinEpisodes = 10;
const int kFaceMinEpisodes = 4;

/// The episode count the face orders by: the rows the catalogue actually holds,
/// falling back to the declared total when the payload carries no row count (an
/// older server, or a series whose episodes are not created yet). Without the
/// fallback a declared-but-not-yet-uploaded series would be read as 0 episodes
/// and thrown off the face for being short when it is not.
int faceEpisodeCount(SeriesModel s) =>
    s.episodeCount > 0 ? s.episodeCount : s.totalEpisodes;

/// 0 = 40 or more, 1 = 10 to 39, 2 = 4 to 9. Nothing below 4 has a band: it is
/// not on the face.
int faceBand(SeriesModel s) {
  final n = faceEpisodeCount(s);
  if (n >= kFaceLeadMinEpisodes) return 0;
  if (n >= kFaceMiddleMinEpisodes) return 1;
  return 2;
}

/// What the rule did: the shelf in face order, and how many series it kept off
/// the face. The count is reported rather than inferred, because a run that
/// reports 0 has not shown the exclusion working.
class FaceOrder {
  const FaceOrder(this.items, {required this.dropped});

  final List<SeriesModel> items;
  final int dropped;
}

/// Stable: within a band the incoming order is kept, so the tie-break stays the
/// one the shelf already had (the server's, or the dashboard's). Dart's sort is
/// not stable, so the original position is carried and compared explicitly.
FaceOrder orderFace(List<SeriesModel> items) {
  final kept = <(int, SeriesModel)>[];
  var dropped = 0;
  for (var i = 0; i < items.length; i++) {
    if (faceEpisodeCount(items[i]) < kFaceMinEpisodes) {
      dropped++;
      continue;
    }
    kept.add((i, items[i]));
  }
  kept.sort((a, b) {
    final byBand = faceBand(a.$2).compareTo(faceBand(b.$2));
    return byBand != 0 ? byBand : a.$1.compareTo(b.$1);
  });
  return FaceOrder([for (final e in kept) e.$2], dropped: dropped);
}

/// The whole face: every shelf ordered by the same rule, and the shelves that
/// have no series in them (a genre grid is a menu, not a shelf) left exactly as
/// they were.
class FaceSections {
  const FaceSections(this.sections, {required this.dropped});

  final List<HomeSectionModel> sections;
  final int dropped;
}

FaceSections orderFaceSections(List<HomeSectionModel> sections) {
  var dropped = 0;
  final out = <HomeSectionModel>[];
  for (final s in sections) {
    if (s.items.isEmpty) {
      out.add(s);
      continue;
    }
    final face = orderFace(s.items);
    dropped += face.dropped;
    out.add(s.withItems(face.items));
  }
  return FaceSections(out, dropped: dropped);
}

/// Refill a shelf the rule took candidates out of.
///
/// A shelf that shrinks from ten to six shrank for a reason the viewer cannot
/// see, so the shelf asks its own source for a bigger pool instead of showing
/// the gap. The target is the size the shelf was meant to be - the size the
/// server sent - not a number here, and the pool asked for doubles until the
/// shelf is whole or the source has nothing more, so nothing is tuned to
/// today's catalogue: a catalogue of three-episode series costs more rounds,
/// and a fuller one costs none.
///
/// [fetch] returns the source's own order. Anything already on the shelf is
/// skipped by id, and the result is put back through [orderFace] so the extra
/// candidates land in their band rather than after everything else.
Future<List<SeriesModel>> fillFaceShelf({
  required int target,
  required List<SeriesModel> have,
  required Future<List<SeriesModel>> Function(int limit) fetch,
  int maxPool = 200,
}) async {
  if (target <= 0) return have;
  final out = [...have];
  final seen = {for (final s in out) s.id};
  var ask = target * 2;
  while (out.length < target && ask <= maxPool) {
    final pool = await fetch(ask);
    for (final s in pool) {
      if (out.length >= target) break;
      // Only a series the rule keeps counts towards a full shelf; a pool of
      // three-episode series fills nothing however long it is.
      if (faceEpisodeCount(s) < kFaceMinEpisodes) continue;
      if (seen.add(s.id)) out.add(s);
    }
    // A short answer is the end of the source, not a reason to ask again.
    if (pool.length < ask) break;
    ask *= 2;
  }
  return orderFace(out).items;
}
