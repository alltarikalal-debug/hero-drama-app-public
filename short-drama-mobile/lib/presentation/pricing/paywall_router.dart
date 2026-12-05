import 'package:flutter/material.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import 'variants/paywall_1_scaffold.dart';

/// The paywall. A single layout ships: paywall 1 (bento hero + social proof,
/// rendered by CustomPaywallScaffold). The former variant switch and its six
/// dormant scaffolds were removed in the U1 cleanup.
class PaywallRouter extends StatelessWidget {
  const PaywallRouter({
    super.key,
    required this.offering,
    this.onDismiss,
    this.onProUnlocked,
    required this.onPurchaseCompleted,
  });

  final Offering offering;
  final VoidCallback? onDismiss;
  final VoidCallback? onProUnlocked;
  final Future<void> Function(CustomerInfo customerInfo, StoreTransaction txn)
      onPurchaseCompleted;

  @override
  Widget build(BuildContext context) {
    return Paywall1Scaffold(
      args: PaywallScaffoldArgs(
        offering: offering,
        onDismiss: onDismiss,
        onProUnlocked: onProUnlocked,
        onPurchaseCompleted: onPurchaseCompleted,
      ),
    );
  }
}

class PaywallScaffoldArgs {
  const PaywallScaffoldArgs({
    required this.offering,
    this.onDismiss,
    this.onProUnlocked,
    required this.onPurchaseCompleted,
  });

  final Offering offering;
  final VoidCallback? onDismiss;
  final VoidCallback? onProUnlocked;
  final Future<void> Function(CustomerInfo customerInfo, StoreTransaction txn)
      onPurchaseCompleted;
}
