import 'package:flutter/material.dart';

import 'variants/onboarding_variants.dart';

/// The onboarding flow. A single layout ships: onboarding 1 (the original
/// 4-page flow). The former variant switch and its four dormant scaffolds
/// were removed in the U1 cleanup.
class OnboardingRouter extends StatelessWidget {
  const OnboardingRouter({super.key});

  @override
  Widget build(BuildContext context) {
    return const Onboarding1Scaffold();
  }
}
