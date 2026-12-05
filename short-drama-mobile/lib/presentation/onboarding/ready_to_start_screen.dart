import 'package:flutter/material.dart';

import 'onboarding_router.dart';

export 'onboarding_router.dart';

/// Entry point for the onboarding flow (a single layout; see
/// [OnboardingRouter]).
class ReadyToStartScreen extends StatelessWidget {
  const ReadyToStartScreen({super.key});

  @override
  Widget build(BuildContext context) => const OnboardingRouter();
}
