import 'package:flutter/widgets.dart';
import 'package:sizer/sizer.dart';

/// Explicit design range for the app's responsive sizing.
///
/// The `sizer` package (2.0.15) has no design-size setting: `.w`, `.h` and
/// `.sp` are plain fractions of the live screen, so an 800 dp tablet got text
/// 2.1x the phone size and a 320 dp phone got text 15% smaller than the 375 dp
/// reference. This file pins the range the whole app is sized against:
/// the sizing basis never goes below [minWidth] or above [maxWidth], and in
/// portrait the app column is capped at [maxWidth] so `.w` fractions still
/// match the real layout width.
class DesignScale {
  DesignScale._();

  /// The single switch for the 480 basis cap. On by default.
  ///
  /// The cap is the app's correct sizing behaviour: `.w`, `.h` and `.sp` are
  /// fractions of the live screen, so an 800 dp tablet used to render type
  /// 2.67x the phone size. With the cap on, the sizing basis never exceeds 480,
  /// and it is a no-op at 412 and below because the basis is the real width
  /// there.
  ///
  /// `--dart-define=BASIS_CAP=false` turns it off, which is what the before/
  /// after pairs use to render the old basis, and what a test sets to compare.
  static bool enabled =
      const bool.fromEnvironment('BASIS_CAP', defaultValue: true);

  /// Narrowest sizing basis (dp). Phones below this still lay out at their
  /// real width; only the scale stops shrinking.
  static const double minWidth = 320;

  /// Widest sizing basis (dp). Wider portrait screens get a centred column.
  static const double maxWidth = 480;

  /// Largest system font scale the layouts are verified at (200 percent).
  static const double maxTextScale = 2.0;

  /// Smallest system font scale honoured (users can shrink text).
  static const double minTextScale = 0.8;

  /// The sizing width for a measured screen width.
  static double basisWidth(double width) =>
      width.clamp(minWidth, maxWidth).toDouble();

  /// The sizing height for a measured screen: the real height scaled by the
  /// same factor the width was scaled by, so `.h` and `.w` stay consistent.
  /// An 800x1280 screen becomes a 480x768 basis; a 320 or 412 wide phone is
  /// unchanged, because its basis equals its real width and the ratio is 1.
  static double basisHeight(double height, double realWidth) {
    if (realWidth <= maxWidth) return height;
    return height * maxWidth / realWidth;
  }

  /// Call from the `Sizer` builder, right after `Sizer` has measured the
  /// screen, so every `.w`/`.h`/`.sp` below uses the clamped basis.
  /// `SizerUtil.width` is the short side in landscape, so landscape phones
  /// and tablets are covered by the same clamp.
  static void apply() {
    if (!enabled) return;
    final realWidth = SizerUtil.width;
    final realHeight = SizerUtil.height;
    SizerUtil.width = basisWidth(realWidth);
    SizerUtil.height = basisHeight(realHeight, realWidth);
  }

  /// The system text scale, bounded to the range the layouts are verified at.
  static TextScaler textScaler(TextScaler system) => system.clamp(
        minScaleFactor: minTextScale,
        maxScaleFactor: maxTextScale,
      );

  /// What the MaterialApp builder wraps the app in: the bounded system text
  /// scale plus the portrait column cap. One entry point so the app and the
  /// layout tests use the same wiring.
  static Widget scope(BuildContext context, Widget child) {
    final data = MediaQuery.of(context);
    final scaled = data.copyWith(textScaler: textScaler(data.textScaler));
    if (!enabled) return MediaQuery(data: scaled, child: child);
    final real = data.size;
    final basis = Size(basisWidth(real.width), basisHeight(real.height, real.width));
    // Only a portrait screen wider than the column gets the centred phone
    // shape; a phone keeps its real box, because its basis is its real width.
    final capped = real.width > maxWidth && real.width < real.height;
    if (!capped) return MediaQuery(data: scaled.copyWith(size: basis), child: child);
    return MediaQuery(
      data: scaled.copyWith(size: basis),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: basis.width,
            maxHeight: basis.height,
          ),
          child: child,
        ),
      ),
    );
  }
}
