import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/audio_service.dart';
import '../../widgets/character_peek.dart';

/// Music and sound-effect volume and mute. Music never plays during video.
class SoundSettingsScreen extends StatelessWidget {
  const SoundSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    AudioService a;
    try {
      a = context.watch<AudioService>();
    } catch (_) {
      return Scaffold(
          appBar: AppBar(leading: const SmartBackButton(), title: const Text('Sound')),
          body: const Center(child: Text('Sound is not available')));
    }
    return Scaffold(
      appBar: AppBar(leading: const SmartBackButton(), title: const Text('Sound')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        SwitchListTile(
          key: const ValueKey('music-switch'),
          title: const Text('Music'),
          subtitle: const Text('Plays while browsing, never during video'),
          value: !a.musicMuted,
          onChanged: (v) => a.setMusicMuted(!v),
        ),
        Slider(
          key: const ValueKey('music-slider'),
          value: a.musicVolume,
          onChanged: a.musicMuted ? null : (v) => a.setMusicVolume(v),
        ),
        const Divider(),
        SwitchListTile(
          key: const ValueKey('sfx-switch'),
          title: const Text('Sound effects'),
          subtitle: const Text('Taps, tabs, equip and level-up sounds'),
          value: !a.sfxMuted,
          onChanged: (v) {
            a.setSfxMuted(!v);
            if (v) a.sfx('success');
          },
        ),
        Slider(
          key: const ValueKey('sfx-slider'),
          value: a.sfxVolume,
          onChanged: a.sfxMuted ? null : (v) => a.setSfxVolume(v),
          onChangeEnd: (_) => a.sfx('tap'),
        ),
      ]),
    );
  }
}
