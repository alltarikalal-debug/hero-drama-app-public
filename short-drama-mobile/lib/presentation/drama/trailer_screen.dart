import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../l10n/app_localizations.dart';
import '../../services/media/video_controller_factory.dart';
import '../../theme/app_theme.dart';

/// The trailer, on its own screen.
///
/// `SeriesModel.trailerUrl` has been carried by the catalogue since the model
/// was written and no screen ever played it, so a trailer an operator uploaded
/// reached nothing: the field was real and the feature was not. This is the
/// screen. It plays the URL the series carries, full width, with the same close
/// control the player uses, and it says plainly when the URL will not load
/// instead of leaving a black rectangle the viewer cannot tell from a crash.
class TrailerScreen extends StatefulWidget {
  const TrailerScreen({super.key, required this.title, required this.trailerUrl});

  final String title;
  final String trailerUrl;

  static Future<void> open(BuildContext context,
      {required String title, required String trailerUrl}) {
    return Navigator.of(context).push(MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/trailer'),
      fullscreenDialog: true,
      builder: (_) => TrailerScreen(title: title, trailerUrl: trailerUrl),
    ));
  }

  @override
  State<TrailerScreen> createState() => _TrailerScreenState();
}

class _TrailerScreenState extends State<TrailerScreen> {
  VideoPlayerController? _c;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final url = widget.trailerUrl.trim();
    if (url.isEmpty) {
      setState(() => _failed = true);
      return;
    }
    try {
      final c = videoControllerFor(url);
      _c = c;
      await c.initialize();
      if (!mounted) return;
      setState(() {});
      await c.play();
      // A trailer is a preview, not a watch: it stops at the end rather than
      // rolling into anything else.
      c.addListener(() {
        final v = c.value;
        if (v.isInitialized && !v.isPlaying && v.position >= v.duration) {
          if (mounted) setState(() {});
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  void _close() => Navigator.of(context).maybePop();

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final ready = c != null && c.value.isInitialized;
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: ready
                  ? GestureDetector(
                      key: const Key('trailer_video'),
                      onTap: () {
                        if (c.value.isPlaying) {
                          c.pause();
                        } else {
                          c.play();
                        }
                        setState(() {});
                      },
                      child: Center(
                        child: AspectRatio(
                          aspectRatio: c.value.aspectRatio == 0
                              ? 16 / 9
                              : c.value.aspectRatio,
                          child: VideoPlayer(c),
                        ),
                      ),
                    )
                  : Center(
                      child: _failed
                          ? Padding(
                              key: const Key('trailer_failed'),
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                (AppLocalizations.of(context) ??
                                        lookupAppLocalizations(
                                            const Locale('en')))
                                    .trailerUnavailable,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                    color: Colors.white70, fontSize: 15),
                              ),
                            )
                          : const SizedBox(
                              key: Key('trailer_loading'),
                              width: 34,
                              height: 34,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                    ),
            ),
            Positioned(
              top: 8,
              left: 8,
              child: Material(
                color: Colors.black54,
                shape: const CircleBorder(),
                child: IconButton(
                  key: const Key('trailer_close'),
                  icon: const Icon(Icons.close_rounded, color: Colors.white),
                  tooltip: (AppLocalizations.of(context) ??
                          lookupAppLocalizations(const Locale('en')))
                      .a11yClose,
                  onPressed: _close,
                ),
              ),
            ),
            if (ready)
              Positioned(
                left: 12,
                right: 12,
                bottom: 12,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (AppLocalizations.of(context) ??
                              lookupAppLocalizations(const Locale('en')))
                          .seriesTrailer,
                      style: TextStyle(
                          color: AppTheme.accentBlue,
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.2),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 15,
                          fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
