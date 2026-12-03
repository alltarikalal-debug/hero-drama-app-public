import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:sizer/sizer.dart';

import '../../core/app_export.dart';
import '../../services/character_service.dart';
import '../../services/haptics_service.dart';
import '../../services/missions/mission_board.dart';
import '../../services/missions/mission_catalog.dart';
import '../../services/missions/mission_service.dart';
import '../../services/user_provider.dart';
import '../../widgets/top_toast.dart';
import '../drama/widgets/coin_balance_header.dart';

/// The one missions screen, shared by every world and by Classic.
///
/// Same list, same rules, same rewards everywhere; only the accent changes.
/// In a world it wears that world's colour, in Classic it wears the app blue,
/// which is also what a screen pumped without the character service gets.
class MissionsScreen extends StatefulWidget {
  const MissionsScreen({super.key});

  @override
  State<MissionsScreen> createState() => _MissionsScreenState();
}

class _MissionsScreenState extends State<MissionsScreen> {
  late Future<MissionBoard> _board;
  final Set<String> _busy = <String>{};

  @override
  void initState() {
    super.initState();
    _board = MissionService.instance.board();
  }

  void _reload() {
    setState(() => _board = MissionService.instance.board());
  }

  Future<void> _claim(MissionStatus status) async {
    if (!_busy.add(status.claimKey)) return;
    try {
      final result = await MissionService.instance.claim(status);
      if (!mounted) return;
      if (result.paid) {
        HapticsService.instance.success();
        if (result.balance != null) {
          context.read<UserProvider>().applyCoinBalance(result.balance!);
        }
        showTopToastSuccess(context, '+${result.coins} coins');
      } else if (result.message != null) {
        showTopToastInfo(context, result.message!);
      }
      _reload();
    } finally {
      _busy.remove(status.claimKey);
    }
  }

  Color _accent(BuildContext context) {
    try {
      final character =
          Provider.of<CharacterService>(context, listen: true).current;
      if (character != null) return character.accent;
    } catch (_) {
      // No character service (test, preview): Classic styling.
    }
    return AppTheme.accentBlue;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final accent = _accent(context);
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;

    return Scaffold(
      backgroundColor:
          isDark ? AppTheme.backgroundDark : AppTheme.backgroundLight,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: textColor,
        title: Text(
          'Missions',
          style: TextStyle(
            color: textColor,
            fontSize: 14.sp,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: FutureBuilder<MissionBoard>(
        future: _board,
        builder: (context, snapshot) {
          final board = snapshot.data;
          if (board == null) {
            return Center(
              child: snapshot.hasError
                  ? TextButton(
                      onPressed: _reload,
                      child: Text(
                        'Missions could not load. Retry',
                        style: TextStyle(color: textColor, fontSize: 10.sp),
                      ),
                    )
                  : CircularProgressIndicator(color: accent),
            );
          }
          return ListView(
            padding: EdgeInsets.fromLTRB(4.w, 0, 4.w, 4.h),
            children: [
              _Header(board: board, accent: accent),
              SizedBox(height: 2.h),
              _SectionTitle(
                title: 'Today',
                note: 'Resets in ${board.dailyResetLabel}',
                accent: accent,
              ),
              for (final status in board.daily)
                _MissionTile(
                  status: status,
                  accent: accent,
                  busy: _busy.contains(status.claimKey),
                  progressText: _progressText(status),
                  onClaim: () => _claim(status),
                ),
              SizedBox(height: 1.6.h),
              _SectionTitle(
                title: 'This week',
                note: 'Resets in ${board.weeklyResetLabel}',
                accent: accent,
              ),
              for (final status in board.weekly)
                _MissionTile(
                  status: status,
                  accent: accent,
                  busy: _busy.contains(status.claimKey),
                  progressText: _progressText(status),
                  onClaim: () => _claim(status),
                ),
              SizedBox(height: 1.6.h),
              _SectionTitle(
                title: 'Long game',
                note: 'Never resets. Pays once.',
                accent: accent,
              ),
              for (final status in board.lifetime)
                _MissionTile(
                  status: status,
                  accent: accent,
                  busy: _busy.contains(status.claimKey),
                  progressText: _progressText(status),
                  onClaim: () => _claim(status),
                ),
              SizedBox(height: 2.h),
              Text(
                'Every mission counts watching only: an episode counts once '
                'it has played to its end, and minutes come from time actually '
                'played, never from the scrubber.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: textColor.withValues(alpha: 0.45),
                  fontSize: 8.5.sp,
                  height: 1.4,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _progressText(MissionStatus status) {
    switch (status.def.metric) {
      case MissionMetric.minutes:
        return '${status.shownProgress}/${status.def.target} min';
      case MissionMetric.activeDays:
        return '${status.shownProgress}/${status.def.target} days';
      default:
        return status.progressLabel;
    }
  }
}

/// Coins already earned today, coins waiting, and both reset times.
class _Header extends StatelessWidget {
  const _Header({required this.board, required this.accent});

  final MissionBoard board;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;
    final subColor = textColor.withValues(alpha: 0.55);

    return Container(
      padding: EdgeInsets.all(4.w),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        gradient: LinearGradient(
          colors: <Color>[
            accent.withValues(alpha: isDark ? 0.28 : 0.16),
            accent.withValues(alpha: isDark ? 0.08 : 0.04),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          const CoinGlyph(size: 30),
          SizedBox(width: 3.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _headline(board),
                  style: TextStyle(
                    color: textColor,
                    fontSize: 11.sp,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 0.4.h),
                Text(
                  board.claimableCoins > 0
                      ? '${board.claimableCoins} coins ready to claim · '
                          'today resets in ${board.dailyResetLabel}'
                      : '${board.coinsEarnedToday} coins from missions today · '
                          'today resets in ${board.dailyResetLabel}',
                  style: TextStyle(color: subColor, fontSize: 9.sp),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// What unlocks the next claim, in the player's words: the next episode, not
  /// the balance.
  String _headline(MissionBoard board) {
    final next = board.nextUp;
    if (next != null) return _nextUpLine(next);
    if (board.claimableCoins > 0) {
      return '${board.claimableCoins} coins ready to claim';
    }
    return 'All done today · back tomorrow';
  }

  String _nextUpLine(MissionStatus status) {
    final left = status.def.target - status.progress;
    final n = left < 1 ? 1 : left;
    final when = switch (status.def.scope) {
      MissionScope.daily => 'today',
      MissionScope.weekly => 'this week',
      MissionScope.lifetime => 'in total',
    };
    final unit = switch (status.def.metric) {
      MissionMetric.episodes => n == 1 ? 'more episode' : 'more episodes',
      MissionMetric.minutes => 'more minutes',
      MissionMetric.distinctSeries => 'more series',
      MissionMetric.distinctWorlds => n == 1 ? 'more world' : 'more worlds',
      MissionMetric.peakEpisodes => 'episode in the peak hour',
      MissionMetric.activeDays => n == 1 ? 'more day' : 'more days',
      MissionMetric.seriesFinished => 'more series finished',
    };
    return 'Next: $n $unit $when · +${status.def.coins} coins';
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({
    required this.title,
    required this.note,
    required this.accent,
  });

  final String title;
  final String note;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;
    return Padding(
      padding: EdgeInsets.only(bottom: 1.h, top: 0.4.h),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 14,
            decoration: BoxDecoration(
              color: accent,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          SizedBox(width: 2.w),
          Text(
            title,
            style: TextStyle(
              color: textColor,
              fontSize: 11.5.sp,
              fontWeight: FontWeight.w800,
            ),
          ),
          const Spacer(),
          Text(
            note,
            style: TextStyle(
              color: textColor.withValues(alpha: 0.45),
              fontSize: 8.5.sp,
            ),
          ),
        ],
      ),
    );
  }
}

/// One mission: what it asks, how far along it is, what it pays, and the
/// claim step.
class _MissionTile extends StatelessWidget {
  const _MissionTile({
    required this.status,
    required this.accent,
    required this.busy,
    required this.progressText,
    required this.onClaim,
  });

  final MissionStatus status;
  final Color accent;
  final bool busy;
  final String progressText;
  final VoidCallback onClaim;

  static IconData _iconFor(MissionMetric metric) {
    switch (metric) {
      case MissionMetric.episodes:
        return Icons.play_circle_outline;
      case MissionMetric.minutes:
        return Icons.timer_outlined;
      case MissionMetric.distinctSeries:
        return Icons.collections_bookmark_outlined;
      case MissionMetric.distinctWorlds:
        return Icons.public;
      case MissionMetric.peakEpisodes:
        return Icons.nightlight_round;
      case MissionMetric.activeDays:
        return Icons.local_fire_department_outlined;
      case MissionMetric.seriesFinished:
        return Icons.workspace_premium_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;
    final subColor = textColor.withValues(alpha: 0.55);
    final def = status.def;

    return Container(
      margin: EdgeInsets.only(bottom: 1.2.h),
      padding: EdgeInsets.all(3.w),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.cardDarkBlue : AppTheme.cardLight,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: status.claimable
              ? accent.withValues(alpha: 0.55)
              : textColor.withValues(alpha: 0.06),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 10.5.w,
            height: 10.5.w,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(_iconFor(def.metric), color: accent, size: 5.5.w),
          ),
          SizedBox(width: 3.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  def.title,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 10.5.sp,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 0.2.h),
                Text(
                  def.description,
                  style: TextStyle(color: subColor, fontSize: 8.5.sp),
                ),
                SizedBox(height: 0.7.h),
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: status.fraction,
                          minHeight: 5,
                          backgroundColor: textColor.withValues(alpha: 0.10),
                          valueColor: AlwaysStoppedAnimation<Color>(accent),
                        ),
                      ),
                    ),
                    SizedBox(width: 2.w),
                    Text(
                      progressText,
                      style: TextStyle(color: subColor, fontSize: 8.5.sp),
                    ),
                  ],
                ),
              ],
            ),
          ),
          SizedBox(width: 3.w),
          Column(
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CoinGlyph(size: 14),
                  SizedBox(width: 1.w),
                  Text(
                    '+${def.coins}',
                    style: TextStyle(
                      color: textColor,
                      fontSize: 9.5.sp,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 0.7.h),
              if (status.claimed)
                const Icon(Icons.check_circle, color: AppTheme.success, size: 20)
              else
                SizedBox(
                  height: 3.4.h,
                  child: ElevatedButton(
                    onPressed: status.claimable && !busy ? onClaim : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: accent,
                      foregroundColor: Colors.white,
                      disabledBackgroundColor:
                          textColor.withValues(alpha: 0.12),
                      padding: EdgeInsets.symmetric(horizontal: 3.w),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      'Claim',
                      style: TextStyle(
                          fontSize: 9.sp, fontWeight: FontWeight.w800),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
