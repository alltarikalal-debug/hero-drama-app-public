// INST-10 Wave 1, batch 3: Paywall.
//
// The paywall's numbers are computed, not printed: the savings badge is the
// difference between a year of the weekly price and the annual price, the
// per-week line divides the plan the user is looking at, and the plan the
// screen opens on is the best one the store actually returned. A store that
// returns only some plans must never produce a badge or a price built on a
// plan that is not there.

import 'package:flutter_test/flutter_test.dart';
import 'package:purchases_flutter/purchases_flutter.dart';

import 'package:drama_now/presentation/pricing/shared/paywall_packages.dart';

Package pkg({
  required String type,
  required double price,
  String period = 'P1Y',
  String currency = 'USD',
}) =>
    Package.fromJson({
      'identifier': 'pkg_$type',
      'packageType': type,
      'product': {
        'identifier': 'prod_$type',
        'description': 'desc',
        'title': 'title',
        'price': price,
        'priceString': '$currency $price',
        'currencyCode': currency,
        'productCategory': 'SUBSCRIPTION',
        'subscriptionPeriod': period,
      },
      'presentedOfferingContext': {'offeringIdentifier': 'default'},
    });

double money(String text) =>
    double.parse(text.replaceAll(RegExp(r'[^0-9.]'), ''));

void main() {
  group('the savings badge', () {
    test('a year of weekly payments against the annual price', () {
      final weekly = pkg(type: 'WEEKLY', price: 4.99, period: 'P1W');
      final annual = pkg(type: 'ANNUAL', price: 49.99);
      final percent = paywallSavingsPercent(annual, weekly);
      expect(percent, isNotNull);
      expect(percent, inInclusiveRange(75, 85));
    });

    test('no badge without both plans', () {
      final annual = pkg(type: 'ANNUAL', price: 49.99);
      final weekly = pkg(type: 'WEEKLY', price: 4.99, period: 'P1W');
      expect(paywallSavingsPercent(null, weekly), isNull);
      expect(paywallSavingsPercent(annual, null), isNull);
    });

    test('no badge when the annual plan is not cheaper', () {
      final weekly = pkg(type: 'WEEKLY', price: 5.0, period: 'P1W');
      final annual = pkg(type: 'ANNUAL', price: 400.0);
      expect(paywallSavingsPercent(annual, weekly), isNull);
    });

    test('a zero weekly price cannot produce a percentage', () {
      final weekly = pkg(type: 'WEEKLY', price: 0, period: 'P1W');
      final annual = pkg(type: 'ANNUAL', price: 49.99);
      expect(paywallSavingsPercent(annual, weekly), isNull);
    });
  });

  group('the per-week line', () {
    test('the annual price is divided by 52 weeks', () {
      final annual = pkg(type: 'ANNUAL', price: 52.0);
      final text = paywallAnnualPerWeekPrice(annual);
      expect(text, isNotNull);
      expect(money(text!), closeTo(1.0, 0.01));
    });

    test('the monthly price is divided by the weeks in a month', () {
      final monthly = pkg(type: 'MONTHLY', price: 13.0, period: 'P1M');
      final text = paywallMonthlyPerWeekPrice(monthly);
      expect(text, isNotNull);
      expect(money(text!), closeTo(13.0 / (52 / 12), 0.01));
    });

    test('a zero price has no per-week line', () {
      expect(paywallAnnualPerWeekPrice(pkg(type: 'ANNUAL', price: 0)), isNull);
      expect(
          paywallMonthlyPerWeekPrice(
              pkg(type: 'MONTHLY', price: 0, period: 'P1M')),
          isNull);
    });
  });

  group('which plan the screen opens on', () {
    final annual = pkg(type: 'ANNUAL', price: 49.99);
    final monthly = pkg(type: 'MONTHLY', price: 12.99, period: 'P1M');
    final weekly = pkg(type: 'WEEKLY', price: 4.99, period: 'P1W');

    test('annual wins, then monthly, then weekly', () {
      expect(
          const PaywallResolvedPackages(
                  annual: null, monthly: null, weekly: null)
              .defaultPlan(),
          PaywallSelectedPlan.weekly);
      expect(
          PaywallResolvedPackages(annual: annual).defaultPlan(),
          PaywallSelectedPlan.annual);
      expect(
          PaywallResolvedPackages(monthly: monthly, weekly: weekly)
              .defaultPlan(),
          PaywallSelectedPlan.monthly);
      expect(PaywallResolvedPackages(weekly: weekly).defaultPlan(),
          PaywallSelectedPlan.weekly);
    });

    test('a chosen plan falls back to whatever the store did return', () {
      final onlyWeekly = PaywallResolvedPackages(weekly: weekly);
      expect(onlyWeekly.packageFor(PaywallSelectedPlan.annual), weekly);
      expect(onlyWeekly.packageFor(PaywallSelectedPlan.monthly), weekly);
      expect(onlyWeekly.packageFor(PaywallSelectedPlan.weekly), weekly);

      final onlyAnnual = PaywallResolvedPackages(annual: annual);
      expect(onlyAnnual.packageFor(PaywallSelectedPlan.weekly), annual);
    });

    test('an empty offering has nothing to buy and no plan to pick', () {
      const empty = PaywallResolvedPackages();
      expect(empty.hasAny, isFalse);
      expect(empty.packageFor(PaywallSelectedPlan.annual), isNull);
      expect(empty.defaultPlan(), PaywallSelectedPlan.weekly);
    });

    test('a full set of plans resolves to the right package for each', () {
      final all = PaywallResolvedPackages(
          annual: annual, monthly: monthly, weekly: weekly);
      expect(all.hasAny, isTrue);
      expect(all.packageFor(PaywallSelectedPlan.annual), annual);
      expect(all.packageFor(PaywallSelectedPlan.monthly), monthly);
      expect(all.packageFor(PaywallSelectedPlan.weekly), weekly);
    });
  });
}
