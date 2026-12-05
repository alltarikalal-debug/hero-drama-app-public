import 'package:flutter/material.dart';
import '../character/widgets/character_peek.dart';
import 'package:intl/intl.dart';

import '../../models/user/coin_transaction.dart';
import '../../services/account_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/world_theme.dart';
import '../../l10n/app_localizations.dart';
import '../drama/widgets/coin_balance_header.dart';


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

  @override
  Widget build(BuildContext context) {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    return Scaffold(
      appBar: AppBar(leading: const SmartBackButton(), title: Text(l10n.coinHistoryTitle)),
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
                  '${widget.balance}',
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
    final now = DateTime.now();
    // The pattern has to come from the app's locale, not the ambient one: with
    // no locale argument a Chinese screen printed "Dec 1" in the middle of
    // Chinese text.
    final locale = Localizations.localeOf(context).toLanguageTag();
    final dateFmt = DateFormat.yMMMd(locale);
    final thisYearFmt = DateFormat.MMMd(locale);
    return ListView.separated(
      itemCount: _items.length + (_hasMore ? 1 : 0),
      separatorBuilder: (_, __) => const Divider(height: 1),
      itemBuilder: (context, i) {
        if (i == _items.length) {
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
        final tx = _items[i];
        final positive = tx.isCredit;
        return ListTile(
          leading: Icon(
            positive ? Icons.add_circle_outline : Icons.remove_circle_outline,
            color: positive ? Colors.green : Colors.redAccent,
          ),
          title: Text(tx.typeLabel),
          subtitle: Text(
              l10n.coinHistoryBalanceLine(
                  (tx.createdAt.toLocal().year == now.year
                          ? thisYearFmt
                          : dateFmt)
                      .format(tx.createdAt.toLocal()),
                  tx.balanceAfter)),
          trailing: Text(
            positive ? '+${tx.amount}' : '${tx.amount}',
            style: TextStyle(
              color: positive ? Colors.green : Colors.redAccent,
              fontWeight: FontWeight.w800,
              fontSize: 15,
            ),
          ),
        );
      },
    );
  }
}
