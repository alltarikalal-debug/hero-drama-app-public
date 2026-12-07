import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One sticker the user put on the page. Coordinates are fractions of the
/// page (0..1), so the layout survives any screen size.
@immutable
class StickerPlacement {
  const StickerPlacement({
    required this.sticker,
    required this.x,
    required this.y,
    this.scale = 1.0,
  });

  /// Index into the sliced sticker sheet (0..11).
  final int sticker;
  final double x, y, scale;

  StickerPlacement copyWith({double? x, double? y, double? scale}) =>
      StickerPlacement(
        sticker: sticker,
        x: x ?? this.x,
        y: y ?? this.y,
        scale: scale ?? this.scale,
      );

  Map<String, Object?> toJson() =>
      {'s': sticker, 'x': x, 'y': y, 'k': scale};

  static StickerPlacement? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final s = raw['s'];
    final x = raw['x'];
    final y = raw['y'];
    if (s is! num || x is! num || y is! num) return null;
    final k = raw['k'];
    return StickerPlacement(
      sticker: s.toInt().clamp(0, ScrapbookStore.stickerCount - 1),
      x: x.toDouble().clamp(0.0, 1.0),
      y: y.toDouble().clamp(0.0, 1.0),
      scale: (k is num ? k.toDouble() : 1.0).clamp(0.5, 2.0),
    );
  }
}

/// The scrapbook page: three photo frames plus stickers the user placed.
class ScrapbookState {
  const ScrapbookState({this.frames = const [null, null, null], this.stickers = const []});

  /// Each frame holds a memory key: `char:<pose>` or `poster:<file>`.
  final List<String?> frames;
  final List<StickerPlacement> stickers;

  ScrapbookState copyWith({List<String?>? frames, List<StickerPlacement>? stickers}) =>
      ScrapbookState(frames: frames ?? this.frames, stickers: stickers ?? this.stickers);

  Map<String, Object?> toJson() => {
        'frames': frames,
        'stickers': [for (final s in stickers) s.toJson()],
      };

  static ScrapbookState fromJson(Map<String, Object?> j) {
    final rawFrames = j['frames'];
    final frames = <String?>[null, null, null];
    if (rawFrames is List) {
      for (var i = 0; i < 3 && i < rawFrames.length; i++) {
        final v = rawFrames[i];
        frames[i] = v is String && v.isNotEmpty ? v : null;
      }
    }
    final stickers = <StickerPlacement>[];
    final rawStickers = j['stickers'];
    if (rawStickers is List) {
      for (final raw in rawStickers) {
        final p = StickerPlacement.fromJson(raw);
        if (p != null) stickers.add(p);
      }
    }
    return ScrapbookState(frames: frames, stickers: stickers);
  }
}

/// Local store for the scrapbook page. Nothing leaves the device.
class ScrapbookStore {
  static const String key = 'scrapbook_v1';

  /// Stickers on the delivered sheet: 4 columns x 3 rows.
  static const int stickerCount = 12;

  static String stickerAsset(int i) => 'assets/art/sticker_${i.clamp(0, stickerCount - 1)}.webp';

  Future<ScrapbookState> load() async {
    try {
      final p = await SharedPreferences.getInstance();
      final raw = p.getString(key);
      if (raw == null || raw.isEmpty) return const ScrapbookState();
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return const ScrapbookState();
      return ScrapbookState.fromJson(decoded.cast<String, Object?>());
    } catch (_) {
      return const ScrapbookState();
    }
  }

  Future<void> save(ScrapbookState state) async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.setString(key, jsonEncode(state.toJson()));
    } catch (_) {}
  }
}
