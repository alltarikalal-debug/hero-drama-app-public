import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';


import '../../services/api/api_client.dart';
import '../../services/app_config_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/world_theme.dart';

Color _cw(Color classic, Color world) =>
    WorldTheme.accent == null ? classic : world;

/// Round 4: branded maintenance screen.
///
/// Shown two ways, both loop-free:
///  - Splash routes here (replacement) when GET /config reports
///    maintenanceMode at launch.
///  - ApiClient's global 503 MAINTENANCE hook pushes it on top of whatever
///    the user was doing when maintenance starts mid-session.
///
/// Retry re-fetches /config (the one endpoint exempt from the maintenance
/// gate). When the flag has cleared, Retry exits the screen: pop when it
/// was pushed over a live stack, or restart the normal flow from splash
/// when it is the root. While the flag is still on, Retry stays put and
/// says so — it never navigates in a circle.
///
/// [recheckMaintenance] / [onCleared] are injectable for widget tests; in
/// production they default to the real config re-check and navigation.
class MaintenanceScreen extends StatefulWidget {
  const MaintenanceScreen({super.key, this.recheckMaintenance, this.onCleared});

  /// Returns true when maintenance is STILL on after re-checking.
  final Future<bool> Function()? recheckMaintenance;

  /// Called instead of the default navigation once maintenance clears.
  final VoidCallback? onCleared;

  @override
  State<MaintenanceScreen> createState() => _MaintenanceScreenState();
}

class _MaintenanceScreenState extends State<MaintenanceScreen> {
  bool _checking = false;
  bool _stillDown = false;

  /// True only once a re-check has proven maintenance is over. Until then
  /// the build's PopScope refuses every pop — including Android back —
  /// because this screen is a server-side kill switch: escaping it left
  /// the user in an app whose requests all 503, and the ApiClient latch
  /// does not re-fire the gate during the same episode.
  bool _cleared = false;

  Future<bool> _defaultRecheck() async {
    await AppConfigService.instance.load();
    return AppConfigService.instance.maintenanceMode;
  }

  Future<void> _onRetry() async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _stillDown = false;
    });
    var stillDown = true;
    try {
      stillDown = await (widget.recheckMaintenance ?? _defaultRecheck)();
    } catch (_) {
      stillDown = true; // a failed re-check means we cannot prove it cleared
    }
    if (!mounted) return;
    if (stillDown) {
      setState(() {
        _checking = false;
        _stillDown = true;
      });
      return;
    }
    // Maintenance cleared: release the ApiClient latch so a future
    // maintenance episode can route here again, then leave. The exit is
    // deferred one frame so PopScope's canPop flips to true first —
    // until then it would veto this pop as well as the back button.
    ApiClient.instance.clearMaintenanceLatch();
    final onCleared = widget.onCleared;
    if (onCleared != null) {
      onCleared();
      return;
    }
    setState(() => _cleared = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final nav = Navigator.of(context);
      if (nav.canPop()) {
        nav.pop();
      } else {
        nav.pushReplacementNamed('/');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    final message = AppConfigService.instance.maintenanceMessage;
    // At 200% the decorative icon costs 120 px (92 circle plus its 28 gap),
    // which is more than the line of copy it pushes under the fold. Above 1.5
    // it goes: the screen's job at that size is the message and the one button,
    // and the copy must not need a scroll to be read in full. The scroll stays
    // as the safety net for anything beyond 2.0.
    final showIcon = MediaQuery.textScalerOf(context).scale(1.0) <= 1.5;
    // Kill switch: no way out via Android back while maintenance is on.
    // _onRetry flips _cleared (and defers its exit one frame) once a
    // re-check proves the flag is off.
    return PopScope(
      canPop: _cleared,
      child: Scaffold(
        backgroundColor: const Color(0xFF0A0A0A),
        body: SafeArea(
          // The stack is taller than a phone screen at 200% text, and this is
          // the one screen a user cannot leave: an overflow here is a broken
          // page on top of a broken app. The content scrolls when it does not
          // fit and stays centred when it does. The retry button does not
          // scroll, because it is the only action on the screen and a pinned
          // button means there is nothing left to find.
          child: Column(
            children: [
              Flexible(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (showIcon) ...[
                          Container(
                            width: 92,
                            height: 92,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: _cw(const Color(0xFFFF4D6D), AppTheme.accentBlue).withValues(alpha: 0.14),
                            ),
                            child: Icon(
                              Icons.build_circle_outlined,
                              size: 48,
                              color: _cw(const Color(0xFFFF4D6D), AppTheme.accentBlue),
                            ),
                          ),
                          const SizedBox(height: 28),
                        ],
                        const Text(
                          'HERO DRAMA',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 3.2,
                          ),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          l10n.maintenanceTitle,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 26,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          (message != null && message.isNotEmpty)
                              ? message
                              : l10n.maintenanceDefaultMessage,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: Color(0xFFB0B0B0),
                            fontSize: 15,
                            height: 1.55,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(32, 16, 32, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      // A minimum, not a fixed height: the retry label has to be able
                      // to take a second line at 200% rather than be clipped inside a
                      // 52px box.
                      child: ElevatedButton(
                        key: const ValueKey('maintenance-retry'),
                        onPressed: _checking ? null : _onRetry,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _cw(const Color(0xFFFF4D6D), AppTheme.accentBlue),
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(50),
                          ),
                          minimumSize: const Size.fromHeight(52),
                        ),
                        child: _checking
                            ? const SizedBox(
                                width: 22,
                                height: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.4,
                                  color: Colors.white,
                                ),
                              )
                            : Text(
                                l10n.retry,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                      ),
                    ),
                    if (_stillDown) ...[
                      const SizedBox(height: 16),
                      Text(
                        l10n.maintenanceStillDown,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Color(0xFF909090), fontSize: 13),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
