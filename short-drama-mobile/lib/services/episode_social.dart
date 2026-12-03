import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One comment the viewer wrote on an episode.
class EpisodeComment {
  const EpisodeComment(this.text, this.at);
  final String text;
  final DateTime at;
}

/// Likes and comments the viewer made on episodes. Stored on this device only
/// (no server), so the counts are the viewer's own: 1 like at most and as many
/// comments as they wrote. Persisted so they survive a restart.
class EpisodeSocial extends ChangeNotifier {
  EpisodeSocial._();
  static final EpisodeSocial instance = EpisodeSocial._();
  static const _likesKey = 'episode_likes_v1';
  static const _commentsKey = 'episode_comments_v1';
  static const maxCommentLength = 80;

  final Set<String> _liked = {};
  final Map<String, List<EpisodeComment>> _comments = {};
  bool _loaded = false;

  Future<void> load() async {
    if (_loaded) return;
    _loaded = true;
    try {
      final p = await SharedPreferences.getInstance();
      _liked.addAll(p.getStringList(_likesKey) ?? const []);
      final raw = p.getString(_commentsKey);
      if (raw != null) {
        final m = jsonDecode(raw) as Map<String, dynamic>;
        m.forEach((k, v) {
          _comments[k] = [
            for (final e in (v as List))
              EpisodeComment((e as Map)['t'] as String,
                  DateTime.fromMillisecondsSinceEpoch(e['at'] as int)),
          ];
        });
      }
    } catch (_) {}
    notifyListeners();
  }

  bool isLiked(String episodeId) => _liked.contains(episodeId);
  int likeCount(String episodeId) => _liked.contains(episodeId) ? 1 : 0;
  List<EpisodeComment> commentsOf(String episodeId) =>
      List.unmodifiable(_comments[episodeId] ?? const []);
  int commentCount(String episodeId) => _comments[episodeId]?.length ?? 0;

  /// Sets the like and returns true when it changed.
  Future<bool> setLiked(String episodeId, bool v) async {
    final changed = v ? _liked.add(episodeId) : _liked.remove(episodeId);
    if (!changed) return false;
    notifyListeners();
    await _save();
    return true;
  }

  /// Adds a comment (trimmed, capped). Returns it, or null when empty.
  Future<EpisodeComment?> addComment(String episodeId, String raw) async {
    var t = raw.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (t.isEmpty) return null;
    if (t.length > maxCommentLength) t = t.substring(0, maxCommentLength);
    final c = EpisodeComment(t, DateTime.now());
    (_comments[episodeId] ??= []).add(c);
    notifyListeners();
    await _save();
    return c;
  }

  Future<void> _save() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setStringList(_likesKey, _liked.toList());
      await p.setString(
          _commentsKey,
          jsonEncode({
            for (final e in _comments.entries)
              e.key: [
                for (final c in e.value)
                  {'t': c.text, 'at': c.at.millisecondsSinceEpoch}
              ]
          }));
    } catch (_) {}
  }
}
