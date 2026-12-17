import 'package:flutter/material.dart';

import '../../services/paywall_preload_service.dart';
import 'pricing_page.dart';

/// The /pricing route, guarded by the one availability flag.
///
/// Closing the five upgrade controls is not the same as closing the paywall: a
/// store listing, a notification, a shared link or a stale back stack can all
/// arrive at /pricing directly. With nothing to sell this replaces itself with
/// home, so the back button still goes back to where the viewer came from
/// rather than into an empty page.
class PricingRouteGuard extends StatelessWidget {
  const PricingRouteGuard({super.key});

  @override
  Widget build(BuildContext context) {
    if (PaywallPreloadService.instance.showsUpgradeControls) {
      return const PricingPage();
    }
    return const _RedirectHome();
  }
}

class _RedirectHome extends StatefulWidget {
  const _RedirectHome();

  @override
  State<_RedirectHome> createState() => _RedirectHomeState();
}

class _RedirectHomeState extends State<_RedirectHome> {
  @override
  void initState() {
    super.initState();
    // After the first frame, so this route is on the stack and can be
    // replaced rather than pushed over.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final nav = Navigator.of(context);
      if (nav.canPop()) {
        nav.pop();
      } else {
        nav.pushReplacementNamed('/home');
      }
    });
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}
