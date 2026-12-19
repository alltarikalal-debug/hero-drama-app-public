import '../../widgets/glyph_loader.dart';
import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../widgets/strip_height.dart';
import '../../widgets/music_mute_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sizer/sizer.dart';

import '../../core/app_export.dart';
import '../../theme/typography.dart';
import '../../l10n/app_localizations.dart';
import '../../core/hero_config.dart';
import '../../widgets/network_state_view.dart';
import '../../providers/drama/drama_providers.dart';
import 'drama_navigation.dart';
import 'widgets/series_poster_card.dart';

/// The sort chips above the search results.
///
/// Public, and a widget rather than a method on the screen's State, because as
/// a private method no test could mount it: the strip was measured as clipping
/// its labels at 200% and nothing in the suite could reproduce it.
class SearchSortChips extends ConsumerWidget {
  const SearchSortChips({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sorts = HeroConfig.searchSorts;
    if (sorts.length < 2) return const SizedBox.shrink();
    final current = ref.watch(searchSortProvider);
    // 4.2.h is 24 dp on a 320 phone and the chip labels ink to 29 dp at 200%:
    // the strip clipped them. The height now follows the scale and is never
    // less than the design height, so 100% does not move.
    return SizedBox(
      height: stripHeightFor(
        context: context,
        design: 4.2.h,
        labelStyle: const TextStyle(fontSize: 14),
      ),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: 4.w),
        itemCount: sorts.length,
        separatorBuilder: (_, __) => SizedBox(width: 2.w),
        itemBuilder: (_, i) {
          final key = sorts[i];
          return ChoiceChip(
            key: Key('search_sort_$key'),
            label: Text(HeroConfig.searchSortLabel(key,
                localeName: Localizations.localeOf(context).languageCode)),
            selected: current == key,
            onSelected: (_) =>
                ref.read(searchSortProvider.notifier).state = key,
          );
        },
      ),
    );
  }
}

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  Timer? _debounce;
  List<String> _recent = [];

  @override
  void initState() {
    super.initState();
    _controller.text = ref.read(searchQueryProvider);
    WidgetsBinding.instance.addPostFrameCallback(
        (_) => MusicMuteButton.hiddenByScreen.value = true);
    _loadRecent();
  }

  Future<void> _loadRecent() async {
    final prefs = await SharedPreferences.getInstance();
    if (mounted) {
      setState(() => _recent = prefs.getStringList('recent_searches') ?? []);
    }
  }

  Future<void> _remember(String q) async {
    if (q.length < 2) return;
    final prefs = await SharedPreferences.getInstance();
    final list = [q, ..._recent.where((e) => e != q)].take(8).toList();
    await prefs.setStringList('recent_searches', list);
    if (mounted) setState(() => _recent = list);
  }

  Future<void> _clearRecent() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('recent_searches');
    if (mounted) setState(() => _recent = []);
  }

  void _use(String q) {
    _controller.text = q;
    _controller.selection = TextSelection.collapsed(offset: q.length);
    ref.read(searchQueryProvider.notifier).state = q;
    setState(() {});
  }

  Future<void> _surprise() async {
    try {
      final all = await ref.read(discoverListProvider.future);
      if (all.isEmpty || !mounted) return;
      DramaNav.openSeries(context, all[Random().nextInt(all.length)]);
    } catch (_) {}
  }

  /// Genres and titles from the catalogue the app actually holds, so the
  /// search page is never a blank under the buttons.
  Widget _trySection(Color textColor) {
    final all = ref.watch(discoverListProvider).value ?? const [];
    final genres = <String>{};
    for (final s in all) {
      final g = (s.genreName ?? '').trim();
      if (g.isNotEmpty) genres.add(g);
    }
    final titles = [for (final s in all) if (s.title.isNotEmpty) s.title]
        .take(8)
        .toList();
    if (genres.isEmpty && titles.isEmpty) return const SizedBox.shrink();
    Widget group(String label, List<String> items) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsets.only(top: 2.h, bottom: 0.8.h),
              child: Text(label,
                  style: AppType.display(
                      fontSize: 21, color: textColor, height: 1.15)),
            ),
            // A chip is a single-line control, and these items are full series
            // titles. At 320x640/200% the chip label laid out 417.4 dp inside
            // a 260.4 dp label box and painted past the chip's edge, faded out
            // mid-word - the D35 cut again, in the third place chips are built
            // on this screen. Above 1.5 the items become full-width rows that
            // wrap, so the title is readable and the tap target is a row
            // rather than a fragment of one. Under 1.5 the chip stays, with
            // the same cap the suggestions got, so a long title cannot outgrow
            // its chip there either.
            if (MediaQuery.textScalerOf(context).scale(1.0) >= 1.5)
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final t in items)
                    InkWell(
                      key: Key('search_try_row_$t'),
                      onTap: () => _use(t),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            vertical: 10, horizontal: 4),
                        child: Text(t, style: TextStyle(color: textColor)),
                      ),
                    ),
                ],
              )
            else
              Wrap(spacing: 2.w, runSpacing: 0.6.h, children: [
                for (final t in items)
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: 92.w),
                    child: ActionChip(
                        label: Text(t,
                            maxLines: 1, overflow: TextOverflow.ellipsis),
                        onPressed: () => _use(t)),
                  ),
              ]),
          ],
        );
    return Column(
      key: const Key('search_try_section'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (genres.isNotEmpty)
          group((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).searchBrowseGenres,
              genres.toList()),
        if (titles.isNotEmpty)
          group((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).searchTryTitle, titles),
      ],
    );
  }

  Widget _suggestions(List<String> suggestions, Color textColor) {
    if (suggestions.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.fromLTRB(4.w, 0.4.h, 4.w, 0.6.h),
      child: Wrap(
        spacing: 2.w,
        runSpacing: 0.6.h,
        children: [
          for (final s in suggestions)
            // D35: a Wrap wraps to the next line but cannot shrink a child that
            // is wider than itself, and the label had no maxLines, so a long
            // suggestion laid out at its intrinsic width and painted 158.7 dp
            // past the screen at 320x568/200% - the frame read "I Returned with
            // the W" cut flat at the edge. The cap gives the label a width to
            // ellipsize against; the Wrap still decides where the line breaks.
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: 92.w),
              child: ActionChip(
                key: Key('search_suggestion_$s'),
                avatar: const Icon(Icons.search_rounded, size: 16),
                label: Text(s, maxLines: 1, overflow: TextOverflow.ellipsis),
                onPressed: () => _use(s),
              ),
            ),
        ],
      ),
    );
  }

  void _onChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      final q = value.trim();
      ref.read(searchQueryProvider.notifier).state = q;
      if (q.length >= 3) _remember(q);
    });
  }

  @override
  void dispose() {
    // After the tree unlocks: the button listens to this notifier.
    Future.microtask(() => MusicMuteButton.hiddenByScreen.value = false);
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor =
        isDark ? AppTheme.textPrimaryDark : AppTheme.textPrimaryLight;
    final query = ref.watch(searchQueryProvider);
    final resultsAsync = ref.watch(searchResultsProvider);

    return Scaffold(
      backgroundColor: AppTheme.pageBackground(isDark),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(4.w, 1.h, 4.w, 1.h),
              child: Row(
                children: [
                  IconButton(
                    icon:
                        const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                    onPressed: () => Navigator.of(context).maybePop(),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      autofocus: true,
                      onChanged: _onChanged,
                      textInputAction: TextInputAction.search,
                      style: TextStyle(color: textColor, fontSize: 11.sp),
                      decoration: InputDecoration(
                        // D6 was the hint ellipsising to "Search dr..." at
                        // 320/200%. The clamp that fixed it bought nothing:
                        // measured with the clamp removed at 200%, the hint
                        // paints whole - one line, 33.9 dp tall, no ellipsis -
                        // so it was hiding the user's text scale for no reason.
                        // Out, like the other four. The field's own height and
                        // line count were never the problem and are untouched.
                        hint: Text(
                          (AppLocalizations.of(context) ??
                                  lookupAppLocalizations(const Locale('en')))
                              .searchHint,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _controller.text.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.clear_rounded, size: 18),
                                onPressed: () {
                                  _controller.clear();
                                  ref.read(searchQueryProvider.notifier).state =
                                      '';
                                  setState(() {});
                                },
                              ),
                        filled: true,
                        fillColor:
                            isDark ? AppTheme.cardDarkBlue : AppTheme.cardLight,
                        contentPadding: const EdgeInsets.symmetric(vertical: 0),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(14),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: query.isEmpty
                  ? ListView(
                      padding: EdgeInsets.fromLTRB(4.w, 2.h, 4.w, 4.h),
                      children: [
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: OutlinedButton.icon(
                            key: const Key('surprise_me_button'),
                            onPressed: _surprise,
                            icon: Icon(Icons.casino_rounded,
                                size: 18, color: AppTheme.brassOn(context)),
                            label: Text(
                                (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')))
                                    .searchSurpriseMe,
                                style: AppType.body(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    letterSpacing: 0.4)),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppTheme.bone,
                              side: const BorderSide(
                                  color: AppTheme.hairlineStrong, width: 1),
                              shape: const StadiumBorder(),
                              padding: EdgeInsets.symmetric(
                                  horizontal: 5.w, vertical: 1.2.h),
                            ),
                          ),
                        ),
                        SizedBox(height: 2.h),
                        if (_recent.isNotEmpty) ...[
                          Row(children: [
                            Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).searchRecent,
                                style: TextStyle(
                                    color: textColor,
                                    fontWeight: FontWeight.w700)),
                            const Spacer(),
                            TextButton(
                                onPressed: _clearRecent,
                                child: Text(
                                    (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).searchClear)),
                          ]),
                          Wrap(spacing: 2.w, children: [
                            for (final r in _recent)
                              // Same class as the try section: a recent query
                              // is user-typed text of unbounded length, and a
                              // Wrap cannot shrink a chip wider than itself.
                              // Capped so the label has something to
                              // ellipsize against.
                              ConstrainedBox(
                                constraints: BoxConstraints(maxWidth: 92.w),
                                child: ActionChip(
                                    label: Text(r,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis),
                                    onPressed: () => _use(r)),
                              ),
                          ]),
                        ] else
                          Center(
                            child: Text(
                              (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).searchFindNextBinge,
                              style: TextStyle(
                                  color: textColor.withValues(alpha: 0.5),
                                  fontSize: 11.sp),
                            ),
                          ),
                        _trySection(textColor),
                      ],
                    )
                  : Column(
                      children: [
                        if (HeroConfig.searchSuggestionsEnabled)
                          _suggestions(
                            resultsAsync.value?.suggestions ?? const [],
                            textColor,
                          ),
                        const SearchSortChips(),
                        Expanded(
                          child: resultsAsync.when(
        // riverpod 3 retries a failed provider automatically, and through
        // every retry the state is AsyncLoading with the previous error
        // attached. Without these two flags .when maps that to loading, so the
        // error view is never built and the viewer sits on a spinner. Home has
        // always passed them (async_refresh_builder:32-35); this is the same
        // rule everywhere else.
        skipLoadingOnReload: true,
        skipLoadingOnRefresh: true,
                            loading: () => const Center(child: GlyphLoader()),
                            error: (e, __) => NetworkStateView(
                              error: e,
                              compact: true,
                              onRetry: () =>
                                  ref.invalidate(searchResultsProvider),
                            ),
                            data: (page) {
                              final results = page.series;
                              if (results.isEmpty) {
                                return ListView(
                                  padding:
                                      EdgeInsets.fromLTRB(4.w, 2.h, 4.w, 4.h),
                                  children: [
                                    Center(
                                      child: Text(
                                          (AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en')))
                                              .searchNoResults(query),
                                          style: TextStyle(
                                              color: textColor.withValues(
                                                  alpha: 0.6))),
                                    ),
                                    _trySection(textColor),
                                  ],
                                );
                              }
                              return SingleChildScrollView(
                                padding:
                                    EdgeInsets.fromLTRB(4.w, 1.h, 4.w, 4.h),
                                child: Wrap(
                                  spacing: 2.w,
                                  runSpacing: 2.h,
                                  children: [
                                    for (final s in results)
                                      SeriesPosterCard(
                                        series: s,
                                        width: 28.5.w,
                                        onTap: () =>
                                            DramaNav.openSeries(context, s),
                                      ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
