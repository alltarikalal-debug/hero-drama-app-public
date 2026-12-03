import 'package:flutter/material.dart';

import '../presentation/app_settings/app_settings.dart';
import '../presentation/auth/login_screen.dart';
import '../presentation/qa/qa_placements.dart';
import '../presentation/qa/qa_weather.dart';
import '../presentation/qa/qa_characters.dart';
import '../presentation/qa/qa_effects.dart';
import '../presentation/qa/qa_posters.dart';
import '../presentation/qa/qa_start_screen.dart';
import '../presentation/legal/legal_screens.dart';
import '../presentation/legal/legal_extra.dart';
import '../presentation/maintenance/maintenance_screen.dart';
import '../presentation/onboarding/ready_to_start_screen.dart';
import '../presentation/pricing/pricing_page.dart';
import '../presentation/scrapbook/scrapbook_screen.dart';
import '../presentation/splash_screen/splash_screen.dart';
import '../presentation/main_tabs/main_tabs.dart';
import '../presentation/trial/trial_screen.dart';
import '../presentation/watchparty/watchparty_lobby_screen.dart';

/// QA ONLY: which screen `QA_START_SCREEN` asked for. Empty in shipping builds.
const String qaStartScreenName = String.fromEnvironment('QA_START_SCREEN');

class AppRoutes {
  static const String initial = '/';
  static const String splash = '/splash-screen';
  static const String home = '/home';
  static const String appSettings = '/app-settings';
  static const String pricing = '/pricing';
  static const String mainTabs = '/main-tabs';
  static const String readyToStart = '/ready-to-start';
  static const String login = '/login';
  static const String maintenance = '/maintenance';
  static const String trial = '/trial';
  static const String watchParty = '/watch-party';
  static const String scrapbook = '/scrapbook';

  /// QA only, opened by QA_START_ROUTE; nothing in the app navigates here.
  static const String qaPlacements = '/qa-placements';
  static const String qaWeather = '/qa-weather';
  static const String qaCharacters = '/qa-characters';
  static const String qaEffects = '/qa-effects';
  static const String qaPosters = '/qa-posters';
  static const String qaScreen = '/qa-screen';

  static Map<String, WidgetBuilder> routes = {
    qaPlacements: (context) => const QaPlacements(),
    qaWeather: (context) => const QaWeather(),
    qaCharacters: (context) => const QaCharacters(),
    qaEffects: (context) => const QaEffects(),
    qaPosters: (context) => const QaPosters(),
    qaScreen: (context) => QaStartScreen(screen: qaStartScreenName),
    initial: (context) => const SplashScreen(),
    splash: (context) => const SplashScreen(),
    home: (context) => const MainTabs(),
    mainTabs: (context) => const MainTabs(),
    appSettings: (context) => const AppSettings(),
    pricing: (context) => const PricingPage(),
    readyToStart: (context) => const ReadyToStartScreen(),
    login: (context) => const LoginScreen(),
    maintenance: (context) => const MaintenanceScreen(),
    trial: (context) => const TrialScreen(),
    watchParty: (context) => const WatchPartyLobbyScreen(),
    scrapbook: (context) => const ScrapbookScreen(),
    LegalRoutes.hub: (context) => const LegalHubScreen(),
    LegalRoutes.privacy: (context) => const PrivacyPolicyScreen(),
    LegalRoutes.terms: (context) => const TermsOfServiceScreen(),
    LegalRoutes.subscription: (context) => const SubscriptionTermsScreen(),
    LegalRoutes.licenses: (context) => const LicensesScreen(),
    for (final pg in kExtraLegalPages)
      LegalRoutes.page(pg.slug): (context) => LegalPageScreen(slug: pg.slug),
  };
}
