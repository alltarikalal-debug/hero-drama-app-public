import '../../core/zt.dart';
import '../../l10n/app_localizations.dart';

import 'package:flutter/material.dart';

import '../../theme/typography.dart';

import '../../services/trial_service.dart';
import '../character/widgets/character_peek.dart';
import '../../widgets/hero_logo_safe_zone.dart';
import '../../widgets/parallax_backdrop.dart';
import '../../services/paywall_preload_service.dart';

/// Free-trial screen, built on the delivered trial banner (parting golden
/// clouds with an empty parchment centre, so the copy sits on clean paper).
///
/// The trial window is local. It does not grant store entitlements; the note
/// at the bottom says so and the manage button goes to the real pricing page.
class TrialScreen extends StatefulWidget {
  const TrialScreen({super.key, this.now});

  /// Injected in tests so the countdown is deterministic.
  final DateTime? now;

  @override
  State<TrialScreen> createState() => _TrialScreenState();
}

class _TrialScreenState extends State<TrialScreen> {
  final _service = TrialService();
  final _scroll = ScrollController();
  final _offset = ValueNotifier<double>(0);

  TrialState _state = const TrialState();
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() => _offset.value = _scroll.offset);
    _load();
  }

  Future<void> _load() async {
    final s = await _service.read();
    if (!mounted) return;
    setState(() {
      _state = s;
      _loaded = true;
    });
  }

  Future<void> _start() async {
    final s = await _service.start(now: widget.now);
    if (!mounted) return;
    setState(() => _state = s);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).trialStarted)),
    );
  }

  @override
  void dispose() {
    _scroll.dispose();
    _offset.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    final now = widget.now ?? DateTime.now();
    final active = _state.activeAt(now);
    final left = _state.daysLeftAt(now);
    final width = MediaQuery.of(context).size.width;
    const ink = Color(0xFF3A2415);
    const gold = Color(0xFFB98A3A);

    Widget benefit(IconData icon, String title, String line) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(icon, size: 20, color: gold),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title,
                    style: const TextStyle(
                        color: ink, fontSize: 14, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(line,
                    style: TextStyle(
                        color: ink.withValues(alpha: 0.72), fontSize: 12.5, height: 1.35)),
              ]),
            ),
          ]),
        );

    return Scaffold(
      key: const ValueKey('trial-screen'),
      backgroundColor: const Color(0xFFF3E7CE),
      body: SafeArea(
        child: ListView(
          controller: _scroll,
          // Ends above the system nav bar (drawn over the app edge to edge).
          padding: EdgeInsets.fromLTRB(width * 0.05, 4, width * 0.05,
              28 + MediaQuery.viewPaddingOf(context).bottom),
          children: [
            Row(children: const [
              SmartBackButton(color: ink),
              Spacer(),
              HeroLogoSafeZone(height: 40),
            ]),
            const SizedBox(height: 6),
            // The delivered banner, kept whole as a hero card: parting golden
            // clouds with the empty parchment centre the copy sits on.
            ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: SizedBox(
                height: 172,
                child: Stack(fit: StackFit.expand, children: [
                  ParallaxBackdrop(
                    asset: 'assets/art/trial_banner.webp',
                    scroll: _offset,
                    strength: 0.3,
                    alignment: Alignment.topCenter,
                  ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0x00F3E7CE), Color(0x99F3E7CE)],
                      ),
                    ),
                  ),
                ]),
              ),
            ),
            const SizedBox(height: 14),
            // 1.1 was a line box of 66 dp for 30 sp of ink that needs 72.6 at
            // 200%: the title was cut by its own box. 1.25 gives the line box
            // the ink it asks for at any scale.
            Text(l10n.profileFreeTrial,
                style: TextStyle(
                    color: ink, fontSize: 30, fontWeight: FontWeight.w900, height: 1.25)),
            const SizedBox(height: 4),
            Text(zt('免费试用 · ${_state.days} 天', 'Free trial · ${_state.days} days'),
                style: TextStyle(
                    color: ink.withValues(alpha: 0.7),
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1)),
            const SizedBox(height: 10),
              Text(
                l10n.trialIntro,
                style: TextStyle(
                    color: ink.withValues(alpha: 0.8), fontSize: 13.5, height: 1.45),
              ),
              if (!_loaded)
                const Center(child: CircularProgressIndicator())
              else if (active) ...[
                Container(
                  key: const ValueKey('trial-status-active'),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: gold.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: gold.withValues(alpha: 0.7)),
                  ),
                  child: Row(children: [
                    const Icon(Icons.check_circle_rounded, color: gold, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        left == 1 ? l10n.trialActiveOneDay : l10n.trialActiveDays(left),
                        style: const TextStyle(
                            color: ink, fontSize: 14, fontWeight: FontWeight.w800),
                      ),
                    ),
                  ]),
                ),
                const SizedBox(height: 12),
                if (PaywallPreloadService.instance.showsUpgradeControls)
                  OutlinedButton(
                  key: const ValueKey('trial-manage'),
                  onPressed: () => Navigator.pushNamed(context, '/pricing'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: ink,
                    side: BorderSide(color: ink.withValues(alpha: 0.45)),
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: Text(l10n.trialManageSubscription),
                ),
              ] else ...[
                FilledButton(
                  key: const ValueKey('trial-start'),
                  onPressed: _start,
                  style: FilledButton.styleFrom(
                    backgroundColor: gold,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(52),
                  ),
                  child: Text(l10n.trialStart,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          fontFamily: AppType.bodyFamily,
                          fontFamilyFallback: AppType.fallback,
                          fontSize: 16,
                          fontWeight: FontWeight.w800)),
                ),
                const SizedBox(height: 10),
                if (PaywallPreloadService.instance.showsUpgradeControls)
                  TextButton(
                  key: const ValueKey('trial-see-plans'),
                  onPressed: () => Navigator.pushNamed(context, '/pricing'),
                  child: Text(l10n.trialSeePlans,
                      style: TextStyle(color: ink.withValues(alpha: 0.75))),
                ),
              ],
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                decoration: BoxDecoration(
                  color: const Color(0xE6FFFBF0),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: gold.withValues(alpha: 0.55)),
                  boxShadow: [
                    BoxShadow(
                        color: gold.withValues(alpha: 0.18),
                        blurRadius: 16,
                        offset: const Offset(0, 6)),
                  ],
                ),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(l10n.trialCoversTitle,
                      style: TextStyle(
                          color: ink.withValues(alpha: 0.85),
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.6)),
                  const SizedBox(height: 6),
                  benefit(Icons.auto_awesome_rounded, l10n.trialBenefitWorldsTitle,
                      l10n.trialBenefitWorldsBody),
                  benefit(Icons.theaters_rounded, l10n.trialBenefitCinemaTitle,
                      l10n.trialBenefitCinemaBody),
                  benefit(Icons.menu_book_rounded, l10n.trialBenefitBondTitle,
                      l10n.trialBenefitBondBody),
                ]),
              ),
              const SizedBox(height: 14),
              Text(
                l10n.trialBillingNote,
                style: TextStyle(
                    color: ink.withValues(alpha: 0.6), fontSize: 11.5, height: 1.4),
              ),
            ],
        ),
      ),
    );
  }
}
