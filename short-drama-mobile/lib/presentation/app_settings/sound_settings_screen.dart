import '../../widgets/danmaku_layer.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/media/audio_service.dart';
import '../../services/media/weather_service.dart';
import '../../l10n/app_localizations.dart';
import '../../services/night_mode_service.dart';
import '../../services/cinema_mode_service.dart';
import '../character/widgets/character_peek.dart';
import '../../widgets/app_bar_title.dart';

/// D4 hardening (V2 audit): never force-unwrap the localization lookup on
/// the settings path — fall back to English via the generated lookup when
/// the active locale lacks ARB coverage.
AppLocalizations _safeL10n(BuildContext context) =>
    AppLocalizations.of(context) ??
    lookupAppLocalizations(const Locale('en'));


/// Music and sound-effect volume and mute. Music never plays during video.
class SoundSettingsScreen extends StatelessWidget {
  const SoundSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = _safeL10n(context);
    AudioService a;
    try {
      a = context.watch<AudioService>();
    } catch (_) {
      return Scaffold(
          appBar: AppBar(
            toolbarHeight: appBarTitleHeight(context),leading: const SmartBackButton(), title: appBarTitle(context, Text(l10n.profileSound))),
          body: Center(child: Text(l10n.soundNotAvailable)));
    }
    return Scaffold(
      appBar: AppBar(
            toolbarHeight: appBarTitleHeight(context),leading: const SmartBackButton(), title: appBarTitle(context, Text(l10n.profileSound))),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        SwitchListTile(
          key: const ValueKey('music-switch'),
          title: Text(l10n.soundMusic),
          subtitle: Text(l10n.soundMusicSubtitle),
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
          title: Text(l10n.soundEffects),
          subtitle: Text(l10n.soundEffectsSubtitle),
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
    final l10n = _safeL10n(context);
    final n = NightModeService.instance..load();
    return ListenableBuilder(
      listenable: n,
      builder: (context, _) => SwitchListTile(
        key: const ValueKey('night-switch'),
        title: Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).soundNightReading),
        subtitle: Text(l10n.soundNightSubtitle),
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
    final l10n = _safeL10n(context);
    final n = CinemaModeService.instance..load();
    return ListenableBuilder(
      listenable: n,
      builder: (context, _) => SwitchListTile(
        key: const ValueKey('cinema-switch'),
        title: Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).soundCinema),
        subtitle: Text(l10n.soundCinemaSubtitle),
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
    final l10n = _safeL10n(context);
    final d = DanmakuService.instance;
    return ListenableBuilder(
      listenable: d,
      builder: (context, _) => SwitchListTile(
        key: const ValueKey('danmaku-switch'),
        title: Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).soundDanmaku),
        subtitle: Text(l10n.soundDanmakuSubtitle),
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
    final l10n = _safeL10n(context);
    final w = WeatherService.instance;
    return ListenableBuilder(
      listenable: w,
      builder: (context, _) => Column(children: [
        SwitchListTile(
          key: const ValueKey('wx-switch'),
          title: Text(l10n.soundWeatherEvents),
          subtitle: Text(l10n.soundWeatherSubtitle),
          value: w.enabled,
          onChanged: w.setEnabled,
        ),
        SwitchListTile(
          key: const ValueKey('calm-switch'),
          title: Text(l10n.soundCalmMode),
          subtitle: Text(l10n.soundCalmSubtitle),
          value: w.calm,
          onChanged: w.setCalm,
        ),
        if (w.enabled) ...[
          Row(children: [
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(l10n.soundFrequency)),
            Expanded(
              child: SegmentedButton<int>(
                key: const ValueKey('wx-freq'),
                segments: [
                  ButtonSegment(value: 1, label: Text(l10n.soundFreqRare)),
                  ButtonSegment(value: 2, label: Text(l10n.soundFreqNormal)),
                  ButtonSegment(value: 3, label: Text(l10n.soundFreqOften)),
                ],
                selected: {w.frequency},
                onSelectionChanged: (s) => w.setFrequency(s.first),
              ),
            ),
          ]),
          Wrap(spacing: 8, children: [
            for (final k in WxKind.values)
              // A Wrap cannot shrink a chip that is wider than itself, and
              // these labels are localized weather names: capped so a long one
              // ellipsizes inside its chip instead of running past the sheet
              // at large text.
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 260),
                child: ActionChip(
                  key: ValueKey('wx-preview-${k.name}'),
                  label: Text(
                      l10n.soundPreviewKind(
                          WeatherService.label[k] ?? k.name),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  onPressed: () {
                    w.trigger(k);
                    Navigator.of(context).maybePop();
                  },
                ),
              ),
          ]),
        ],
      ]),
    );
  }
}
