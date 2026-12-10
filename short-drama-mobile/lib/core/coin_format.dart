import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// The one place a coin count becomes the string a reader sees.
///
/// The ledger printed raw integers in four places - the Rewards header, the
/// wallet card, every row's "Balance:" and the row's trailing "+12500" - so
/// one screen could show 1250 and 12,550 for the same kind of number. Every
/// call site goes through here now.
String formatCoins(int amount, Locale locale) =>
    NumberFormat.decimalPattern(locale.toLanguageTag()).format(amount);

/// A ledger row's signed amount: +1,250 for a credit, -300 for a spend.
///
/// A zero adjustment is neither. It prints as a plain 0 with no sign, because
/// "+0" reads as a credit that landed and changed nothing.
String formatCoinsDelta(int amount, Locale locale) {
  if (amount == 0) return formatCoins(0, locale);
  final digits = formatCoins(amount.abs(), locale);
  return amount > 0 ? '+$digits' : '-$digits';
}
