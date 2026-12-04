import 'widgets/coin_bubble_layer.dart';
import 'package:flutter/material.dart';
import 'package:app_links/app_links.dart';
import 'services/hero/share_service.dart';
import 'package:drama_now/widgets/music_mute_button.dart';
import 'package:drama_now/widgets/music_route_observer.dart';
import 'package:drama_now/widgets/weather_layer.dart';
import 'package:drama_now/widgets/ink_transition.dart';
import 'package:drama_now/widgets/bubble_layer.dart';
import 'package:drama_now/services/weather_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sizer/sizer.dart';
import 'package:provider/provider.dart';

import 'package:drama_now/core/app_export.dart';
import 'package:drama_now/core/app_navigator.dart';
import 'package:drama_now/presentation/app_lock/app_lock_gate.dart';
import 'package:drama_now/widgets/custom_error_widget.dart';
import 'package:drama_now/services/theme_provider.dart';
import 'package:drama_now/services/user_provider.dart';
import 'package:drama_now/services/locale_provider.dart';
import 'package:drama_now/services/character_service.dart';
import 'package:drama_now/services/accessory_service.dart';
import 'package:drama_now/services/audio_service.dart';
import 'core/zt.dart';
import 'theme/world_theme.dart';
import 'l10n/app_localizations.dart';

/// QA-only entry point override (`--dart-define=QA_START_ROUTE=/login`): opens
/// the app straight on one named route so the emulator harness can screenshot
/// that screen. Empty in every shipping build, where the splash screen stays
/// the entry point.
const String _qaStartRoute = String.fromEnvironment('QA_START_ROUTE');

/// QA-only screen entry (`--dart-define=QA_START_SCREEN=arena_lobby`): boots
/// straight onto that screen. Empty in every shipping build.
const String _qaStartScreen = String.fromEnvironment('QA_START_SCREEN');

/// The route the app should open on: an explicit QA_START_ROUTE wins, then a
/// QA_START_SCREEN, then the normal splash entry.
String get _qaEntry => _qaStartRoute.isNotEmpty
    ? _qaStartRoute
    : (_qaStartScreen.isNotEmpty ? AppRoutes.qaScreen : '');

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // 🚨 Android 15 (SDK 35) edge-to-edge: draw behind the system bars and keep
  // them transparent so content extends fully to screen edges on all versions.
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: Colors.transparent,
    systemNavigationBarDividerColor: Colors.transparent,
    systemNavigationBarContrastEnforced: false,
  ));

  // 🚨 CRITICAL: Device orientation lock - DO NOT REMOVE
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);

  bool hasShownError = false;

  // 🚨 CRITICAL: Custom error handling - DO NOT REMOVE
  ErrorWidget.builder = (FlutterErrorDetails details) {
    if (!hasShownError) {
      hasShownError = true;

      // Reset flag after 3 seconds to allow error widget on new screens
      Future.delayed(Duration(seconds: 5), () {
        hasShownError = false;
      });

      return CustomErrorWidget(
        errorDetails: details,
      );
    }
    return SizedBox.shrink();
  };

  // ⚡ Render the first frame immediately so the OS dismisses the native splash
  // and the custom splash appears right away. All heavy initialization
  // (Firebase, Auth, OneSignal, …) runs afterwards via [AppBootstrap],
  // which the splash awaits while showing its progress bar.
  // QA boots (QA_START_ROUTE / QA_START_SCREEN) skip the splash screen, and the
  // splash is the only caller of AudioService.releaseSplash(). Without this the
  // service stays in its splash-hold state, the weather gate reports blocked,
  // and no bubble can ever spawn in a QA run - which made "no bubble on this
  // screen" impossible to tell apart from "the gate said no".
  if (_qaEntry.isNotEmpty) {
    void releaseQaSplash([int tries = 0]) {
      final a = AudioService.instance;
      if (a == null) {
        if (tries < 25) {
          Future.delayed(
              const Duration(milliseconds: 400), () => releaseQaSplash(tries + 1));
        }
        return;
      }
      a.releaseSplash();
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => releaseQaSplash());
  }

  runApp(
    ProviderScope(
      child: MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeProvider()),
          ChangeNotifierProvider(create: (_) => UserProvider()),
          ChangeNotifierProvider(create: (_) => LocaleProvider()),
          ChangeNotifierProvider(create: (_) => CharacterService()),
          ChangeNotifierProvider(create: (_) => AccessoryService()),
          ChangeNotifierProvider(
              lazy: false,
              create: (ctx) => AudioService(ctx.read<CharacterService>())),
        ],
        child: MyApp(),
      ),
    ),
  );
  _listenForShareLinks();
}

/// Opens the series for share links (https .../series/<id> or the app scheme).
/// Safe to fail: a bad/unknown link is ignored.
void _listenForShareLinks() {
  try {
    final links = AppLinks();
    links.getInitialLink().then((u) {
      if (u != null) HeroShareLinks.handle(u);
    }).catchError((_) {});
    links.uriLinkStream
        .listen((u) => HeroShareLinks.handle(u), onError: (_) {});
  } catch (_) {}
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Sizer(builder: (context, orientation, screenType) {
      return Consumer3<ThemeProvider, LocaleProvider, CharacterService>(
        builder: (context, themeProvider, localeProvider, characters, child) {
          return MaterialApp(
            navigatorKey: appNavigatorKey,
            navigatorObservers: [
              WeatherNavObserver(),
              routeTracker,
              MusicRouteObserver()
            ],
            title: 'HERO DRAMA',
            theme: AppTheme.lightTheme
                .copyWith(pageTransitionsTheme: kInkPageTransitions),
            darkTheme: AppTheme.darkTheme
                .copyWith(pageTransitionsTheme: kInkPageTransitions),
            themeMode: themeProvider.themeMode,
            locale: localeProvider.locale,
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            // The interface is English, Chinese or Arabic (all three have
            // complete localizations). Every other device language gets
            // English; those languages remain subtitle and dub languages in
            // the player.
            supportedLocales: const [Locale('en'), Locale('zh'), Locale('ar')],
            localeResolutionCallback: (locale, supportedLocales) {
              if (locale == null) {
                return localeProvider.locale ?? const Locale('en');
              }
              if (locale.languageCode == 'zh') return const Locale('zh');
              if (locale.languageCode == 'ar') return const Locale('ar');
              return const Locale('en');
            },
            // 🚨 CRITICAL: NEVER REMOVE OR MODIFY
            builder: (context, child) {
              ZT.sync(context);
              return MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: TextScaler.linear(1.0),
                ),
                // Round 5 (item 12): the app-lock gate sits above the
                // Navigator; it renders its child untouched until the
                // lock arms (home shell) and locks.
                child: Stack(children: [
                  Positioned.fill(child: AppLockGate(child: child!)),
                  const WeatherLayer(),
                  // The poster bubbles are part of the Worlds layer: Classic
                  // gets none of it.
                  Builder(builder: (ctx) {
                    final chars = ctx.watch<CharacterService>();
                    final ch = chars.isClassic ? null : chars.current;
                    // Worlds mode: the app takes the character's colour and
                    // Classic stays neutral.
                    WorldTheme.set(ch?.id, ch?.accent);
                    return chars.isClassic
                        ? const SizedBox.shrink()
                        : const BubbleLayer();
                  }),
                  const CoinBubbleLayer(),
                  const MusicMuteButton(),
                ]),
              );
            },
            // 🚨 END CRITICAL SECTION
            debugShowCheckedModeBanner: false,
            routes: AppRoutes.routes,
            initialRoute: _qaEntry.isEmpty ? AppRoutes.initial : _qaEntry,
            // Flutter builds the default stack for a non-'/' initialRoute as
            // ['/', '/login'], so the splash screen would still mount first and
            // push the world picker over the screen we asked for. For QA runs
            // the stack is exactly the one route.
            onGenerateInitialRoutes: _qaEntry.isEmpty
                ? null
                : (initial) {
                    final builder = AppRoutes.routes[_qaEntry];
                    return [
                      MaterialPageRoute(
                        settings: RouteSettings(name: _qaEntry),
                        builder: builder ?? AppRoutes.routes[AppRoutes.splash]!,
                      ),
                    ];
                  },
          );
        },
      );
    });
  }
}
