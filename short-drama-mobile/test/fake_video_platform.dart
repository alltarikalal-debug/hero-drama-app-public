// A fake video_player platform for the audit harness.
//
// The real plugin does not exist in a widget test, so the player falls into its
// load-failure branch and the control layer never renders. This fake reports a
// successful initialisation at a fixed size and duration and lets the harness
// choose the reported playback position, so the player draws its real control
// layer over a black surface and its geometry can be measured.
//
// It proves layout only. It does not prove behaviour: the fake is what is being
// tested, so anything about playback over time belongs on the emulator.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

class FakeVideoPlayerPlatform extends VideoPlayerPlatform {
  FakeVideoPlayerPlatform({
    this.duration = const Duration(seconds: 95),
    this.size = const Size(1280, 720),
    this.failCreate = false,
  });

  /// When true the platform refuses to create a player, which is the real
  /// branch a device takes when the stream cannot be opened.
  final bool failCreate;

  final Duration duration;
  final Size size;

  Duration position = Duration.zero;
  bool playing = false;
  final Map<int, StreamController<VideoEvent>> _events = {};
  int _nextId = 1;

  @override
  Future<void> init() async {}

  @override
  Future<void> dispose(int textureId) async {
    await _events.remove(textureId)?.close();
  }

  int _create() {
    if (failCreate) {
      throw PlatformException(code: 'VideoError', message: 'fake create failed');
    }
    final id = _nextId++;
    // Single-subscription, like the real event channel: a broadcast controller
    // would drop the initialised event because the player subscribes after
    // create returns.
    final ctl = StreamController<VideoEvent>();
    _events[id] = ctl;
    // Emit initialised on the next microtask so the controller is listening.
    scheduleMicrotask(() {
      if (!ctl.isClosed) {
        ctl.add(VideoEvent(
          eventType: VideoEventType.initialized,
          duration: duration,
          size: size,
        ));
      }
    });
    return id;
  }

  @override
  Future<int?> create(DataSource dataSource) async => _create();

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async => _create();

  @override
  Stream<VideoEvent> videoEventsFor(int textureId) =>
      _events[textureId]?.stream ?? const Stream<VideoEvent>.empty();

  @override
  Future<void> setLooping(int textureId, bool looping) async {}

  @override
  Future<void> play(int textureId) async {
    playing = true;
  }

  @override
  Future<void> pause(int textureId) async {
    playing = false;
  }

  @override
  Future<void> setVolume(int textureId, double volume) async {}

  @override
  Future<void> setPlaybackSpeed(int textureId, double speed) async {}

  @override
  Future<void> seekTo(int textureId, Duration pos) async {
    position = pos;
  }

  @override
  Future<Duration> getPosition(int textureId) async => position;

  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}

  @override
  Widget buildView(int textureId) => const ColoredBox(color: Colors.black);
}
