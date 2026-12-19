import 'package:flutter/material.dart';

import '../../widgets/back_control.dart';
import '../weather/widgets/weather_layer.dart';
import 'package:sizer/sizer.dart';

import '../../core/cta_height.dart';
import '../../core/country_names.dart';
import '../../core/genre_names.dart';

import '../../l10n/app_localizations.dart';
import '../../models/drama/catalogue_facets.dart';
import '../../services/drama/drama_service.dart';
import '../../widgets/network_state_view.dart';
import '../../services/interest_prefs.dart';
import '../../theme/app_theme.dart';

/// First-run interests: what a new viewer likes, so Discover is not generic on
/// day one. Always skippable, and it never blocks the catalogue: skipping or
/// closing it marks it done and lands straight on Discover.
///
/// The country step only appears when the catalogue really holds more than one
/// country; a single-value list would be decoration, not a choice.
class InterestPickerScreen extends StatefulWidget {
  static const routeName = 'interest_picker';
  const InterestPickerScreen({super.key, this.facetsOverride});

  /// Test seam: when given, the screen skips the catalogue call.
  final CatalogueFacets? facetsOverride;

  @override
  State<InterestPickerScreen> createState() => _InterestPickerScreenState();
}

class _InterestPickerScreenState extends State<InterestPickerScreen> {
  CatalogueFacets? _facets;
  Object? _loadError;
  final Set<String> _genres = {};
  String? _country;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    // A second picker pushed while the first is still up closes itself as soon
    // as the answer is saved, instead of surfacing empty under the first.
    InterestPrefs.isDone().then((done) {
      if (done && mounted && Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      }
    });
    // A form with a bottom CTA: the lightning crossed the subtitle and Skip,
    // and the weather companion stood on the Continue button (owner report,
    // 19:53).
    WeatherLayer.hold();
    final o = widget.facetsOverride;
    if (o != null) {
      _facets = o;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    final res = await DramaService.instance.fetchCatalogueFacets();
    if (!mounted) return;
    // A failed catalogue load is not an endless spinner: it is the
    // standard network error state, with Skip still available above.
    res.fold(
      onSuccess: (f) => setState(() {
        _facets = f;
        _loadError = null;
      }),
      onFailure: (e) => setState(() => _loadError = e),
    );
  }

  Future<void> _finish({bool skip = false}) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      if (skip) {
        await InterestPrefs.skip();
      } else {
        await InterestPrefs.save(
            genres: _genres.toList(), country: _country);
      }
    } catch (_) {
      // A failed write must not trap the viewer on this screen: the picker is
      // skippable, so leaving is always allowed (it will simply ask again).
    }
    if (!mounted) return;
    // Pop every picker route above the first screen, not just this one: a
    // second copy stacked underneath would otherwise appear as "the picker did
    // not close and my selection cleared".
    final nav = Navigator.of(context);
    var closed = false;
    nav.popUntil((r) {
      final isPicker = r.settings.name == InterestPickerScreen.routeName;
      if (!isPicker) closed = true;
      return !isPicker;
    });
    if (!closed && mounted) setState(() => _saving = false);
  }

  @override
  void dispose() {
    WeatherLayer.release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')));
    final f = _facets;
    return Theme(
      data: Theme.of(context).copyWith(
        // D4: the chips' dark fill sat on the dark background; the border and
        // the selected fill carry the contrast now.
        chipTheme: ChipThemeData(
          backgroundColor: Theme.of(context).colorScheme.surface,
          // Red, not gold: once the primary action is red, an interactive
          // element that turns gold is a second action colour. Gold belongs to
          // coins and rewards, and headings - never to something a tap
          // changes.
          selectedColor: AppTheme.primaryRed.withValues(alpha: 0.30),
          disabledColor: Theme.of(context).colorScheme.surface,
          side: BorderSide(color: AppTheme.primaryRed.withValues(alpha: 0.45)),
          labelStyle: TextStyle(
              color: Theme.of(context).colorScheme.onSurface, fontSize: 13),
          secondaryLabelStyle: TextStyle(
              color: Theme.of(context).colorScheme.onSurface, fontSize: 13),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        ),
      ),
      child: Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(5.w, 2.h, 3.w, 0),
              child: Row(
                children: [
                  // Draws nothing when this is the first screen of a flow, and
                  // a visible way back when it was pushed. A fixed 40 dp box,
                  // so the title beside it cannot be squeezed by a scale.
                  BackControl(color: Theme.of(context).colorScheme.onSurface),
                  Expanded(
                    child: Text(l10n.interestPickerTitle,
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 18.sp,
                            fontWeight: FontWeight.w800)),
                  ),
                  TextButton(
                    key: const Key('interests_skip'),
                    onPressed: () => _finish(skip: true),
                    child: Text(l10n.interestPickerSkip, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(5.w, 0, 5.w, 1.h),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(l10n.interestPickerSubtitle,
                    style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontSize: 11.sp)),
              ),
            ),
            Expanded(
              child: f == null
                  ? (_loadError != null
                      ? NetworkStateView(
                          error: _loadError,
                          onRetry: () {
                            setState(() => _loadError = null);
                            _load();
                          },
                        )
                      : const Center(
                          child:
                              CircularProgressIndicator(color: Color(0xFFE8C65A))))
                  // Top-aligned, not centred: with four genres the block sat
                  // 114 px down a mostly empty page, heading and tiles floating
                  // away from the subtitle above them (defect 166). The group
                  // now starts where the page starts and the empty space falls
                  // below it.
                  : Align(alignment: Alignment.topCenter, child: ListView(
                      shrinkWrap: true,
                      padding: EdgeInsets.symmetric(horizontal: 5.w),
                      children: [
                        SizedBox(height: 1.h),
                        Text(l10n.interestPickerGenres,
                            style: TextStyle(
                                color: AppTheme.brandGold,
                                fontSize: 12.sp,
                                fontWeight: FontWeight.w700)),
                        SizedBox(height: 1.h),
                        Wrap(
                          key: const Key('interest_genres'),
                          spacing: 2.w,
                          runSpacing: 1.h,
                          children: [
                            for (final g in f.genres)
                              // Big two-column tiles: with only a few genres the
                              // screen was a handful of small chips over an
                              // empty page.
                              ChoiceChip(
                                padding: EdgeInsets.zero,
                                labelPadding: EdgeInsets.zero,
                                showCheckmark: false,
                                label: SizedBox(
                                  width: (100.w - 10.w - 2.w) / 2 - 2,
                                  height: 14.h,
                                  child: Center(
                                    child: Text(g.label(zhLocale(context)),
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 15.sp,
                                            fontWeight: FontWeight.w700)),
                                  ),
                                ),
                                selected: _genres.contains(g.id),
                                onSelected: (on) => setState(() {
                                  if (on) {
                                    _genres.add(g.id);
                                  } else {
                                    _genres.remove(g.id);
                                  }
                                }),
                              ),
                          ],
                        ),
                        if (f.countries.length > 1) ...[
                          SizedBox(height: 2.h),
                          Text(l10n.interestPickerCountry,
                              style: TextStyle(
                                  color: AppTheme.brandGold,
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.w700)),
                          SizedBox(height: 1.h),
                          Wrap(
                            key: const Key('interest_countries'),
                            spacing: 2.w,
                            runSpacing: 1.h,
                            children: [
                              for (final c in f.countries)
                                ChoiceChip(
                                  label: Text(countryLabel(c,
                                      zh: zhLocale(context))),
                                  selected: _country == c,
                                  onSelected: (on) => setState(
                                      () => _country = on ? c : null),
                                ),
                            ],
                          ),
                        ],
                      ],
                    )),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(5.w, 1.h, 5.w, 2.h),
              // C7: 6.5.h is 36.9 px at 320x568 against a 14 px theme label
              // (natural 20.0) in a 12.9 px box, a hard 7.1 px clip. Same
              // clamp as the rest of the first-launch chain.
              child: SizedBox(
                width: double.infinity,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: ctaMinHeight(
                      context,
                      fraction: 6.5.h,
                      label: _genres.isEmpty
                          ? l10n.continueButton
                          : l10n.interestPickerContinueWithCount(_genres.length),
                      style: _continueStyle(context),
                      horizontalPadding: 10.w,
                    ),
                  ),
                  child: ElevatedButton(
                  key: const Key('interests_continue'),
                  style: ElevatedButton.styleFrom(
                    // Brand red, not the coin gold: a primary action painted
                    // in the colour the app uses for coins reads as something
                    // the viewer pays for. Gold stays on the coin and reward
                    // surfaces.
                    backgroundColor: AppTheme.primaryRed,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: _saving ? null : () => _finish(),
                  child: Text(
                      _genres.isEmpty
                          ? l10n.continueButton
                          : l10n.interestPickerContinueWithCount(_genres.length),
                      style: _continueStyle(context)),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }

  /// The Continue label's own style: the button's inherited label style with
  /// its weight, so the measured height and the drawn height agree.
  TextStyle _continueStyle(BuildContext context) {
    final base =
        Theme.of(context).textTheme.labelLarge ?? const TextStyle(fontSize: 14);
    return base.copyWith(fontWeight: FontWeight.w800);
  }
}
