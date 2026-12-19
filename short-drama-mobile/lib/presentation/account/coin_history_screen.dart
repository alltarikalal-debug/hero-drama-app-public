import 'package:flutter/material.dart';
import '../character/widgets/character_peek.dart';
import 'package:intl/intl.dart';

import '../../core/coin_format.dart';
import '../../models/user/coin_transaction.dart';
import '../../services/account_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/world_theme.dart';
import '../../l10n/app_localizations.dart';
import '../drama/widgets/coin_balance_header.dart';
import '../../widgets/app_bar_title.dart';


/// Coin balance header + paginated transaction history
/// (`GET /me/transactions?limit=50&offset=0`).
class CoinHistoryScreen extends StatefulWidget {
  const CoinHistoryScreen({
    super.key,
    required this.balance,
    this.service,
  });

  final int balance;

  /// Injectable seam for tests; defaults to the real [AccountService].
  final AccountServiceBase? service;

  @override
  State<CoinHistoryScreen> createState() => _CoinHistoryScreenState();
}

class _CoinHistoryScreenState extends State<CoinHistoryScreen> {
  static const _pageSize = 50;
  final List<CoinTransaction> _items = [];
  int _total = 0;
  bool _loading = true;
  bool _loadingMore = false;
  Object? _error;

  AccountServiceBase get _service => widget.service ?? AccountService.instance;

  @override
  void initState() {
    super.initState();
    _load(first: true);
  }

  Future<void> _load({bool first = false}) async {
    setState(() {
      if (first) {
        _loading = true;
        _error = null;
      } else {
        _loadingMore = true;
      }
    });
    try {
      final result = await _service.fetchTransactions(
        limit: _pageSize,
        offset: first ? 0 : _items.length,
      );
      if (!mounted) return;
      setState(() {
        if (first) _items.clear();
        _items.addAll(result.items);
        _total = result.total;
        _loading = false;
        _loadingMore = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e;
        _loading = false;
        _loadingMore = false;
      });
    }
  }

  bool get _hasMore => _items.length < _total;

  /// The statement's shape: a day header carrying that day's net, then that
  /// day's rows. A flat list of rows made the viewer do the arithmetic on a
  /// screen that exists to answer "where did my coins go" - the day total is
  /// the question, and it was the one thing missing.
  List<Object> _statement(String locale) {
    final entries = <Object>[];
    String? currentDay;
    var i = 0;
    while (i < _items.length) {
      final day = _dayKey(_items[i].createdAt.toLocal());
      var net = 0;
      final start = i;
      while (i < _items.length &&
          _dayKey(_items[i].createdAt.toLocal()) == day) {
        net += _items[i].amount;
        i++;
      }
      entries.add(_StatementDay(day: day, net: net));
      for (var j = start; j < i; j++) {
        entries.add(_items[j]);
      }
      currentDay = day;
    }
    assert(currentDay == null || entries.isNotEmpty);
    return entries;
  }

  static String _dayKey(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    return Scaffold(
      appBar: AppBar(
            toolbarHeight: appBarTitleHeight(context),leading: const SmartBackButton(), title: appBarTitle(context, Text(l10n.coinYourCoins))),
      body: Column(
        children: [
          Container(
            width: double.infinity,
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.symmetric(vertical: 20),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              gradient: LinearGradient(
                colors: WorldTheme.accent == null
                    ? const [Color(0xFF2A1512), Color(0xFF4A241A)]
                    : [AppTheme.surfaceDark, AppTheme.cardDarkBlue],
              ),
            ),
            child: Column(
              children: [
                // The real coin art, the same glyph the header chip and the
                // wallet use. The dollar-in-a-disc icon read as US dollars on a
                // screen where nothing is ever priced in dollars.
                const CoinGlyph(size: 32),
                const SizedBox(height: 8),
                Text(
                  formatCoins(widget.balance, Localizations.localeOf(context)),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(l10n.coinBalanceLabel,
                    style: TextStyle(color: Colors.white70)),
              ],
            ),
          ),
          Expanded(child: _buildList()),
        ],
      ),
    );
  }

  Widget _buildList() {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.coinHistoryLoadError),
            const SizedBox(height: 12),
            ElevatedButton(
              onPressed: () => _load(first: true),
              child: Text(l10n.retry),
            ),
          ],
        ),
      );
    }
    if (_items.isEmpty) {
      return Center(
        child: Text(l10n.coinHistoryEmpty),
      );
    }
    // The date and the balance share one line at 320, and a coin ledger answers
    // "what was this and how much": the time of day almost never is the
    // question, and the year only earns its width on an older transaction. This
    // is the design branch's 676e1222/8c8d1696 carried by hand: this head puts
    // the meta in one localised line instead of the Wrap that commit assumed.
    // The pattern has to come from the app's locale, not the ambient one: with
    // no locale argument a Chinese screen printed "Dec 1" in the middle of
    // Chinese text.
    final locale = Localizations.localeOf(context).toLanguageTag();
    // 152/159: at 320 the meta wrapped and left "12550" alone on the second
    // line. The balance is glued to its label below (see the row). The date is
    // one numeric, localised format at every width, carrying the full
    // four-digit year: en 11/20/2025, zh 2025/11/20. A width-dependent format
    // let the same row read "11/20" on one phone and "Nov 20, 2025" on
    // another, and on a money screen the year is part of what the row is for.
    final dateFmt = DateFormat.yMd(locale);
    final entries = _statement(locale);
    return ListView.separated(
      itemCount: entries.length + (_hasMore ? 1 : 0),
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, i) {
        if (i == entries.length) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Center(
              child: _loadingMore
                  ? const CircularProgressIndicator()
                  : OutlinedButton(
                      onPressed: () => _load(),
                      child: Text(l10n.loadMore),
                    ),
            ),
          );
        }
        final loc = Localizations.localeOf(context);
        final entry = entries[i];
        if (entry is _StatementDay) {
          return _dayHeader(context, entry, dateFmt, loc);
        }
        final tx = entry as CoinTransaction;
        // 151: a zero-amount adjustment is neither a credit nor a spend. It
        // used to draw as a green "+0", which reads as coins arriving.
        final sign = tx.amount.compareTo(0);
        final tint = sign > 0
            ? Colors.green
            : sign < 0
                ? Colors.redAccent
                : Colors.white70;
        final icon = sign > 0
            ? Icons.add_circle_outline
            : sign < 0
                ? Icons.remove_circle_outline
                : Icons.horizontal_rule;
        return ListTile(
          leading: Icon(icon, color: tint),
          title: Text(tx.typeLabel(localeName: loc.languageCode)),
          subtitle: Text(
              l10n.coinHistoryBalanceAmountLine(
                  dateFmt.format(tx.createdAt.toLocal()),
                  // A non-breaking space keeps the number with the word
                  // Balance, so a wrap can never leave the figure alone.
                  '\u00A0${formatCoins(tx.balanceAfter, loc)}')),
          trailing: Text(
            formatCoinsDelta(tx.amount, loc),
            style: TextStyle(
              color: tint,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
        );
      },
    );
  }

  /// One day of the statement: the date, and what that day did to the balance.
  /// The sign is the day's own net, so a day of watching reads "+60" and a day
  /// of unlocking episodes reads "-150" without the viewer adding the rows up.
  Widget _dayHeader(BuildContext context, _StatementDay day,
      DateFormat dateFmt, Locale loc) {
    final tint = day.net > 0
        ? Colors.green
        : day.net < 0
            ? Colors.redAccent
            : Colors.white70;
    final parsed = DateTime.tryParse(day.day);
    final label = parsed == null ? day.day : dateFmt.format(parsed);
    return Padding(
      key: Key('statement_day_${day.day}'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                  fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ),
          Text(
            // Named, not bare: a header showing "+50" beside rows showing
            // "+30" and "+20" reads as a third transaction, and a day net of
            // 0 is indistinguishable from a zero adjustment row.
            '${(AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).coinHistoryNet}'
            ' ${formatCoinsDelta(day.net, loc)}',
            key: Key('statement_day_net_${day.day}'),
            style: TextStyle(
                color: tint, fontWeight: FontWeight.w700, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

/// A statement day header: the local calendar day and its net coin change.
class _StatementDay {
  const _StatementDay({required this.day, required this.net});
  final String day;
  final int net;
}
