import '../../l10n/app_localizations.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/typography.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../services/character/character_service.dart';
import '../character/widgets/character_companion.dart';
import '../character/widgets/character_peek.dart';
import '../../widgets/hero_logo_safe_zone.dart';

/// Watch-party lobby built on the delivered stage art: four stone pedestals
/// with the open night sky above them.
///
/// The sky is the video area and nothing is ever drawn over it. The pedestals
/// carry full-figure companions. Everything here is local: the room code and
/// the seats live on this device, there is no party server yet, and the
/// screen says so instead of pretending friends are connected.
class WatchPartyLobbyScreen extends StatefulWidget {
  const WatchPartyLobbyScreen({super.key, this.dramaTitle, this.posterAsset});

  final String? dramaTitle;
  final String? posterAsset;

  @override
  State<WatchPartyLobbyScreen> createState() => _WatchPartyLobbyScreenState();
}

class _WatchPartyLobbyScreenState extends State<WatchPartyLobbyScreen> {
  /// Pedestal centres and the top edge of the stone discs, as fractions of the
  /// stage art (measured on watchparty-stage.webp, 1672x941).
  static const List<double> _pedestalX = [0.200, 0.375, 0.575, 0.755];
  static const double _pedestalTop = 0.790;
  static const double _stageAspect = 1672 / 941;

  late final String _roomCode = _makeCode();
  final List<String?> _seats = [null, null, null, null];
  bool _started = false;

  String _makeCode() {
    const alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = math.Random(DateTime.now().microsecondsSinceEpoch);
    final body = List.generate(5, (_) => alphabet[r.nextInt(alphabet.length)]).join();
    return 'HD-$body';
  }

  void _copyCode() {
    Clipboard.setData(ClipboardData(text: _roomCode));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).watchpartyRoomCodeCopied(_roomCode))),
    );
  }

  Future<void> _pickSeat(int index, CharacterService svc) async {
    if (index == 0) return; // seat 0 is always the user's own companion
    final taken = _seats.toSet();
    final options = [
      for (final c in CharacterService.all)
        if (c.id != svc.current?.id && !taken.contains(c.id)) c
    ];
    if (options.isEmpty) return;
    final picked = await showModalBottomSheet<String>(
      context: context,
      backgroundColor: const Color(0xFF171B2A),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text((AppLocalizations.of(ctx) ?? lookupAppLocalizations(const Locale('en'))).watchpartyInviteCompanion,
                style: const TextStyle(
                    color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 12),
            Row(
              children: [
                for (final c in options)
                  Expanded(
                    child: GestureDetector(
                      key: ValueKey('invite-${c.id}'),
                      onTap: () => Navigator.pop(ctx, c.id),
                      child: Column(children: [
                        CircleAvatar(
                          radius: 26,
                          backgroundColor: c.accent.withValues(alpha: 0.35),
                          backgroundImage: AssetImage(c.avatarAsset),
                        ),
                        const SizedBox(height: 6),
                        Text(c.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white70, fontSize: 11)),
                      ]),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
          ]),
        ),
      ),
    );
    if (picked != null && mounted) setState(() => _seats[index] = picked);
  }

  void _startParty() {
    setState(() => _started = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).watchpartyLobbyReady),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    final svc = context.watch<CharacterService>();
    final me = svc.current;
    if (me != null) _seats[0] = me.id;
    final seatChars = [
      for (final id in _seats)
        if (id != null) CharacterService.all.firstWhere((c) => c.id == id),
    ];
    final width = MediaQuery.of(context).size.width;

    return Scaffold(
      key: const ValueKey('watchparty-lobby'),
      backgroundColor: const Color(0xFF0C1020),
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.fromLTRB(width * 0.04, 4, width * 0.04, 24),
          children: [
            Row(children: const [
              SmartBackButton(color: Colors.white),
              Spacer(),
              HeroLogoSafeZone(height: 36),
            ]),
            const SizedBox(height: 2),
            // At large text the name gets the whole row and the room-code
            // button stacks below it: sharing the row, the name's box is
            // 121.9 wide at 320/200% and the drama's name ellipsised there.
            ...(() {
              final bigText =
                  MediaQuery.textScalerOf(context).scale(1.0) > 1.5;
              final heading = Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                  Text(l10n.watchpartyTitle,
                      style: TextStyle(
                          color: Colors.white,
                          fontSize: 24,
                          fontWeight: FontWeight.w900)),
                  const SizedBox(height: 2),
                  // "Watch together" and the drama's name are two facts, and
                  // the name is the only content here: on one ellipsised line
                  // it was cut at 100% at both widths.
                  Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).watchTogether,
                      style:
                          const TextStyle(color: Colors.white60, fontSize: 12.5)),
                  const SizedBox(height: 2),
                  Text(widget.dramaTitle ?? (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).watchNoDrama,
                      maxLines: 2,
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600)),
                  ]);
              final code = OutlinedButton.icon(
                key: const ValueKey('party-room-code'),
                onPressed: _copyCode,
                icon: const Icon(Icons.copy_rounded, size: 15),
                label: Text(_roomCode,
                    style: const TextStyle(fontSize: 12, letterSpacing: 0.6)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: const Color(0xFFE8C65A),
                  side: const BorderSide(color: Color(0x66E8C65A)),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  visualDensity: VisualDensity.compact,
                ),
              );
              if (bigText) {
                return [
                  heading,
                  const SizedBox(height: 6),
                  Align(alignment: Alignment.centerLeft, child: code),
                ];
              }
              return [
                Row(children: [Expanded(child: heading), code]),
              ];
            })(),
            const SizedBox(height: 10),
            // ── Video area: the open sky. Nothing is drawn over it. ─────────
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Container(
                key: const ValueKey('party-video-slot'),
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: Colors.black,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0x33FFFFFF)),
                ),
                child: Stack(fit: StackFit.expand, children: [
                  if (widget.posterAsset != null)
                    Opacity(
                      opacity: 0.55,
                      child: Image.asset(widget.posterAsset!,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => const SizedBox.shrink()),
                    )
                  else
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Color(0xFF0A1533), Color(0xFF04070F)],
                        ),
                      ),
                    ),
                  Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Icon(
                        _started
                            ? Icons.graphic_eq_rounded
                            : Icons.play_circle_outline_rounded,
                        color: Colors.white.withValues(alpha: 0.85),
                        size: 44,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _started
                            ? l10n.watchpartyVideoPlaysHere
                            : l10n.watchpartyVideoArea,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.7), fontSize: 11.5),
                      ),
                    ]),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 8),
            // ── Stage with the four pedestals ──────────────────────────────
            AspectRatio(
              aspectRatio: _stageAspect,
              child: LayoutBuilder(builder: (context, c) {
                final h = c.maxHeight, w = c.maxWidth;
                return Stack(children: [
                  Positioned.fill(
                    child: Image.asset('assets/art/watchparty_stage.webp',
                        key: const ValueKey('party-stage'),
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                            const ColoredBox(color: Color(0xFF12182B))),
                  ),
                  for (var i = 0; i < 4; i++)
                    if (i < _seats.length && _seats[i] != null)
                      Positioned(
                        left: _pedestalX[i] * w - h * 0.42,
                        bottom: (1 - _pedestalTop) * h - h * 0.02,
                        child: IgnorePointer(
                          child: AnimatedCharacter(
                            character: CharacterService.all
                                .firstWhere((ch) => ch.id == _seats[i]),
                            pose: 'greeting',
                            height: h * 0.86,
                            glow: false,
                            particles: false,
                            accessories: false,
                          ),
                        ),
                      ),
                ]);
              }),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (var i = 0; i < 4; i++)
                  Expanded(
                    child: GestureDetector(
                      key: ValueKey('party-seat-$i'),
                      onTap: () => _pickSeat(i, svc),
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.06),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: _seats[i] == null
                                  ? Colors.white24
                                  : const Color(0x66E8C65A)),
                        ),
                        child: Column(children: [
                          Icon(
                            _seats[i] == null
                                ? Icons.add_circle_outline_rounded
                                : Icons.person_rounded,
                            size: 18,
                            color: _seats[i] == null
                                ? Colors.white38
                                : const Color(0xFFE8C65A),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            i == 0
                                ? l10n.watchpartyYou
                                : _seats[i] == null
                                    ? l10n.watchpartyEmptySeat
                                    : CharacterService.all
                                        .firstWhere((ch) => ch.id == _seats[i])
                                        .name
                                        .split(' ')
                                        .first,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: Colors.white70, fontSize: 10.5),
                          ),
                        ]),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const ValueKey('party-start'),
              onPressed: _startParty,
              icon: const Icon(Icons.play_arrow_rounded),
              label: Text(_started ? l10n.watchpartyPartyStarted : l10n.watchpartyStartTogether,
                  style: const TextStyle(
                      fontFamily: AppType.bodyFamily,
                      fontFamilyFallback: AppType.fallback,
                      fontSize: 15,
                      fontWeight: FontWeight.w800)),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFB98A3A),
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(50),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              l10n.watchpartyLocalLobbyNote(seatChars.length),
              style: const TextStyle(color: Colors.white38, fontSize: 11, height: 1.4),
            ),
          ],
        ),
      ),
    );
  }
}
