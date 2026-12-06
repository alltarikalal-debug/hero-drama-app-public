// P1/P2: the with-products paywall must fit or scroll, never cut.
//
// At 320 in English the column ran 22.9px past the bottom of the screen and the
// last line - Terms of Use, Privacy Policy, Restore Purchase - was clipped with
// nothing to scroll to it. Every other size fits with 8 to 12px to spare, so the
// first longer string turns a fit into the same overflow. The column is now
// inside a scroll view that only engages when the content is taller than its box,
// so this case must paint without an overflow and reach the last link.
import 'package:drama_now/l10n/app_localizations.dart';
import 'package:drama_now/presentation/pricing/custom_paywall_scaffold.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:purchases_flutter/purchases_flutter.dart';
import 'package:sizer/sizer.dart';

// A map, not a Package: Offering.fromJson reads the availablePackages list as
// maps and builds the Packages itself.
Map<String, dynamic> _pkg(String type, double price, String period) => {
      'identifier': 'pkg_$type',
      'packageType': type,
      'product': {
        'identifier': 'prod_$type',
        'description': 'desc',
        'title': 'title',
        'price': price,
        'priceString': '\$ $price',
        'currencyCode': 'USD',
        'productCategory': 'SUBSCRIPTION',
        'subscriptionPeriod': period,
      },
      'presentedOfferingContext': {'offeringIdentifier': 'default'},
    };

Offering _offering() => Offering.fromJson({
      'identifier': 'default',
      'serverDescription': 'desc',
      // Maps, not Packages. Offering.fromJson reads this list as JSON and calls
      // Package.fromJson on each entry itself; wrapping them here puts a
      // Package where it expects a Map and throws before the paywall builds.
      'availablePackages': [
        _pkg('ANNUAL', 49.99, 'P1Y'),
        _pkg('MONTHLY', 9.99, 'P1M'),
        _pkg('WEEKLY', 4.99, 'P1W'),
      ],
      'metadata': <String, dynamic>{},
    });

void main() {
  testWidgets('at 320 the footer is reachable instead of cut off', (t) async {
    t.view.physicalSize = const Size(320, 640);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);

    await t.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Sizer(
        builder: (context, _, __) => CustomPaywallScaffold(
          offering: _offering(),
          onPurchaseCompleted: (info, txn) async {},
        ),
      ),
    ));
    await t.pump();

    // Only an overflow fails this: an unrelated asset or font message in a test
    // host is not what this case is about.
    final failures = <Object>[];
    for (Object? e = t.takeException(); e != null; e = t.takeException()) {
      failures.add(e);
    }
    expect(failures, isEmpty,
        reason: 'the paywall must build and lay out cleanly at 320: $failures');

    final l10n = lookupAppLocalizations(const Locale('en'));
    expect(find.text(l10n.paywallRestore), findsOneWidget,
        reason: 'Restore Purchase is the last link and must be in the tree');

    // It is below the fold at this size, and the screen has to be able to
    // reach it.
    await t.drag(
        find.byType(SingleChildScrollView).first, const Offset(0, -400));
    await t.pump();

    expect(t.getBottomLeft(find.text(l10n.paywallRestore)).dy, lessThan(640),
        reason: 'after scrolling the last link must be inside the screen');

    // Leave no timers behind: the screen's own timers are cancelled on dispose.
    await t.pumpWidget(const SizedBox());
  });

  // The row that carries the cancellation promise. At 200% in English it ran
  // 24 px past at 360 with no Flexible to wrap it, and in release that is a
  // silent clip to "Cancel Anytime, Auto Rene" rather than a visible stripe.
  testWidgets('the cancel-anytime row wraps at 200% instead of clipping',
      (t) async {
    const size = Size(360, 640);
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);

    final failures = <Object>[];
    await t.pumpWidget(MaterialApp(
      locale: const Locale('en'),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(2.0)),
        child: child!,
      ),
      home: Sizer(
        builder: (context, _, __) => CustomPaywallScaffold(
          offering: _offering(),
          onPurchaseCompleted: (info, txn) async {},
        ),
      ),
    ));
    await t.pump();
    for (Object? e = t.takeException(); e != null; e = t.takeException()) {
      failures.add(e);
    }

    // The exception comes first: on the previous run this case reported "0
    // widgets" and that told us nothing about why the row was missing. If the
    // paywall threw while building at 200%, say so here rather than at the end.
    expect(failures, isEmpty,
        reason: 'the paywall must build and lay out at 200%: $failures');

    final l10n = lookupAppLocalizations(const Locale('en'));
    final label = find.text(l10n.paywallCancelAnytime);
    if (label.evaluate().isEmpty) {
      // What did render, so the next run is a diagnosis and not a guess.
      final seen = find
          .byType(Text)
          .evaluate()
          .map((e) => (e.widget as Text).data)
          .whereType<String>()
          .toList();
      // ignore: avoid_print
      print('CANCEL ROW @360 200%: ${seen.length} Texts on screen: '
          '${seen.take(40).join(' | ')}');
    }
    expect(label, findsOneWidget,
        reason: 'the cancellation promise is not in the tree at all');
    final box = t.getRect(label);
    // ignore: avoid_print
    print('CANCEL ROW @360 200%: label $box on a 360 wide screen, '
        '${failures.length} failures');

    final overflows =
        failures.where((e) => e.toString().contains('overflowed by')).toList();
    expect(overflows, isEmpty,
        reason: 'the paywall overflows at 200% in English: $overflows');
    expect(box.right, lessThanOrEqualTo(size.width),
        reason: 'the row runs past the screen edge: $box on $size');

    await t.pumpWidget(const SizedBox());
  });
}
