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

/// Records the top route so overlays that live above the navigator (the reward
/// bubbles) can tell a browsing screen from onboarding, login, the player or a
/// paywall.
class RouteTracker extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    currentRouteName = route.settings.name;
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    currentRouteName = previousRoute?.settings.name;
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    currentRouteName = newRoute?.settings.name;
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    currentRouteName = previousRoute?.settings.name;
  }
}

final routeTracker = RouteTracker();
