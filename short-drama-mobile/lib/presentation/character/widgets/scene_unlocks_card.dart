import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sizer/sizer.dart';

import '../../../core/zt.dart';
import '../../../providers/drama/drama_providers.dart';
import '../../../services/companion/scene_unlocks.dart';
import '../../../theme/app_theme.dart';

/// Item 12: the scenes a level opens, on the profile page.
///
/// A locked row says what it waits for ("2 levels to go") instead of showing a
/// padlock with no explanation, and the next scene is called out above the
/// list so the viewer knows what the next levels are for. The level comes from
/// the same rewards state the rest of the app reads.
class SceneUnlocksCard extends ConsumerWidget {
  const SceneUnlocksCard({super.key, this.levelOverride});

  /// Tests only: the level to render instead of the live one.
  final int? levelOverride;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final level = levelOverride ?? ref.watch(rewardsProvider).value?.level;
    if (level == null) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;
    final next = SceneUnlocks.nextAt(level);
    // The count is one on a brand new account, and the card printed
    // "1 levels to go" on the device. The noun agrees with the count.
    final levelsToGo = next == null ? 0 : SceneUnlocks.levelsToGo(next, level);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.h),
      child: Material(
        key: const Key('scene_unlocks_card'),
        color: isDark ? AppTheme.cardDarkBlue : AppTheme.cardLight,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 3.w, vertical: 1.4.h),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(Icons.theater_comedy_outlined,
                      size: 16, color: textColor.withValues(alpha: 0.8)),
                  SizedBox(width: 2.w),
                  Text(
                    zt('场景', 'Scenes'),
                    style: TextStyle(
                        color: textColor,
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w700),
                  ),
                  const Spacer(),
                  Text(
                    zt('等级 $level', 'Level $level'),
                    key: const Key('scene_unlocks_level'),
                    style: TextStyle(
                        color: textColor.withValues(alpha: 0.5),
                        fontSize: 9.sp),
                  ),
                ],
              ),
              if (next != null) ...[
                SizedBox(height: 0.6.h),
                Text(
                  zt('下一档：${SceneUnlocks.titleOf(next)} 需再升 $levelsToGo 级',
                      'Next: ${SceneUnlocks.titleOf(next)}, $levelsToGo ${levelsToGo == 1 ? 'level' : 'levels'} to go'),
                  key: const Key('scene_unlocks_next'),
                  style: TextStyle(
                      color: textColor.withValues(alpha: 0.6),
                      fontSize: 9.sp),
                ),
              ],
              SizedBox(height: 0.8.h),
              for (final s in SceneUnlocks.scenes)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 0.3.h),
                  child: Row(
                    children: [
                      Icon(
                        SceneUnlocks.isUnlocked(s, level)
                            ? Icons.lock_open_rounded
                            : Icons.lock_outline_rounded,
                        size: 14,
                        color: SceneUnlocks.isUnlocked(s, level)
                            ? const Color(0xFFFFB300)
                            : textColor.withValues(alpha: 0.35),
                      ),
                      SizedBox(width: 2.w),
                      Expanded(
                        child: Text(
                          SceneUnlocks.titleOf(s),
                          key: Key('scene_row_${s.id}'),
                          style: TextStyle(
                            color: SceneUnlocks.isUnlocked(s, level)
                                ? textColor
                                : textColor.withValues(alpha: 0.45),
                            fontSize: 10.sp,
                          ),
                        ),
                      ),
                      Text(
                        SceneUnlocks.isUnlocked(s, level)
                            ? zt('已解锁', 'Open')
                            : zt('等级 ${s.level}', 'Level ${s.level}'),
                        style: TextStyle(
                            color: textColor.withValues(alpha: 0.4),
                            fontSize: 9.sp),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
