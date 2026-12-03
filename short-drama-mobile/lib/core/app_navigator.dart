import 'package:flutter/material.dart';

/// Global navigator key (round 4) so non-widget services can route without
/// a BuildContext — currently ApiClient's maintenance hook, which must be
/// able to push the MaintenanceScreen from inside an HTTP error handler.
/// Wired into MaterialApp in main.dart; the hook itself is set in
/// bootstrap.dart.
final GlobalKey<NavigatorState> appNavigatorKey = GlobalKey<NavigatorState>();

/// Name of the route currently on top of the app navigator, kept up to date by
/// [routeTracker]. Null until the first route is pushed.
String? currentRouteName;

/// Notifies on every top-route change. Overlays that live above the navigator
/// (the reward bubbles) listen so they can leave the moment a full-screen
/// route covers the browsing tabs, instead of waiting for the next spawn tick.
final ValueNotifier<String?> currentRoute = ValueNotifier<String?>(null);

void _setRoute(String? name) {
  currentRouteName = name;
  currentRoute.value = name;
}

/// Name recorded for a route pushed without one (search, series detail, the
/// player and the arena are all pushed unnamed). Without this the top route
/// looked like null, which the bubble layer reads as "unknown, treat as
/// browsing", so poster bubbles stayed up over the search results.
const String unnamedRoute = '<unnamed>';

String? _nameOf(Route<dynamic>? route) =>
    route == null ? null : (route.settings.name ?? unnamedRoute);

/// Records the top route so overlays that live above the navigator (the reward
/// bubbles) can tell a browsing screen from onboarding, login, the player or a
/// paywall.
class RouteTracker extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _setRoute(_nameOf(route));
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _setRoute(_nameOf(previousRoute));
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    _setRoute(_nameOf(newRoute));
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _setRoute(_nameOf(previousRoute));
  }
}

final routeTracker = RouteTracker();
