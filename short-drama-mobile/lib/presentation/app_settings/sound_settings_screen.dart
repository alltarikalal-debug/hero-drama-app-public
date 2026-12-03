import '../../core/zt.dart';
import '../../widgets/danmaku_layer.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/audio_service.dart';
import '../../services/weather_service.dart';
import '../../services/night_mode_service.dart';
import '../../services/cinema_mode_service.dart';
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
        const Divider(),
        const _DanmakuSetting(),
        const _NightSetting(),
        const _CinemaSetting(),
        const _WeatherSettings(),
      ]),
    );
  }
}

class _NightSetting extends StatelessWidget {
  const _NightSetting();
  @override
  Widget build(BuildContext context) {
    final n = NightModeService.instance..load();
    return ListenableBuilder(
      listenable: n,
      builder: (context, _) => SwitchListTile(
        key: const ValueKey('night-switch'),
        title: Text(zt('Night reading mode (夜读)', 'Night reading mode')),
        subtitle: const Text('Larger, calmer subtitles for late evening'),
        value: n.enabled,
        onChanged: n.setEnabled,
      ),
    );
  }
}

class _CinemaSetting extends StatelessWidget {
  const _CinemaSetting();
  @override
  Widget build(BuildContext context) {
    final n = CinemaModeService.instance..load();
    return ListenableBuilder(
      listenable: n,
      builder: (context, _) => SwitchListTile(
        key: const ValueKey('cinema-switch'),
        title: Text(zt('Cinema mode (影院模式)', 'Cinema mode')),
        subtitle: const Text('Open episodes with controls hidden and no flying comments'),
        value: n.enabled,
        onChanged: n.setEnabled,
      ),
    );
  }
}

class _DanmakuSetting extends StatelessWidget {
  const _DanmakuSetting();

  @override
  Widget build(BuildContext context) {
    final d = DanmakuService.instance;
    return ListenableBuilder(
      listenable: d,
      builder: (context, _) => SwitchListTile(
        key: const ValueKey('danmaku-switch'),
        title: Text(zt('Flying comments (弹幕)', 'Flying comments')),
        subtitle: const Text('A few preset emoji and phrases drift over the video. No typing, no chat'),
        value: d.enabled,
        onChanged: d.setEnabled,
      ),
    );
  }
}

class _WeatherSettings extends StatelessWidget {
  const _WeatherSettings();

  @override
  Widget build(BuildContext context) {
    final w = WeatherService.instance;
    return ListenableBuilder(
      listenable: w,
      builder: (context, _) => Column(children: [
        SwitchListTile(
          key: const ValueKey('wx-switch'),
          title: const Text('Weather events'),
          subtitle: const Text('Rain, clouds and more, your character reacts. Never over video'),
          value: w.enabled,
          onChanged: w.setEnabled,
        ),
        SwitchListTile(
          key: const ValueKey('calm-switch'),
          title: const Text('Calm mode'),
          subtitle: const Text('Ambient sound only, no animation'),
          value: w.calm,
          onChanged: w.setCalm,
        ),
        if (w.enabled) ...[
          Row(children: [
            const Padding(padding: EdgeInsets.symmetric(horizontal: 16), child: Text('Frequency')),
            Expanded(
              child: SegmentedButton<int>(
                key: const ValueKey('wx-freq'),
                segments: const [
                  ButtonSegment(value: 1, label: Text('Rare')),
                  ButtonSegment(value: 2, label: Text('Normal')),
                  ButtonSegment(value: 3, label: Text('Often')),
                ],
                selected: {w.frequency},
                onSelectionChanged: (s) => w.setFrequency(s.first),
              ),
            ),
          ]),
          Wrap(spacing: 8, children: [
            for (final k in WxKind.values)
              ActionChip(
                key: ValueKey('wx-preview-${k.name}'),
                label: Text('Preview ${WeatherService.label[k] ?? k.name}'),
                onPressed: () {
                  w.trigger(k);
                  Navigator.of(context).maybePop();
                },
              ),
          ]),
        ],
      ]),
    );
  }
}
