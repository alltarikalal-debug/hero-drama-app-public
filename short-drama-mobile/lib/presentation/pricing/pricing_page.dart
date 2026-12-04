import 'package:flutter/material.dart';

import './revenuecat_paywall_view.dart';

/// Pricing route - shows RevenueCat paywall directly
class PricingPage extends StatelessWidget {
  const PricingPage({Key? key}) : super(key: key);

  /// Leaving the paywall: pop when this page was pushed (e.g. from
  /// Profile), revealing the existing shell; replace with /home only when
  /// it is the root (the splash launch path, where replacing is correct).
  /// The old unconditional pushReplacementNamed stacked a second MainTabs
  /// shell over the first, where it could never be popped.
  void _leave(BuildContext context) {
    final nav = Navigator.of(context);
    if (nav.canPop()) {
      nav.pop();
    } else {
      nav.pushReplacementNamed('/home');
    }
  }

  @override
  Widget build(BuildContext context) {
    return RevenueCatPaywallView(
      onDismiss: () => _leave(context),
      onPurchaseComplete: () => _leave(context),
    );
  }
}
