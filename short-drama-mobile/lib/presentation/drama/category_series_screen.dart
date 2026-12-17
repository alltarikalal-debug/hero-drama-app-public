import 'package:flutter/material.dart';
import '../character/widgets/character_peek.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sizer/sizer.dart';

import '../../core/app_export.dart';
import '../../core/genre_names.dart';
import '../../l10n/app_localizations.dart';
import '../../models/drama/genre_model.dart';
import '../../providers/drama/drama_providers.dart';
import '../../widgets/async_refresh_builder.dart';
import 'drama_navigation.dart';
import 'widgets/series_poster_card.dart';
import '../../widgets/app_bar_title.dart';

class CategorySeriesScreen extends ConsumerWidget {
  const CategorySeriesScreen({super.key, required this.genre});

  final GenreModel genre;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final async = ref.watch(categorySeriesProvider(genre.id));

    return Scaffold(
      backgroundColor: AppTheme.pageBackground(isDark),
      appBar: AppBar(
            toolbarHeight: appBarTitleHeight(context),
        leading: const SmartBackButton(),
        title: appBarTitle(context, Text(genre.label(zhLocale(context)))),
        backgroundColor: Colors.transparent,
      ),
      body: AsyncRefreshBuilder(
        asyncValue: async,
        onRefresh: () => ref.refresh(categorySeriesProvider(genre.id).future),
        builder: (context, series) {
          if (series.isEmpty) {
            return Center(
                child: Text((AppLocalizations.of(context) ?? lookupAppLocalizations(const Locale('en'))).categoryNoDramas));
          }
          final cardWidth = 28.5.w;
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(4.w, 2.h, 4.w, 4.h),
            child: Wrap(
              spacing: 2.w,
              runSpacing: 2.h,
              children: [
                for (final s in series)
                  SeriesPosterCard(
                    series: s,
                    width: cardWidth,
                    // The genre is this screen's title; repeating it on every
                    // card says nothing. Views and episodes stay.
                    showGenre: false,
                    onTap: () => DramaNav.openSeries(context, s),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
