import 'package:flutter/material.dart';
import '../../../core/coin_format.dart';
import 'package:sizer/sizer.dart';

import '../../../theme/app_theme.dart';
import '../../../theme/typography.dart';

import '../../../l10n/app_localizations.dart';

/// A gold coin glyph used across the Rewards UI and header chip.
class CoinGlyph extends StatelessWidget {
  const CoinGlyph({super.key, this.size = 20});
  final double size;

  @override
  Widget build(BuildContext context) {
    // The real coin art, not a "$" placeholder: the same icon the header chip
    // and the wallet use, so the glyph reads as a coin everywhere.
    return SizedBox(
      width: size,
      height: size,
      child: Image.asset(
        'assets/images/coin.png',
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
      ),
    );
  }
}

/// The same coin in one flat colour: a disc with a square hole, drawn rather
/// than loaded. For a surface where the gold art has no contrast against its
/// background (the gold claim pill on the series reward tile), so the mark
/// still reads as a coin by its shape and carries contrast by its colour.
class CoinMark extends StatelessWidget {
  const CoinMark({super.key, this.size = 20, required this.color});

  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _CoinMarkPainter(color)),
    );
  }
}

class _CoinMarkPainter extends CustomPainter {
  const _CoinMarkPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final centre = Offset(size.width / 2, size.height / 2);
    final disc = Path()
      ..addOval(Rect.fromCircle(center: centre, radius: side / 2));
    // The hole is a square a fifth of the diameter across, centred, the same
    // proportion the struck art uses.
    final holeSide = side * 0.22;
    final hole = Path()
      ..addRect(Rect.fromCenter(
          center: centre, width: holeSide, height: holeSide));
    canvas.drawPath(
      Path.combine(PathOperation.difference, disc, hole),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant _CoinMarkPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Large coin-balance banner shown at the top of the Rewards tab.
///
/// The number counts up (or down) with an ease-out tween whenever [balance]
/// changes, so a claim visibly lands in the balance. Public API is unchanged
/// (`balance`, `label`) so existing call sites keep working.
class CoinBalanceHeader extends StatefulWidget {
  const CoinBalanceHeader(
      {super.key, required this.balance, this.label = 'Your coins'});

  final int balance;
  final String label;

  @override
  State<CoinBalanceHeader> createState() => _CoinBalanceHeaderState();
}

class _CoinBalanceHeaderState extends State<CoinBalanceHeader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );
  late Animation<int> _count;
  int _from = 0;

  @override
  void initState() {
    super.initState();
    _from = widget.balance;
    _count = AlwaysStoppedAnimation<int>(widget.balance);
  }

  @override
  void didUpdateWidget(CoinBalanceHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.balance != widget.balance) {
      _from = oldWidget.balance;
      _count = IntTween(begin: _from, end: widget.balance).animate(
        CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
      );
      _controller.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 4.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.label == 'Your coins'
                ? (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).coinYourCoins
                : widget.label,
            style: TextStyle(
              // Chic: the label is a letterspaced ash eyebrow, the figure is
              // the display serif (the site sets its numbers in serif).
              color: Theme.of(context).brightness == Brightness.dark
                  ? AppTheme.ash
                  : AppTheme.textSecondaryLight,
              fontSize: 9,
              fontWeight: FontWeight.w600,
              letterSpacing: 1.4,
            ),
          ),
          SizedBox(height: 0.8.h),
          Row(
            children: [
              // Same asset as every other coin in the app (there is only one:
              // assets/images/coin.png). At 27 px its dark centre read as a
              // ring next to the serif numeral while the small coins elsewhere
              // read as a struck coin, so the balance coin is set to the size
              // where it reads as the same object, aligned to the numeral.
              Image.asset(
                'assets/images/coin.png',
                width: 5.4.w,
                height: 5.4.w,
                fit: BoxFit.contain,
              ),
              SizedBox(width: 2.w),
              AnimatedBuilder(
                animation: _count,
                builder: (context, _) => Text(
                  // 146: 1250 and 100000 printed raw. Group digits the way the
                  // reader's locale does: 1,250 in en, 1,250 in zh, 1 250 in
                  // fr, and so on.
                  formatCoins(
                      _count.value, Localizations.localeOf(context)),
                  style: AppType.display(
                    fontSize: 40,
                    // Chic in dark (bone on void), ink in light: the serif
                    // figure must never be bone on a cream page.
                    color: Theme.of(context).brightness == Brightness.dark
                        ? AppTheme.bone
                        : AppTheme.textPrimaryLight,
                    height: 1.0,
                    letterSpacing: -0.6,                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
